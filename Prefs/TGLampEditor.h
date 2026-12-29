#import <UIKit/UIKit.h>

// Turns a picture into a lamp: cut it out, shape it, size it, name it.
@interface TGLampEditor : UIViewController
- (instancetype)initWithPicture:(UIImage *)picture done:(void (^)(NSDictionary *lamp))done;
@end
