#import "TGPendant.h"
#import "TGLamps.h"
#import <dlfcn.h>
#import <mach-o/getsect.h>
#import <mach-o/loader.h>

const CGSize TGPendantSize = {60, 90};

static NSArray<NSArray<NSString *> *> *groups(void) {
    return @[@[@"bulb", @"lantern", @"tassel", @"shade", @"classic"],
             @[@"moon", @"star", @"planet", @"ufo", @"balloon"],
             @[@"jellyfish", @"crystal", @"potion", @"skull", @"oni"]];
}

NSArray<NSString *> *TGDesignGroups(void) { return @[@"Classic", @"Sky", @"Fantasy"]; }
NSArray<NSString *> *TGDesignsInGroup(NSUInteger group) { return groups()[group]; }
NSArray<NSString *> *TGDesigns(void) { return [groups() valueForKeyPath:@"@unionOfArrays.self"]; }
NSArray<NSString *> *TGColors(void) { return @[@"brass", @"pearl", @"crimson", @"mint", @"midnight"]; }

NSString *TGDesignName(NSString *design) {
    return @{@"bulb": @"Bulb", @"lantern": @"Lantern", @"tassel": @"Tassel", @"shade": @"Lamp", @"classic": @"Bead",
             @"moon": @"Moon", @"star": @"Star", @"planet": @"Planet", @"ufo": @"UFO", @"jellyfish": @"Jellyfish",
             @"crystal": @"Crystal", @"potion": @"Potion", @"skull": @"Skull", @"oni": @"Oni", @"balloon": @"Balloon"}[design];
}

NSString *TGColorName(NSString *color) {
    return @{@"brass": @"Brass", @"pearl": @"Pearl", @"crimson": @"Crimson", @"mint": @"Mint", @"midnight": @"Midnight"}[color ?: @""] ?: @"Custom color";
}

static BOOL readHex(NSString *color, uint32_t *hex) {
    if (color.length != 7 || ![color hasPrefix:@"#"]) return NO;
    NSCharacterSet *others = [NSCharacterSet characterSetWithCharactersInString:@"0123456789ABCDEFabcdef"].invertedSet;
    NSString *digits = [color substringFromIndex:1];
    if ([digits rangeOfCharacterFromSet:others].location != NSNotFound) return NO;
    *hex = (uint32_t)strtoul(digits.UTF8String, NULL, 16);
    return YES;
}

BOOL TGIsColor(id color) {
    uint32_t hex;
    return [color isKindOfClass:NSString.class] && ([TGColors() containsObject:color] || readHex(color, &hex));
}

NSString *TGHexColor(UIColor *color) {
    CGFloat r = 0, g = 0, b = 0;
    [color getRed:&r green:&g blue:&b alpha:NULL];
    // Vivid colors can lie outside of 0 to 1.
    int (^byte)(CGFloat) = ^(CGFloat v) { return (int)lround(MIN(MAX(v, 0), 1) * 255); };
    return [NSString stringWithFormat:@"#%02X%02X%02X", byte(r), byte(g), byte(b)];
}

TGPendantInfo TGPendantInfoFor(NSString *design) {
    NSDictionary *lamp = TGLampWithID(design);
    if (lamp) return TGLampInfo(lamp);
    if ([design isEqual:@"classic"]) return (TGPendantInfo){36, 21};
    if ([design isEqual:@"lantern"]) return (TGPendantInfo){87, 34};
    if ([design isEqual:@"tassel"]) return (TGPendantInfo){85, 36};
    if ([design isEqual:@"shade"]) return (TGPendantInfo){60, 50};
    if ([design isEqual:@"moon"]) return (TGPendantInfo){60, 33};
    if ([design isEqual:@"star"]) return (TGPendantInfo){62, 38};
    if ([design isEqual:@"planet"]) return (TGPendantInfo){55, 36};
    if ([design isEqual:@"ufo"]) return (TGPendantInfo){44, 42};
    if ([design isEqual:@"jellyfish"]) return (TGPendantInfo){86, 28};
    if ([design isEqual:@"crystal"]) return (TGPendantInfo){85, 44};
    if ([design isEqual:@"potion"]) return (TGPendantInfo){75, 54};
    if ([design isEqual:@"skull"]) return (TGPendantInfo){64, 36};
    if ([design isEqual:@"oni"]) return (TGPendantInfo){71, 42};
    if ([design isEqual:@"balloon"]) return (TGPendantInfo){83, 34};
    return (TGPendantInfo){72, 48}; // bulb
}

