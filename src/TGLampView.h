#import "TGPendant.h"
#import "TGPrefs.h"
#import "TGRope.h"

// A lamp hanging on its cord, with physics. Used on the Lock Screen and in the Placement preview,
// so both always look the same.
@interface TGLampView : UIView {
@protected
    TGRope _rope;
    TGPendantInfo _info;
    TGPrefs *_prefs;
}
- (void)applyPrefs:(TGPrefs *)prefs;
- (void)hang;                                 // at rest, where the settings say
- (void)moveToX:(CGFloat)x length:(CGFloat)length; // swings along; also updates the prefs object
- (void)setLit:(BOOL)lit;
@property (nonatomic) BOOL still;             // stops a moving lamp on its first frame, such as while the screen is off
- (void)nudge:(CGFloat)velocity;
- (void)start;
- (void)pause;                                // stops all drawing until something moves the lamp
- (CGPoint)tip;                               // where the cord meets the lamp
- (CGRect)lampFrame;                          // of the lamp at rest
- (BOOL)lampContains:(CGPoint)point margin:(CGFloat)margin;
@end
