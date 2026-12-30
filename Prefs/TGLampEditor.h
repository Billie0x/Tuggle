#import <UIKit/UIKit.h>

// Turns a picture, or the frames of a moving one, into a lamp: cut it out, shape it, size it, name it.
@interface TGLampEditor : UIViewController
- (instancetype)initWithFrames:(NSArray<UIImage *> *)frames seconds:(double)seconds done:(void (^)(NSDictionary *lamp))done;
@end
