#import "TGPicture.h"
#import <ImageIO/ImageIO.h>
#import "TGCutout.h"
#import "../src/TGLamps.h"

UIImage *TGLoadPicture(NSData *data, CGFloat maxPixels) {
    if (!data.length) return nil;
    CGImageSourceRef source = CGImageSourceCreateWithData((__bridge CFDataRef)data, NULL);
    if (!source) return nil;
    UIImage *result = nil;
    NSDictionary *info = CFBridgingRelease(CGImageSourceCopyPropertiesAtIndex(source, 0, NULL));
    double pixels = [info[(id)kCGImagePropertyPixelWidth] doubleValue] * [info[(id)kCGImagePropertyPixelHeight] doubleValue];
    if (pixels >= 1 && pixels <= 120e6) { // more than any iPhone camera makes; larger could use up the memory
        NSDictionary *options = @{
            (id)kCGImageSourceCreateThumbnailFromImageAlways: @YES,
            (id)kCGImageSourceCreateThumbnailWithTransform: @YES,
            (id)kCGImageSourceThumbnailMaxPixelSize: @(maxPixels),
        };
        CGImageRef image = CGImageSourceCreateThumbnailAtIndex(source, 0, (__bridge CFDictionaryRef)options);
        if (image) {
            result = [UIImage imageWithCGImage:image];
            CGImageRelease(image);
        }
    }
    CFRelease(source);
    return result;
}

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

NSDictionary *TGMakeLampPicture(UIImage *picture, double removeBackground, TGShape shape, CGFloat size) {
    CGContextRef context = picture.CGImage ? copyPixels(picture.CGImage) : NULL;
    if (!context) return nil;
    int w = (int)CGBitmapContextGetWidth(context), h = (int)CGBitmapContextGetHeight(context);
    TGRemoveBackground(CGBitmapContextGetData(context), w, h, removeBackground);
    TGBox box;
    UIImage *cut = nil;
    if (TGVisibleBox(CGBitmapContextGetData(context), w, h, &box)) {
        CGImageRef whole = CGBitmapContextCreateImage(context);
        CGImageRef part = whole ? CGImageCreateWithImageInRect(whole, CGRectMake(box.x, box.y, box.w, box.h)) : NULL;
        if (part) cut = [UIImage imageWithCGImage:part];
        CGImageRelease(part);
        CGImageRelease(whole);
    }
    CGContextRelease(context);
    if (!cut) return nil;

    // A circle shows the middle of the picture; the other shapes show all of it.
    CGSize from = cut.size;
    CGSize frame = shape == TGShapeCircle ? CGSizeMake(MIN(from.width, from.height), MIN(from.width, from.height)) : from;
    CGFloat scale = size * MIN(TGLampPictureSize.width / frame.width, TGLampPictureSize.height / frame.height);
    // Whole pixels, at 3 to a point.
    CGSize out = CGSizeMake(MAX(round(frame.width * scale * 3), 3) / 3, MAX(round(frame.height * scale * 3), 3) / 3);

    UIGraphicsImageRendererFormat *format = [UIGraphicsImageRendererFormat new];
    format.scale = 3;
    format.opaque = NO;
    format.preferredRange = UIGraphicsImageRendererFormatRangeStandard;
    UIImage *done = [[[UIGraphicsImageRenderer alloc] initWithSize:out format:format] imageWithActions:^(UIGraphicsImageRendererContext *c) {
        CGRect r = {CGPointZero, out};
        if (shape == TGShapeCircle) [[UIBezierPath bezierPathWithOvalInRect:r] addClip];
        if (shape == TGShapeRounded) [[UIBezierPath bezierPathWithRoundedRect:r cornerRadius:MIN(out.width, out.height) * 0.2] addClip];
        CGSize full = CGSizeMake(from.width * scale, from.height * scale);
        [cut drawInRect:CGRectMake((out.width - full.width) / 2, (out.height - full.height) / 2, full.width, full.height)];
    }];

    NSData *png = UIImagePNGRepresentation(done);
    context = done.CGImage ? copyPixels(done.CGImage) : NULL;
    if (!png || !context) {
        CGContextRelease(context);
        return nil;
    }
    int hook = TGHookRow(CGBitmapContextGetData(context), (int)CGBitmapContextGetWidth(context), (int)CGBitmapContextGetHeight(context));
    CGContextRelease(context);
    return @{@"png": png, @"hook": @(hook / 3.0)};
}
