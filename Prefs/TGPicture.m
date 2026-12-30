#import "TGPicture.h"
#import <ImageIO/ImageIO.h>
#import "TGCutout.h"
#import "../src/TGLamps.h"

static const double kLongest = 3; // seconds of a moving picture to use

#pragma mark - Reading

static UIImage *frameAt(CGImageSourceRef source, size_t index, CGFloat maxPixels) {
    NSDictionary *info = CFBridgingRelease(CGImageSourceCopyPropertiesAtIndex(source, index, NULL));
    double pixels = [info[(id)kCGImagePropertyPixelWidth] doubleValue] * [info[(id)kCGImagePropertyPixelHeight] doubleValue];
    if (pixels < 1 || pixels > 120e6) return nil; // more than any iPhone camera makes; larger could use up the memory
    NSDictionary *options = @{
        (id)kCGImageSourceCreateThumbnailFromImageAlways: @YES,
        (id)kCGImageSourceCreateThumbnailWithTransform: @YES,
        (id)kCGImageSourceThumbnailMaxPixelSize: @(maxPixels),
    };
    CGImageRef image = CGImageSourceCreateThumbnailAtIndex(source, index, (__bridge CFDictionaryRef)options);
    UIImage *result = image ? [UIImage imageWithCGImage:image] : nil;
    CGImageRelease(image);
    return result;
}

// How long a frame shows, or 0 if this isn't a moving picture. Some photos hold several pictures too.
static double frameTime(CGImageSourceRef source, size_t index) {
    NSDictionary *info = CFBridgingRelease(CGImageSourceCopyPropertiesAtIndex(source, index, NULL));
    NSArray *kinds = @[
        @[(id)kCGImagePropertyGIFDictionary, (id)kCGImagePropertyGIFUnclampedDelayTime, (id)kCGImagePropertyGIFDelayTime],
        @[(id)kCGImagePropertyPNGDictionary, (id)kCGImagePropertyAPNGUnclampedDelayTime, (id)kCGImagePropertyAPNGDelayTime],
        @[(id)kCGImagePropertyWebPDictionary, (id)kCGImagePropertyWebPUnclampedDelayTime, (id)kCGImagePropertyWebPDelayTime],
    ];
    for (NSArray *kind in kinds) {
        NSDictionary *times = info[kind[0]];
        NSNumber *time = times[kind[1]] ?: times[kind[2]];
        if (!time) continue;
        double t = time.doubleValue;
        return t < 0.015 ? 0.1 : MIN(t, 1); // browsers also slow down frames that claim to take no time
    }
    return 0;
}

NSArray<UIImage *> *TGLoadFrames(NSData *data, double *seconds) {
    *seconds = 0;
    CGImageSourceRef source = data.length ? CGImageSourceCreateWithData((__bridge CFDataRef)data, NULL) : NULL;
    if (!source) return nil;
    NSMutableArray<NSNumber *> *ends = [NSMutableArray new]; // when each frame is over
    double total = 0, shortest = 1;
    size_t count = CGImageSourceGetCount(source);
    for (size_t i = 0; count > 1 && i < count && total < kLongest; i++) {
        double time = frameTime(source, i);
        if (time <= 0) break;
        total += time;
        shortest = MIN(shortest, time);
        [ends addObject:@(total)];
    }
    NSMutableArray<UIImage *> *frames = [NSMutableArray new];
    if (ends.count > 1) {
        // Enough evenly spaced looks to catch the quickest frame, if there is room for that many.
        NSUInteger looks = MIN(MAX((NSUInteger)lround(total / shortest), ends.count), TGMaxFrames), at = 0, had = NSNotFound;
        UIImage *frame = nil;
        for (NSUInteger k = 0; k < looks; k++) @autoreleasepool {
            while (at < ends.count - 1 && ends[at].doubleValue <= (k + 0.5) * total / looks) at++;
            if (at != had) frame = frameAt(source, at, 360) ?: frame;
            had = at;
            if (frame) [frames addObject:frame];
        }
        *seconds = total;
    }
    if (frames.count < 2) {
        *seconds = 0;
        UIImage *still = frameAt(source, 0, 600);
        [frames setArray:still ? @[still] : @[]];
    }
    CFRelease(source);
    return frames.count ? frames : nil;
}

