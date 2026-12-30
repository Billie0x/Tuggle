#import <UIKit/UIKit.h>
#import "TGCurve.h"

NSArray<NSString *> *TGCords(void); // the styles
NSString *TGCordName(NSString *style);

// Draws the cord in any style. Shared by the Lock Screen and every preview.
@interface TGCordLayer : CALayer
- (void)useStyle:(NSString *)style cordColor:(NSString *)cordColor lampColor:(NSString *)lampColor;
// From the top down to the lamp. `rest` is the length when nobody pulls, so that leaves and
// bulbs move apart as the cord stretches, and none are added.
- (void)drawAlong:(const TGSpot *)nodes count:(int)count rest:(CGFloat)rest;
- (void)drawFrom:(CGPoint)top to:(CGPoint)bottom;
- (void)setLit:(BOOL)lit; // fairy lights shine along with the lamp
@end
