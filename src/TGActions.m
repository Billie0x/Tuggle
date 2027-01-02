#import "TGActions.h"
#import <dlfcn.h>
#import <objc/message.h>

// Everything here is private API that shifts between iOS versions. Each call is looked up at
// runtime and checked first, so a missing one gives "not available" instead of a crash.

static BOOL can(id target, NSString *sel) {
    return target && [target respondsToSelector:NSSelectorFromString(sel)];
}

static id getObj(id target, NSString *sel) {
    if (!can(target, sel)) return nil;
    return ((id (*)(id, SEL))objc_msgSend)(target, NSSelectorFromString(sel));
}

static TGState getBool(id target, NSString *sel) {
    if (!can(target, sel)) return TGStateUnknown;
    return ((BOOL (*)(id, SEL))objc_msgSend)(target, NSSelectorFromString(sel)) ? TGStateOn : TGStateOff;
}

static BOOL setBool(id target, NSString *sel, BOOL value) {
    if (!can(target, sel)) return NO;
    ((void (*)(id, SEL, BOOL))objc_msgSend)(target, NSSelectorFromString(sel), value);
    return YES;
}

static BOOL call(id target, NSString *sel) {
    if (!can(target, sel)) return NO;
    ((void (*)(id, SEL))objc_msgSend)(target, NSSelectorFromString(sel));
    return YES;
}

static id shared(NSString *cls, NSString *sel) {
    return getObj(NSClassFromString(cls), sel);
}

static void *load(NSString *framework) {
    NSString *path = [NSString stringWithFormat:@"/System/Library/PrivateFrameworks/%@.framework/%@", framework, framework];
    return dlopen(path.UTF8String, RTLD_NOW);
}

#pragma mark - Flashlight

// Some iPads have none. Asking for the flashlight there crashes SpringBoard, so this comes first.
static BOOL hasFlashlight(void) {
    load(@"AVFCapture");
    return getBool(NSClassFromString(@"AVFlashlight"), @"hasFlashlight") != TGStateOff;
}

static id avFlashlight(void) {
    if (!hasFlashlight()) return nil;
    static id light;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        light = [NSClassFromString(@"AVFlashlight") new];
    });
    return light;
}

static id systemFlashlight(void) {
    if (!hasFlashlight()) return nil;
    id c = shared(@"SBUIFlashlightController", @"sharedInstance");
    BOOL usable = can(c, @"level") && can(c, @"turnFlashlightOnForReason:") && can(c, @"turnFlashlightOffForReason:");
    return usable ? c : nil;
}

static TGState flashlightState(void) {
    id c = systemFlashlight();
    if (c) return ((NSUInteger (*)(id, SEL))objc_msgSend)(c, NSSelectorFromString(@"level")) > 0;
    id av = avFlashlight();
    if (!can(av, @"flashlightLevel")) return TGStateUnknown;
    return ((float (*)(id, SEL))objc_msgSend)(av, NSSelectorFromString(@"flashlightLevel")) > 0;
}

static BOOL setFlashlight(BOOL on) {
    id c = systemFlashlight();
    if (c) {
        SEL sel = NSSelectorFromString(on ? @"turnFlashlightOnForReason:" : @"turnFlashlightOffForReason:");
        ((void (*)(id, SEL, id))objc_msgSend)(c, sel, @"Tuggle");
        return YES;
    }
    id av = avFlashlight();
    if (!can(av, @"setFlashlightLevel:withError:")) return NO;
    return ((BOOL (*)(id, SEL, float, NSError **))objc_msgSend)(av, NSSelectorFromString(@"setFlashlightLevel:withError:"), on ? 1 : 0, NULL);
}

#pragma mark - Do Not Disturb

// SpringBoard is only entitled to use Focus through specific client names. This is one of them.
static NSString *const kDNDClient = @"com.apple.donotdisturb.control-center.module";

static id dndService(NSString *cls) {
    load(@"DoNotDisturb");
    Class c = NSClassFromString(cls);
    if (!can(c, @"serviceForClientIdentifier:")) return nil;
    return ((id (*)(id, SEL, id))objc_msgSend)(c, NSSelectorFromString(@"serviceForClientIdentifier:"), kDNDClient);
}

