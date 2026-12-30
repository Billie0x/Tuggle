#import "TGLamps.h"
#import "TGPrefs.h"

const NSUInteger TGMaxLamps = 20, TGMaxMoving = 5;
const NSUInteger TGMaxFrames = 30, TGMaxStripBytes = 600 * 1024;
const CGSize TGLampPictureSize = {60, 80};

static const CGFloat kRing = 8; // room above the picture for the ring that joins it to the cord
static const NSUInteger kMaxBytes = 512 * 1024;

BOOL TGIsCustomDesign(NSString *design) {
    return [design hasPrefix:@"custom-"];
}

NSDictionary *TGCheckedLamp(id lamp) {
    if (![lamp isKindOfClass:NSDictionary.class]) return nil;
    NSString *identifier = lamp[@"id"], *name = lamp[@"name"];
    NSData *png = lamp[@"png"];
    NSNumber *hook = lamp[@"hook"];
    if (![identifier isKindOfClass:NSString.class] || !TGIsCustomDesign(identifier) || identifier.length > 64) return nil;
    if (![name isKindOfClass:NSString.class] || !name.length || name.length > 60) return nil;
    if (![png isKindOfClass:NSData.class] || !png.length || png.length > kMaxBytes) return nil;
    if (![hook isKindOfClass:NSNumber.class] || !isfinite(hook.doubleValue)) return nil;
    NSMutableDictionary *good = [@{@"id": identifier, @"name": name, @"png": png, @"hook": hook} mutableCopy];
    NSData *strip = lamp[@"strip"];
    NSArray *hooks = lamp[@"hooks"];
    NSNumber *seconds = lamp[@"seconds"];
    BOOL moves = [strip isKindOfClass:NSData.class] && strip.length && strip.length <= TGMaxStripBytes
        && [hooks isKindOfClass:NSArray.class] && hooks.count > 1 && hooks.count <= TGMaxFrames
        && [seconds isKindOfClass:NSNumber.class] && seconds.doubleValue >= 0.02 && seconds.doubleValue <= 60;
    if (moves) for (id h in hooks) moves &= [h isKindOfClass:NSNumber.class] && isfinite([h doubleValue]);
    if (moves) [good addEntriesFromDictionary:@{@"strip": strip, @"hooks": hooks, @"seconds": seconds}];
    return good;
}

NSUInteger TGCountMoving(NSArray<NSDictionary *> *lamps) {
    NSUInteger n = 0;
    for (NSDictionary *lamp in lamps) n += lamp[@"strip"] != nil;
    return n;
}

NSArray<NSDictionary *> *TGLamps(void) {
    id stored = CFBridgingRelease(CFPreferencesCopyAppValue(CFSTR("lamps"), TG_DOMAIN));
    NSMutableArray *lamps = [NSMutableArray new];
    if (![stored isKindOfClass:NSArray.class]) return lamps;
    for (id candidate in stored) {
        NSDictionary *lamp = TGCheckedLamp(candidate);
        if (lamp && lamps.count < TGMaxLamps) [lamps addObject:lamp];
    }
    return lamps;
}

NSDictionary *TGLampWithID(NSString *identifier) {
    if (!TGIsCustomDesign(identifier)) return nil;
    for (NSDictionary *lamp in TGLamps()) if ([lamp[@"id"] isEqual:identifier]) return lamp;
    return nil;
}

void TGStoreLamps(NSArray<NSDictionary *> *lamps) {
    CFPreferencesSetAppValue(CFSTR("lamps"), lamps.count ? (__bridge CFArrayRef)lamps : NULL, TG_DOMAIN);
    CFPreferencesAppSynchronize(TG_DOMAIN);
}

#pragma mark - Drawing

static UIImage *picture(NSDictionary *lamp) {
    return [UIImage imageWithData:lamp[@"png"] scale:3];
}

