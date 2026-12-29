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
    p.sound = flag(@"sound", YES);
    p.soundInSilent = flag(@"soundInSilent", NO);
    p.glow = flag(@"glow", YES);
    p.sway = flag(@"sway", YES);
    p.holdToMove = flag(@"holdToMove", YES);
    // Up to 1.1 there was only a left or right side.
    double side = [text(@"side", @"right") isEqual:@"left"] ? 0 : TG_DEFAULT_POSITION;
    p.position = MIN(MAX([readPref(@"position", NSNumber.class, @(side)) doubleValue], 0), 1);
    p.chain = ![text(@"style", @"chain") isEqual:@"cord"];
    p.design = text(@"design", @"bulb");
    p.color = text(@"color", @"brass");
    p.cordColor = text(@"cordColor", @"auto");
    p.length = [readPref(@"length", NSNumber.class, @(TG_DEFAULT_LENGTH)) doubleValue];
    p.shortAction = text(@"shortAction", @"flashlight");
    p.longAction = text(@"longAction", @"dnd");
    p.doubleAction = text(@"doubleAction", @"none");
    return p;
}

- (void)savePlacement {
    CFPreferencesSetAppValue(CFSTR("position"), (__bridge CFNumberRef)@(self.position), TG_DOMAIN);
    CFPreferencesSetAppValue(CFSTR("length"), (__bridge CFNumberRef)@(self.length), TG_DOMAIN);
    CFPreferencesAppSynchronize(TG_DOMAIN);
}

@end