static TGState dndState(void) {
    id service = dndService(@"DNDStateService");
    if (!can(service, @"queryCurrentStateWithError:")) return TGStateUnknown;
    id state = ((id (*)(id, SEL, NSError **))objc_msgSend)(service, NSSelectorFromString(@"queryCurrentStateWithError:"), NULL);
    return getBool(state, @"isActive");
}

static BOOL setDND(BOOL on) {
    id service = dndService(@"DNDModeAssertionService");
    if (!on) {
        if (!can(service, @"invalidateAllActiveModeAssertionsWithError:")) return NO;
        return ((BOOL (*)(id, SEL, NSError **))objc_msgSend)(service, NSSelectorFromString(@"invalidateAllActiveModeAssertionsWithError:"), NULL);
    }
    Class details = NSClassFromString(@"DNDModeAssertionDetails");
    NSString *make = @"userRequestedAssertionDetailsWithIdentifier:modeIdentifier:lifetime:";
    if (!can(details, make) || !can(service, @"takeModeAssertionWithDetails:error:")) return NO;
    id request = ((id (*)(id, SEL, id, id, id))objc_msgSend)(details, NSSelectorFromString(make),
        kDNDClient, @"com.apple.donotdisturb.mode.default", nil);
    return ((id (*)(id, SEL, id, NSError **))objc_msgSend)(service, NSSelectorFromString(@"takeModeAssertionWithDetails:error:"), request, NULL) != nil;
}

#pragma mark - Low Power Mode

static BOOL setLowPower(BOOL on) {
    load(@"LowPowerMode");
    id mode = shared(@"_PMLowPowerMode", @"sharedInstance");
    if (!can(mode, @"setPowerMode:fromSource:")) return NO;
    ((void (*)(id, SEL, NSInteger, id))objc_msgSend)(mode, NSSelectorFromString(@"setPowerMode:fromSource:"), on, @"SpringBoard");
    return YES;
}

#pragma mark - Silent Mode

static id ringer(void) {
    return getObj(UIApplication.sharedApplication, @"ringerControl")
        ?: getObj(shared(@"SBMainWorkspace", @"sharedInstance"), @"ringerControl");
}

static TGState silentState(void) {
    TGState s = getBool(ringer(), @"isRingerMuted");
    return s != TGStateUnknown ? s : getBool(ringer(), @"_accessibilityIsRingerMuted");
}

static BOOL setSilent(BOOL on) {
    id r = ringer();
    NSString *modern = @"setRingerMuted:withFeedback:reason:clientType:"; // iOS 17
    if (can(r, modern)) {
        ((void (*)(id, SEL, BOOL, BOOL, id, unsigned))objc_msgSend)(r, NSSelectorFromString(modern), on, YES, @"Tuggle", 0);
        return YES;
    }
    return setBool(r, @"setRingerMuted:", on);
}

#pragma mark - Night Shift

typedef struct {
    BOOL active, enabled, sunSchedulePermitted;
    int mode;
    struct { struct { int hour, minute; } from, to; } schedule;
    unsigned long long disableFlags;
    BOOL available;
} TGBlueLightStatus;

static id nightShift(void) {
    static id client;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        load(@"CoreBrightness");
        client = [NSClassFromString(@"CBBlueLightClient") new];
    });
    return client;
}

static TGState nightShiftState(void) {
    if (!can(nightShift(), @"getBlueLightStatus:")) return TGStateUnknown;
    // Spare room in case a future iOS adds fields to the end.
    union { TGBlueLightStatus status; char spare[256]; } u = {0};
    BOOL ok = ((BOOL (*)(id, SEL, void *))objc_msgSend)(nightShift(), NSSelectorFromString(@"getBlueLightStatus:"), &u);
    return ok ? (u.status.enabled ? TGStateOn : TGStateOff) : TGStateUnknown;
}

#pragma mark - Radios

