#import <UIKit/UIKit.h>

typedef NS_ENUM(NSInteger, TGShape) { TGShapeOriginal, TGShapeRounded, TGShapeCircle };

// Reads any picture file, turned the right way up and made no larger than this many pixels.
// nil if it isn't a picture.
UIImage *TGLoadPicture(NSData *data, CGFloat maxPixels);

// Turns a picture into the "png" and "hook" of a lamp (see TGLamps.h).
// nil if removing the background left nothing.
NSDictionary *TGMakeLampPicture(UIImage *picture, double removeBackground, TGShape shape, CGFloat size);
