#import <UIKit/UIKit.h>

// The lamp designs. Shared by the tweak and its settings page.
// The artwork comes from tools/art and is stored inside each binary, so there are no file
// paths to go wrong between rootless and roothide.

typedef struct {
    CGFloat height; // of the visible part, from the top
    CGFloat lightY; // where the light shines from
} TGPendantInfo;

extern const CGSize TGPendantSize;

NSArray<NSString *> *TGDesigns(void); // the built-in ones; TGLamps.h has the custom ones
NSString *TGDesignName(NSString *design);
TGPendantInfo TGPendantInfoFor(NSString *design);

NSArray<NSString *> *TGColors(void);
NSString *TGColorName(NSString *color);
UIColor *TGPaint(NSString *color); // falls back to brass

UIImage *TGPendantImage(NSString *design, NSString *color, BOOL lit);
// Data that the Makefile stored in this binary.
NSData *TGEmbedded(NSString *section);
// A soft round light, clear at its edges.
CAGradientLayer *TGGlowLayer(CGFloat diameter);
