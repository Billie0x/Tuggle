#import "TGPendant.h"

// Lamps people made from their own pictures. They live in Tuggle's settings, so the Lock Screen
// and the settings page read them the same way on rootless and roothide.
//
// A lamp is a dictionary: id (starts with "custom-"), name, png (the picture, 3 pixels to a
// point) and hook (how far below the picture's top, in points, the cord should reach).
// A moving lamp also has strip (all frames in one PNG, one below the other), hooks (one for
// each frame) and seconds (how long they take together). Its png is the first frame.

extern const NSUInteger TGMaxLamps, TGMaxMoving; // of all lamps, and of those how many may move
extern const NSUInteger TGMaxFrames, TGMaxStripBytes;
extern const CGSize TGLampPictureSize; // the most room a picture gets, in points

BOOL TGIsCustomDesign(NSString *design);
NSArray<NSDictionary *> *TGLamps(void);
NSDictionary *TGLampWithID(NSString *identifier); // nil if there is none
void TGStoreLamps(NSArray<NSDictionary *> *lamps);
NSDictionary *TGCheckedLamp(id candidate);        // nil unless every part has the right type and size

UIImage *TGLampImage(NSDictionary *lamp, NSString *color, BOOL lit);
TGPendantArt *TGLampArt(NSDictionary *lamp, NSString *color, BOOL lit);
NSUInteger TGCountMoving(NSArray<NSDictionary *> *lamps);
TGPendantInfo TGLampInfo(NSDictionary *lamp);