UIColor *TGPaint(NSString *color) {
    NSDictionary<NSString *, NSNumber *> *hexes = @{
        @"brass": @0xE0AE4A, @"pearl": @0xE9E6E1, @"crimson": @0xD92B2F, @"mint": @0x55D6A6, @"midnight": @0x3A4566,
    };
    uint32_t hex;
    if (!readHex(color, &hex)) hex = (hexes[color ?: @""] ?: hexes[@"brass"]).unsignedIntValue;
    return [UIColor colorWithRed:(hex >> 16 & 255) / 255.0 green:(hex >> 8 & 255) / 255.0 blue:(hex & 255) / 255.0 alpha:1];
}

UIColor *TGCordPaint(NSString *cordColor, NSString *lampColor, NSString *style) {
    if (TGIsColor(cordColor)) return TGPaint(cordColor);
    if ([style isEqual:@"cord"]) return [UIColor colorWithWhite:0.95 alpha:1];
    NSString *own = @{@"rope": @"#CFA873", @"gold": @"#EDBE4F", @"vine": @"#4FA653", @"lights": @"#FFC94D"}[style ?: @""];
    return TGPaint(own ?: lampColor);
}

NSData *TGEmbedded(NSString *section) {
    Dl_info info;
    if (!dladdr((const void *)&TGPendantSize, &info)) return nil;
    unsigned long size = 0;
    uint8_t *bytes = getsectiondata((const struct mach_header_64 *)info.dli_fbase, "__TEXT", section.UTF8String, &size);
    return bytes ? [NSData dataWithBytes:bytes length:size] : nil;
}

static UIImage *part(NSString *design, NSString *name) {
    NSData *data = TGEmbedded([NSString stringWithFormat:@"%@_%@", design, name]);
    return data ? [UIImage imageWithData:data scale:3] : nil;
}

UIImage *TGPendantImage(NSString *design, NSString *color, BOOL lit) {
    NSDictionary *lamp = TGLampWithID(design);
    if (lamp) return TGLampImage(lamp, color, lit);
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

@implementation TGPendantArt

- (void)showOn:(CALayer *)layer moving:(BOOL)moving {
    if (layer.contents != (__bridge id)_image.CGImage) layer.contents = (__bridge id)_image.CGImage; // fades by itself
    NSUInteger n = MAX(_frames, 1);
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    layer.contentsRect = CGRectMake(0, 0, 1, 1.0 / n);
    [CATransaction commit];
    static NSString *const key = @"TGFrames";
    if (!moving || n < 2 || UIAccessibilityIsReduceMotionEnabled()) {
        [layer removeAnimationForKey:key];
        return;
    }
    CAKeyframeAnimation *now = (CAKeyframeAnimation *)[layer animationForKey:key];
    if (now.duration == _seconds && now.values.count == n) return; // keeps its rhythm when only the light changes
    NSMutableArray *rects = [NSMutableArray new], *times = [NSMutableArray new];
    for (NSUInteger i = 0; i < n; i++) {
        [rects addObject:@(CGRectMake(0, (double)i / n, 1, 1.0 / n))];
        [times addObject:@((double)i / n)];
    }
    [times addObject:@1];
    CAKeyframeAnimation *play = [CAKeyframeAnimation animationWithKeyPath:@"contentsRect"];
    play.values = rects;
    play.keyTimes = times;
    play.calculationMode = kCAAnimationDiscrete;
    play.duration = _seconds;
    play.repeatCount = HUGE_VALF;
    play.removedOnCompletion = NO; // or it would stop when the app goes to the background
    [layer addAnimation:play forKey:key];
}

@end

TGPendantArt *TGPendantArtFor(NSString *design, NSString *color, BOOL lit) {
    NSDictionary *lamp = TGLampWithID(design);
    if (lamp) return TGLampArt(lamp, color, lit);
    TGPendantArt *art = [TGPendantArt new];
    art.image = TGPendantImage(design, color, lit);
    art.frames = 1;
    return art;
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
