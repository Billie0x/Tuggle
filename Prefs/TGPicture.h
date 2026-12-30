#import <UIKit/UIKit.h>

typedef NS_ENUM(NSInteger, TGShape) { TGShapeOriginal, TGShapeRounded, TGShapeCircle };

// Reads any picture file, turned the right way up. One frame for a still picture. For a GIF or
// another moving picture, up to TGMaxFrames from its first seconds, evenly spaced in time, and
// `seconds` says how long they take together. nil if it isn't a picture.
NSArray<UIImage *> *TGLoadFrames(NSData *data, double *seconds);
// The first frame only, made no larger than this many pixels.
UIImage *TGLoadPicture(NSData *data, CGFloat maxPixels);
// Takes the "strip" of a moving lamp apart again. nil if it isn't one.
NSArray<UIImage *> *TGSplitStrip(NSData *strip, NSUInteger frames);

// Turns frames into the picture parts of a lamp (see TGLamps.h).
// nil if removing the background left nothing. Slow for many frames, but works on any thread.
NSDictionary *TGMakeLampPicture(NSArray<UIImage *> *frames, double seconds, double removeBackground, TGShape shape, CGFloat size);
