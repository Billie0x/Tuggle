#import <notify.h>
#import <objc/runtime.h>
#import "TGCordView.h"

@interface CSCoverSheetViewController : UIViewController
- (BOOL)isPasscodeLockVisible;
@end

@interface SBLockScreenManager : NSObject
+ (instancetype)sharedInstance;
- (BOOL)isUILocked;
@end

static TGPrefs *prefs;
static TGCordView *cord;
static __weak CSCoverSheetViewController *sheet;
static BOOL screenOff;

static BOOL isLocked(void) {
    SBLockScreenManager *m = [%c(SBLockScreenManager) sharedInstance];
    return [m respondsToSelector:@selector(isUILocked)] ? [m isUILocked] : YES;
}

// The Lock Screen doubles as Notification Center once the phone is unlocked. There, only the
// setting counts: iOS may still call the passcode visible after it was used to unlock.
static void updateHidden(void) {
    CSCoverSheetViewController *vc = sheet;
    if (!isLocked()) cord.hidden = !prefs.showInNotificationCenter;
    else cord.hidden = [vc respondsToSelector:@selector(isPasscodeLockVisible)] && [vc isPasscodeLockVisible];
}

// Puts the cord on the Lock Screen, or takes it off, to match the settings and what is showing.
static void refresh(void) {
    CSCoverSheetViewController *vc = sheet;
    if (!vc.isViewLoaded) return;
    if (!prefs.enabled) {
        cord.awake = NO;
        [cord removeFromSuperview];
        cord = nil;
        return;
    }
    if (!cord) {
        cord = [[TGCordView alloc] initWithFrame:vc.view.bounds];
        [cord applyPrefs:prefs];
    }
    if (cord.superview != vc.view) {
        cord.frame = vc.view.bounds;
        [vc.view addSubview:cord];
    } else {
        [vc.view bringSubviewToFront:cord];
    }
    updateHidden();
    cord.awake = !screenOff;
    [cord refreshGlow];
}

static void passcodeChanged(BOOL visible) {
    if (visible && isLocked()) cord.hidden = YES;
    else refresh();
}

%group LockScreen
%hook CSCoverSheetViewController

- (void)viewWillAppear:(BOOL)animated {
    %orig;
    sheet = self;
    refresh();
}

// Also runs while the screen is being pulled down, so the lamp is right from the start.
- (void)viewWillLayoutSubviews {
    %orig;
    if (self == sheet) updateHidden();
}

- (void)viewDidAppear:(BOOL)animated {
    %orig;
    refresh();
    [cord sway];
}

- (void)viewDidDisappear:(BOOL)animated {
    %orig;
    cord.awake = NO;
    [cord pause];
}

%end
%end

// The passcode method gained an argument over the years. Only the ones that exist get hooked.
%group Passcode3
%hook CSCoverSheetViewController
- (void)setPasscodeLockVisible:(BOOL)visible animated:(BOOL)animated completion:(id)completion {
    %orig;
    passcodeChanged(visible);
}
%end
%end

%group Passcode4
%hook CSCoverSheetViewController
- (void)setPasscodeLockVisible:(BOOL)visible animated:(BOOL)animated forceBiometricPresentation:(BOOL)force completion:(id)completion {
    %orig;
    passcodeChanged(visible);
}
%end
%end

static void prefsChanged(CFNotificationCenterRef c, void *o, CFStringRef n, const void *obj, CFDictionaryRef i) {
    dispatch_async(dispatch_get_main_queue(), ^{
        prefs = [TGPrefs current];
        [cord applyPrefs:prefs];
        refresh();
    });
}

%ctor {
    @autoreleasepool {
        Class sheetClass = objc_getClass("CSCoverSheetViewController");
        if (!sheetClass) {
            NSLog(@"[Tuggle] no Lock Screen class on this iOS version, doing nothing");
            return;
        }
        prefs = [TGPrefs current];
        CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(), NULL, prefsChanged,
            TG_CHANGED, NULL, CFNotificationSuspensionBehaviorCoalesce);

        %init(LockScreen);
        if (class_getInstanceMethod(sheetClass, @selector(setPasscodeLockVisible:animated:completion:))) %init(Passcode3);
        if (class_getInstanceMethod(sheetClass, @selector(setPasscodeLockVisible:animated:forceBiometricPresentation:completion:))) %init(Passcode4);

        int token;
        notify_register_dispatch("com.apple.springboard.hasBlankedScreen", &token, dispatch_get_main_queue(), ^(int t) {
            uint64_t blanked = 0;
            notify_get_state(t, &blanked);
            screenOff = blanked != 0;
            if (screenOff) {
                cord.awake = NO;
                [cord pause];
            } else if (sheet.viewIfLoaded.window) {
                refresh();
                [cord sway];
            }
        });
        // The phone may only count as locked a moment after the Lock Screen appears.
        notify_register_dispatch("com.apple.springboard.lockstate", &token, dispatch_get_main_queue(), ^(int t) {
            if (isLocked()) refresh();
        });
    }
}
