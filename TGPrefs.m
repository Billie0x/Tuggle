#import "TGPrefs.h"

static id readPref(NSString *key, Class type, id fallback) {
    id v = CFBridgingRelease(CFPreferencesCopyAppValue((__bridge CFStringRef)key, TG_DOMAIN));
    return [v isKindOfClass:type] ? v : fallback;
}

static BOOL flag(NSString *key, BOOL fallback) {
    return [readPref(key, NSNumber.class, @(fallback)) boolValue];
}

static NSString *text(NSString *key, NSString *fallback) {
    return readPref(key, NSString.class, fallback);
}

@implementation TGPrefs

+ (instancetype)current {
    CFPreferencesAppSynchronize(TG_DOMAIN);
    TGPrefs *p = [self new];
    p.enabled = flag(@"enabled", YES);
    p.showInNotificationCenter = flag(@"showInNC", NO);
    p.haptics = flag(@"haptics", YES);
    p.label = flag(@"label", YES);
    p.glow = flag(@"glow", YES);
    p.sway = flag(@"sway", YES);
    p.onLeft = [text(@"side", @"right") isEqual:@"left"];
    p.chain = ![text(@"style", @"chain") isEqual:@"cord"];
    p.design = text(@"design", @"bulb");
    p.color = text(@"color", @"brass");
    p.length = MIN(MAX([readPref(@"length", NSNumber.class, @120) doubleValue], 80), 320);
    p.shortAction = text(@"shortAction", @"flashlight");
    p.longAction = text(@"longAction", @"dnd");
    p.doubleAction = text(@"doubleAction", @"none");
    return p;
}

@end
