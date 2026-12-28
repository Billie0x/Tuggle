#import <UIKit/UIKit.h>

#define TG_DOMAIN CFSTR("com.tuggle.tweak")
#define TG_CHANGED CFSTR("com.tuggle.tweak/changed")

// A snapshot of the settings. Defaults must match Prefs/Resources/Root.plist.
@interface TGPrefs : NSObject
@property (nonatomic) BOOL enabled, showInNotificationCenter, onLeft, chain, haptics, label, glow, sway;
@property (nonatomic) CGFloat length;
@property (nonatomic, copy) NSString *shortAction, *longAction, *doubleAction, *design, *color;
+ (instancetype)current;
@end
