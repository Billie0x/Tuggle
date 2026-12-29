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
NSArray<NSString *> *TGDesignGroups(void);              // names of the groups they come in
NSArray<NSString *> *TGDesignsInGroup(NSUInteger group);
NSString *TGDesignName(NSString *design);
TGPendantInfo TGPendantInfoFor(NSString *design);

// A color is one of these names, or any other color as "#RRGGBB".
NSArray<NSString *> *TGColors(void);
BOOL TGIsColor(id color);
NSString *TGColorName(NSString *color);
UIColor *TGPaint(NSString *color); // falls back to brass
NSString *TGHexColor(UIColor *color);
// The cord has its own color. Anything that isn't a color means automatic: a chain matches
// the lamp and a plain cord is white.
UIColor *TGCordPaint(NSString *cordColor, NSString *lampColor, BOOL chain);

UIImage *TGPendantImage(NSString *design, NSString *color, BOOL lit);
// Data that the Makefile stored in this binary.
NSData *TGEmbedded(NSString *section);
// A soft round light, clear at its edges.
CAGradientLayer *TGGlowLayer(CGFloat diameter);