static id bluetooth(void) {
    load(@"BluetoothManager");
    return shared(@"BluetoothManager", @"sharedInstance");
}

static BOOL setBluetooth(BOOL on) {
    BOOL a = setBool(bluetooth(), @"setPowered:", on);
    BOOL b = setBool(bluetooth(), @"setEnabled:", on);
    return a || b;
}

// From iOS 27, SpringBoard hands these out itself.
static id wifi(void) {
    return shared(@"SBWiFiManager", @"sharedInstance") ?: getObj(UIApplication.sharedApplication, @"wifiManager");
}

static id airplane(void) {
    return shared(@"SBAirplaneModeController", @"sharedInstance") ?: getObj(UIApplication.sharedApplication, @"airplaneModeController");
}

#pragma mark - Dark Mode and rotation

static id styleArbiter(void) { return shared(@"UIUserInterfaceStyleArbiter", @"sharedInstance"); }

static TGState darkState(void) {
    if (!can(styleArbiter(), @"currentStyle")) return TGStateUnknown;
    return ((NSInteger (*)(id, SEL))objc_msgSend)(styleArbiter(), NSSelectorFromString(@"currentStyle")) == UIUserInterfaceStyleDark;
}

static id rotation(void) { return shared(@"SBOrientationLockManager", @"sharedInstance"); }

#pragma mark - Media

enum { kMediaToggle = 2, kMediaNext = 4, kMediaPrevious = 5 };

static BOOL sendMedia(int command) {
    Boolean (*send)(int, CFDictionaryRef) = dlsym(load(@"MediaRemote"), "MRMediaRemoteSendCommand");
    return send && send(command, NULL);
}

#pragma mark - System

static BOOL screenshot(void) {
    if (call(UIApplication.sharedApplication, @"takeScreenshot")) return YES;
    id manager = getObj(UIApplication.sharedApplication, @"screenshotManager");
    if (!can(manager, @"saveScreenshotsWithCompletion:")) return NO;
    ((void (*)(id, SEL, id))objc_msgSend)(manager, NSSelectorFromString(@"saveScreenshotsWithCompletion:"), nil);
    return YES;
}

static BOOL respring(void) {
    Class action = NSClassFromString(@"SBSRelaunchAction");
    id service = shared(@"FBSSystemService", @"sharedService");
    NSString *make = @"actionWithReason:options:targetURL:";
    if (!can(action, make) || !can(service, @"sendActions:withResult:")) return NO;
    const NSUInteger restartRenderServer = 1 << 0, fadeToBlack = 1 << 2;
    id relaunch = ((id (*)(id, SEL, id, NSUInteger, id))objc_msgSend)(action, NSSelectorFromString(make),
        @"Tuggle", restartRenderServer | fadeToBlack, nil);
    if (!relaunch) return NO;
    ((void (*)(id, SEL, id, id))objc_msgSend)(service, NSSelectorFromString(@"sendActions:withResult:"), [NSSet setWithObject:relaunch], nil);
    return YES;
}

#pragma mark - Public

static NSDictionary<NSString *, NSString *> *switchNames(void) {
    return @{
        @"flashlight": @"Flashlight", @"dnd": @"Do Not Disturb", @"dark": @"Dark Mode",
        @"lowpower": @"Low Power Mode", @"rotation": @"Rotation Lock", @"silent": @"Silent Mode",
        @"wifi": @"Wi-Fi", @"bluetooth": @"Bluetooth", @"airplane": @"Airplane Mode", @"nightshift": @"Night Shift",
    };
}

BOOL TGIsSwitch(NSString *action) {
    return switchNames()[action ?: @""] != nil;
}