UIImage *TGLoadPicture(NSData *data, CGFloat maxPixels) {
    CGImageSourceRef source = data.length ? CGImageSourceCreateWithData((__bridge CFDataRef)data, NULL) : NULL;
    if (!source) return nil;
    UIImage *result = frameAt(source, 0, maxPixels);
    CFRelease(source);
    return result;
}

NSArray<UIImage *> *TGSplitStrip(NSData *strip, NSUInteger count) {
    CGImageSourceRef source = strip.length && count ? CGImageSourceCreateWithData((__bridge CFDataRef)strip, NULL) : NULL;
    if (!source) return nil;
    NSDictionary *info = CFBridgingRelease(CGImageSourceCopyPropertiesAtIndex(source, 0, NULL));
    NSUInteger w = [info[(id)kCGImagePropertyPixelWidth] unsignedIntegerValue], h = [info[(id)kCGImagePropertyPixelHeight] unsignedIntegerValue];
    // Look at the size before unpacking anything.
    BOOL fits = w >= 1 && h >= count && w <= TGLampPictureSize.width * 3 && h <= TGLampPictureSize.height * 3 * count && h % count == 0;
    CGImageRef whole = fits ? CGImageSourceCreateImageAtIndex(source, 0, NULL) : NULL;
    CFRelease(source);
    NSMutableArray *frames = [NSMutableArray new];
    for (NSUInteger i = 0; whole && i < count; i++) {
        CGImageRef part = CGImageCreateWithImageInRect(whole, CGRectMake(0, i * (h / count), w, h / count));
        if (part) [frames addObject:[UIImage imageWithCGImage:part]];
        CGImageRelease(part);
    }
    CGImageRelease(whole);
    return frames.count == count ? frames : nil;
}

#pragma mark - Making

// The picture as plain RGBA bytes. The context owns the bytes; release it when done.
static CGContextRef copyPixels(CGImageRef image) {
    size_t w = CGImageGetWidth(image), h = CGImageGetHeight(image);
    CGColorSpaceRef space = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    CGContextRef context = CGBitmapContextCreate(NULL, w, h, 8, w * 4, space, (uint32_t)kCGImageAlphaPremultipliedLast | (uint32_t)kCGBitmapByteOrder32Big);
    CGColorSpaceRelease(space);
    if (!context) return NULL;
    CGContextClearRect(context, CGRectMake(0, 0, w, h));
    CGContextDrawImage(context, CGRectMake(0, 0, w, h), image);
    return context;
}

// Draws the frames below each other, each in a cell of this many pixels.
static UIImage *drawStrip(NSArray<UIImage *> *frames, TGShape shape, CGFloat width, CGFloat height) {
    UIGraphicsImageRendererFormat *format = [UIGraphicsImageRendererFormat new];
    format.scale = 1;
    format.opaque = NO;
    format.preferredRange = UIGraphicsImageRendererFormatRangeStandard;
    UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(width, height * frames.count) format:format];
    return [renderer imageWithActions:^(UIGraphicsImageRendererContext *c) {
        for (NSUInteger i = 0; i < frames.count; i++) {
            CGRect r = CGRectMake(0, i * height, width, height);
            CGContextSaveGState(c.CGContext);
            UIBezierPath *edge = [UIBezierPath bezierPathWithRect:r];
            if (shape == TGShapeCircle) edge = [UIBezierPath bezierPathWithOvalInRect:r];
            if (shape == TGShapeRounded) edge = [UIBezierPath bezierPathWithRoundedRect:r cornerRadius:MIN(width, height) * 0.2];
            [edge addClip];
            // A circle shows the middle of the picture; the other shapes show all of it.
            CGSize from = frames[i].size;
            CGFloat scale = MAX(width / from.width, height / from.height);
            CGSize full = shape == TGShapeCircle ? CGSizeMake(from.width * scale, from.height * scale) : r.size;
            [frames[i] drawInRect:CGRectMake((width - full.width) / 2, r.origin.y + (height - full.height) / 2, full.width, full.height)];
            CGContextRestoreGState(c.CGContext);
        }
    }];
}

