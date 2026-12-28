#import "TGPrefs.h"

// Covers the whole Lock Screen but only catches touches on the bead.
@interface TGCordView : UIView
- (void)applyPrefs:(TGPrefs *)prefs;
- (void)refreshGlow;  // lights the bead if the short pull's switch is on
- (void)sway;         // a small swing, for when the screen wakes
- (void)pause;        // stops all drawing until something moves the cord again
@end