static TGState readState(NSString *a) {
    if ([a isEqual:@"flashlight"]) return flashlightState();
    if ([a isEqual:@"dnd"]) return dndState();
    if ([a isEqual:@"dark"]) return darkState();
    if ([a isEqual:@"lowpower"]) return NSProcessInfo.processInfo.lowPowerModeEnabled;
    if ([a isEqual:@"rotation"]) return getBool(rotation(), @"isUserLocked");
    if ([a isEqual:@"silent"]) return silentState();
    if ([a isEqual:@"wifi"]) return getBool(wifi(), @"wiFiEnabled");
    if ([a isEqual:@"bluetooth"]) return getBool(bluetooth(), @"powered");
    if ([a isEqual:@"airplane"]) return getBool(airplane(), @"isInAirplaneMode");
    if ([a isEqual:@"nightshift"]) return nightShiftState();
    return TGStateUnknown;
}

static BOOL writeState(NSString *a, BOOL on) {
    if ([a isEqual:@"flashlight"]) return setFlashlight(on);
    if ([a isEqual:@"dnd"]) return setDND(on);
    if ([a isEqual:@"dark"]) return call(styleArbiter(), @"toggleCurrentStyle");
    if ([a isEqual:@"lowpower"]) return setLowPower(on);
    if ([a isEqual:@"rotation"]) return call(rotation(), on ? @"lock" : @"unlock");
    if ([a isEqual:@"silent"]) return setSilent(on);
    if ([a isEqual:@"wifi"]) return setBool(wifi(), @"setWiFiEnabled:", on);
    if ([a isEqual:@"bluetooth"]) return setBluetooth(on);
    if ([a isEqual:@"airplane"]) return setBool(airplane(), @"setInAirplaneMode:", on);
    if ([a isEqual:@"nightshift"]) return setBool(nightShift(), @"setEnabled:", on);
    return NO;
}

// These two wait on another process, which must never hold up the Lock Screen.
static dispatch_queue_t queueFor(NSString *action) {
    static dispatch_queue_t slow;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ slow = dispatch_queue_create("com.tuggle.actions", DISPATCH_QUEUE_SERIAL); });
    BOOL isSlow = [action isEqual:@"dnd"] || [action isEqual:@"lowpower"];
    return isSlow ? slow : dispatch_get_main_queue();
}

void TGQueryState(NSString *action, void (^completion)(TGState)) {
    dispatch_async(queueFor(action), ^{
        TGState state = TGStateUnknown;
        @try { state = readState(action); }
        @catch (NSException *e) { NSLog(@"[Tuggle] reading %@ failed: %@", action, e); }
        dispatch_async(dispatch_get_main_queue(), ^{ completion(state); });
    });
}

static NSString *runSwitch(NSString *action, NSString *name) {
    TGState before = readState(action);
    if (before == TGStateUnknown) return [name stringByAppendingString:@" not available"];
    BOOL on = before == TGStateOff;
    if (!writeState(action, on)) return [name stringByAppendingString:@" not available"];
    return [NSString stringWithFormat:@"%@ %@", name, on ? @"On" : @"Off"];
}

static NSString *runOneShot(NSString *a) {
    if ([a isEqual:@"playpause"]) return sendMedia(kMediaToggle) ? @"Play/Pause" : @"Nothing to play";
    if ([a isEqual:@"next"]) return sendMedia(kMediaNext) ? @"Next Track" : @"Nothing to play";
    if ([a isEqual:@"previous"]) return sendMedia(kMediaPrevious) ? @"Previous Track" : @"Nothing to play";
    // Quiet when they work: a label would end up in the screenshot or on a dark screen.
    if ([a isEqual:@"screenshot"]) return screenshot() ? nil : @"Screenshot not available";
    if ([a isEqual:@"lock"]) return call(UIApplication.sharedApplication, @"_simulateLockButtonPress") ? nil : @"Lock not available";
    if ([a isEqual:@"respring"]) return respring() ? nil : @"Respring not available";
    return nil;
}

void TGRunAction(NSString *action, void (^completion)(NSString *)) {
    dispatch_async(queueFor(action), ^{
        NSString *name = switchNames()[action], *label;
        @try { label = name ? runSwitch(action, name) : runOneShot(action); }
        @catch (NSException *e) {
            NSLog(@"[Tuggle] %@ failed: %@", action, e);
            label = @"That didn't work";
        }
        dispatch_async(dispatch_get_main_queue(), ^{ completion(label); });
    });
}
