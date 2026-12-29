#import <UIKit/UIKit.h>

typedef NS_ENUM(NSInteger, TGState) {
    TGStateUnknown = -1, // not a switch, or this iOS version won't tell us
    TGStateOff = 0,
    TGStateOn = 1,
};

// Runs an action by its id (see Prefs/Resources/Root.plist). `label` is what to show the user,
// or nil for actions that should stay quiet. Call on the main thread; completion is on main too.
void TGRunAction(NSString *action, void (^completion)(NSString *label));

// Whether the action turns something on and off, rather than just doing something once.
BOOL TGIsSwitch(NSString *action);

// Asks whether the action's switch is on right now. Completion is on the main thread.
void TGQueryState(NSString *action, void (^completion)(TGState state));
