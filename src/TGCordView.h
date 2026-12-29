#import "TGLampView.h"

// The lamp on the Lock Screen: pull it to run actions, hold it to move it.
// Covers the whole screen but only catches touches on the lamp.
@interface TGCordView : TGLampView
- (void)refreshGlow;  // catches up if the switch was changed somewhere else
// While awake, the light follows its switch no matter what flips it: Control Center, Siri, anything.
@property (nonatomic) BOOL awake;
- (void)sway;         // a small swing, for when the screen wakes
@end
