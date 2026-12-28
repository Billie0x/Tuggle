#import "TGPendant.h"
#import <dlfcn.h>
#import <mach-o/getsect.h>
#import <mach-o/loader.h>

const CGSize TGPendantSize = {60, 90};

NSArray<NSString *> *TGDesigns(void) { return @[@"bulb", @"lantern", @"tassel", @"shade", @"classic"]; }
NSArray<NSString *> *TGColors(void) { return @[@"brass", @"pearl", @"crimson", @"mint", @"midnight"]; }

NSString *TGDesignName(NSString *design) {
    return @{@"bulb": @"Bulb", @"lantern": @"Lantern", @"tassel": @"Tassel", @"shade": @"Lamp", @"classic": @"Bead"}[design];
}

NSString *TGColorName(NSString *color) {
    return @{@"brass": @"Brass", @"pearl": @"Pearl", @"crimson": @"Crimson", @"mint": @"Mint", @"midnight": @"Midnight"}[color];
}

TGPendantInfo TGPendantInfoFor(NSString *design) {
    if ([design isEqual:@"classic"]) return (TGPendantInfo){36, 21};
    if ([design isEqual:@"lantern"]) return (TGPendantInfo){87, 34};
    if ([design isEqual:@"tassel"]) return (TGPendantInfo){85, 36};
    if ([design isEqual:@"shade"]) return (TGPendantInfo){60, 50};
    return (TGPendantInfo){72, 48}; // bulb
}

UIColor *TGPaint(NSString *color) {
    NSDictionary<NSString *, NSNumber *> *hexes = @{
        @"brass": @0xE0AE4A, @"pearl": @0xE9E6E1, @"crimson": @0xD92B2F, @"mint": @0x55D6A6, @"midnight": @0x3A4566,
    };
    uint32_t hex = (hexes[color ?: @""] ?: hexes[@"brass"]).unsignedIntValue;
    return [UIColor colorWithRed:(hex >> 16 & 255) / 255.0 green:(hex >> 8 & 255) / 255.0 blue:(hex & 255) / 255.0 alpha:1];
}

// Reads a picture that the Makefile stored in this binary.
static UIImage *part(NSString *design, NSString *name) {
    Dl_info info;
    if (!dladdr((const void *)&TGPendantSize, &info)) return nil;
    unsigned long size = 0;
    NSString *section = [NSString stringWithFormat:@"%@_%@", design, name];
    uint8_t *bytes = getsectiondata((const struct mach_header_64 *)info.dli_fbase, "__TEXT", section.UTF8String, &size);
    return bytes ? [UIImage imageWithData:[NSData dataWithBytes:bytes length:size] scale:3] : nil;
}

UIImage *TGPendantImage(NSString *design, NSString *color, BOOL lit) {
    if (![TGDesigns() containsObject:design]) design = @"bulb";
    UIGraphicsImageRendererFormat *format = [UIGraphicsImageRendererFormat new];
    format.scale = 3;
    format.opaque = NO;
    UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:TGPendantSize format:format];
    return [renderer imageWithActions:^(UIGraphicsImageRendererContext *context) {
        CGRect r = {CGPointZero, TGPendantSize};
        [[part(design, @"mask") imageWithTintColor:TGPaint(color) renderingMode:UIImageRenderingModeAlwaysOriginal] drawInRect:r];
        [part(design, @"shade") drawInRect:r];
        if (lit) [part(design, @"lit") drawInRect:r];
    }];
}

CAGradientLayer *TGGlowLayer(CGFloat diameter) {
    CAGradientLayer *glow = [CAGradientLayer layer];
    glow.type = kCAGradientLayerRadial;
    glow.bounds = CGRectMake(0, 0, diameter, diameter);
    glow.startPoint = CGPointMake(0.5, 0.5);
    glow.endPoint = CGPointMake(1, 1);
    UIColor *warm = [UIColor colorWithRed:1 green:0.83 blue:0.45 alpha:1];
    glow.colors = @[(id)[warm colorWithAlphaComponent:0.6].CGColor, (id)[warm colorWithAlphaComponent:0.22].CGColor,
                    (id)[warm colorWithAlphaComponent:0].CGColor];
    glow.locations = @[@0, @0.4, @1];
    return glow;
}
