#import "TGLamps.h"
#import "TGPrefs.h"

const NSUInteger TGMaxLamps = 20;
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
    return @{@"id": identifier, @"name": name, @"png": png, @"hook": hook};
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

UIImage *TGLampImage(NSDictionary *lamp, NSString *color, BOOL lit) {
    UIImage *image = picture(lamp);
    CGSize size = fitted(image);
    CGFloat mid = TGPendantSize.width / 2;
    CGFloat hook = MIN(MAX([lamp[@"hook"] doubleValue], 0), size.height);
    UIGraphicsImageRendererFormat *format = [UIGraphicsImageRendererFormat new];
    format.scale = 3;
    format.opaque = NO;
    UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:TGPendantSize format:format];
    return [renderer imageWithActions:^(UIGraphicsImageRendererContext *context) {
        UIBezierPath *ring = [UIBezierPath bezierPathWithArcCenter:CGPointMake(mid, 4) radius:3 startAngle:0 endAngle:2 * M_PI clockwise:YES];
        // Reaches down to where the picture really starts, for shapes with a dip in the middle.
        [ring moveToPoint:CGPointMake(mid, 7)];
        [ring addLineToPoint:CGPointMake(mid, kRing + hook + 1)];
        ring.lineWidth = 2;
        [TGPaint(color) setStroke];
        [ring stroke];
        [image drawInRect:CGRectMake(mid - size.width / 2, kRing, size.width, size.height)];
        if (!lit) {
            [[UIColor colorWithRed:0.03 green:0.02 blue:0.08 alpha:0.45] setFill];
            UIRectFillUsingBlendMode((CGRect){CGPointZero, TGPendantSize}, kCGBlendModeSourceAtop);
        }
    }];
}