static CGSize fitted(UIImage *image) {
    CGSize s = image.size;
    if (s.width <= 0 || s.height <= 0) return CGSizeZero;
    CGFloat scale = MIN(1, MIN(TGLampPictureSize.width / s.width, TGLampPictureSize.height / s.height));
    return CGSizeMake(s.width * scale, s.height * scale);
}

TGPendantInfo TGLampInfo(NSDictionary *lamp) {
    CGFloat height = fitted(picture(lamp)).height;
    return (TGPendantInfo){kRing + height, kRing + height / 2};
}

// One frame, on its ring.
static void drawLamp(UIImage *image, CGSize size, CGFloat hook, NSString *color) {
    CGFloat mid = TGPendantSize.width / 2;
    UIBezierPath *ring = [UIBezierPath bezierPathWithArcCenter:CGPointMake(mid, 4) radius:3 startAngle:0 endAngle:2 * M_PI clockwise:YES];
    // Reaches down to where the picture really starts, for shapes with a dip in the middle.
    [ring moveToPoint:CGPointMake(mid, 7)];
    [ring addLineToPoint:CGPointMake(mid, kRing + MIN(MAX(hook, 0), size.height) + 1)];
    ring.lineWidth = 2;
    [TGPaint(color) setStroke];
    [ring stroke];
    [image drawInRect:CGRectMake(mid - size.width / 2, kRing, size.width, size.height)];
}

static UIImage *drawFrames(NSUInteger frames, BOOL lit, void (^draw)(NSUInteger frame)) {
    CGSize all = CGSizeMake(TGPendantSize.width, TGPendantSize.height * frames);
    UIGraphicsImageRendererFormat *format = [UIGraphicsImageRendererFormat new];
    format.scale = 3;
    format.opaque = NO;
    UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:all format:format];
    return [renderer imageWithActions:^(UIGraphicsImageRendererContext *context) {
        for (NSUInteger i = 0; i < frames; i++) {
            CGContextSaveGState(context.CGContext);
            CGContextTranslateCTM(context.CGContext, 0, i * TGPendantSize.height);
            draw(i);
            CGContextRestoreGState(context.CGContext);
        }
        if (!lit) {
            [[UIColor colorWithRed:0.03 green:0.02 blue:0.08 alpha:0.45] setFill];
            UIRectFillUsingBlendMode((CGRect){CGPointZero, all}, kCGBlendModeSourceAtop);
        }
    }];
}

UIImage *TGLampImage(NSDictionary *lamp, NSString *color, BOOL lit) {
    UIImage *image = picture(lamp);
    return drawFrames(1, lit, ^(NSUInteger i) { drawLamp(image, fitted(image), [lamp[@"hook"] doubleValue], color); });
}

TGPendantArt *TGLampArt(NSDictionary *lamp, NSString *color, BOOL lit) {
    TGPendantArt *art = [TGPendantArt new];
    NSArray<NSNumber *> *hooks = lamp[@"hooks"];
    // Unpacked once here, or it would be again for every frame.
    UIImage *unpacked = hooks.count > 1 ? [[UIImage imageWithData:lamp[@"strip"]] imageByPreparingForDisplay] : nil;
    CGImageRef strip = CGImageRetain(unpacked.CGImage);
    CGFloat w = strip ? CGImageGetWidth(strip) : 0, h = strip ? CGImageGetHeight(strip) / hooks.count : 0;
    if (h < 1) {
        CGImageRelease(strip);
        art.image = TGLampImage(lamp, color, lit);
        art.frames = 1;
        return art;
    }
    CGSize size = fitted(picture(lamp));
    art.frames = hooks.count;
    art.seconds = [lamp[@"seconds"] doubleValue];
    art.image = drawFrames(hooks.count, lit, ^(NSUInteger i) {
        CGImageRef part = CGImageCreateWithImageInRect(strip, CGRectMake(0, i * h, w, h));
        if (part) drawLamp([UIImage imageWithCGImage:part], size, hooks[i].doubleValue, color);
        CGImageRelease(part);
    });
    CGImageRelease(strip);
    return art;
}
