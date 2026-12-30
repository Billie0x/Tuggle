#import <UIKit/UIKit.h>

#define TG_DOMAIN CFSTR("com.tuggle.tweak")
#define TG_CHANGED CFSTR("com.tuggle.tweak/changed")

#define TG_DEFAULT_POSITION 1.0
#define TG_DEFAULT_LENGTH 120.0

// A snapshot of the settings. Defaults must match Prefs/Resources/Root.plist.
@interface TGPrefs : NSObject
@property (nonatomic) BOOL enabled, showInNotificationCenter, haptics, label, glow, sway, holdToMove, sound, soundInSilent;
@property (nonatomic) CGFloat position; // across the screen: 0 = left, 1 = right
@property (nonatomic) CGFloat length;   // of the cord, in points
@property (nonatomic, copy) NSString *shortAction, *longAction, *doubleAction, *design, *color, *cordColor; // see TGPendant.h for colors
@property (nonatomic, copy) NSString *style; // of the cord, see TGCordLayer.h
+ (instancetype)current;
- (void)savePlacement; // stores position and length
@end