// For each frame, how far down the cord should reach, in points.
static NSArray<NSNumber *> *hooks(UIImage *strip, NSUInteger count, CGFloat points) {
    CGContextRef context = strip.CGImage ? copyPixels(strip.CGImage) : NULL;
    if (!context) return nil;
    int w = (int)CGBitmapContextGetWidth(context), h = (int)(CGBitmapContextGetHeight(context) / count);
    NSMutableArray *found = [NSMutableArray new];
    for (NSUInteger i = 0; i < count; i++) {
        const uint8_t *cell = (const uint8_t *)CGBitmapContextGetData(context) + i * (size_t)w * h * 4;
        [found addObject:@(TGHookRow(cell, w, h) * points / h)];
    }
    CGContextRelease(context);
    return found;
}

NSDictionary *TGMakeLampPicture(NSArray<UIImage *> *pictures, double seconds, double removeBackground, TGShape shape, CGFloat size) {
    NSMutableArray<UIImage *> *cut = [NSMutableArray new];
    int width = 0, height = 0, left = INT_MAX, top = INT_MAX, right = 0, bottom = 0;
    for (UIImage *picture in pictures) @autoreleasepool {
        CGContextRef context = picture.CGImage ? copyPixels(picture.CGImage) : NULL;
        if (!context) continue;
        int w = (int)CGBitmapContextGetWidth(context), h = (int)CGBitmapContextGetHeight(context);
        if (!cut.count) { width = w; height = h; }
        if (w == width && h == height) {
            TGRemoveBackground(CGBitmapContextGetData(context), w, h, removeBackground);
            // All frames are cropped alike, to what is visible in any of them, or they would jump around.
            TGBox box;
            if (TGVisibleBox(CGBitmapContextGetData(context), w, h, &box)) {
                left = MIN(left, box.x);
                top = MIN(top, box.y);
                right = MAX(right, box.x + box.w);
                bottom = MAX(bottom, box.y + box.h);
            }
            CGImageRef whole = CGBitmapContextCreateImage(context);
            if (whole) [cut addObject:[UIImage imageWithCGImage:whole]];
            CGImageRelease(whole);
        }
        CGContextRelease(context);
    }
    if (right <= left || bottom <= top) return nil;
    NSMutableArray<UIImage *> *frames = [NSMutableArray new];
    for (UIImage *whole in cut) {
        CGImageRef part = CGImageCreateWithImageInRect(whole.CGImage, CGRectMake(left, top, right - left, bottom - top));
        if (part) [frames addObject:[UIImage imageWithCGImage:part]];
        CGImageRelease(part);
    }
    if (!frames.count) return nil;

    CGFloat fw = right - left, fh = bottom - top;
    if (shape == TGShapeCircle) fw = fh = MIN(fw, fh);
    CGFloat scale = size * MIN(TGLampPictureSize.width / fw, TGLampPictureSize.height / fh);
    // Whole pixels, at 3 to a point.
    CGFloat w3 = MAX(round(fw * scale * 3), 3), h3 = MAX(round(fh * scale * 3), 3);
    UIImage *still = drawStrip(@[frames[0]], shape, w3, h3);
    NSData *png = UIImagePNGRepresentation(still);
    NSNumber *hook = hooks(still, 1, h3 / 3).firstObject;
    if (!png || !hook) return nil;
    NSMutableDictionary *lamp = [@{@"png": png, @"hook": hook} mutableCopy];
    if (frames.count < 2 || seconds <= 0) return lamp;

    // A moving picture has to stay small, because the Lock Screen loads it along with the settings.
    // Give up sharpness first, then every other frame.
    const struct { CGFloat density; NSUInteger every; } tries[] = {{3, 1}, {2, 1}, {2, 2}, {1, 1}, {1, 2}};
    for (int t = 0; t < 5; t++) @autoreleasepool {
        NSMutableArray *some = [NSMutableArray new];
        for (NSUInteger i = 0; i < frames.count; i += tries[t].every) [some addObject:frames[i]];
        if (some.count < 2) continue;
        UIImage *strip = drawStrip(some, shape, MAX(round(w3 * tries[t].density / 3), 1), MAX(round(h3 * tries[t].density / 3), 1));
        NSData *data = UIImagePNGRepresentation(strip);
        NSArray *all = hooks(strip, some.count, h3 / 3);
        if (!data || !all || data.length > TGMaxStripBytes) continue;
        lamp[@"strip"] = data;
        lamp[@"hooks"] = all;
        lamp[@"seconds"] = @(seconds);
        break;
    }
    return lamp;
}
