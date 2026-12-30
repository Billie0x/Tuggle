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
// The cord has its own color. Anything that isn't a color means automatic, which depends on
// the style (see TGCordLayer.h): a ball chain matches the lamp, vines are green, and so on.
UIColor *TGCordPaint(NSString *cordColor, NSString *lampColor, NSString *style);

UIImage *TGPendantImage(NSString *design, NSString *color, BOOL lit); // stands still

// A lamp ready for a layer. A moving one has all its frames in one picture, one below the other.
@interface TGPendantArt : NSObject
@property (nonatomic, strong) UIImage *image;
@property (nonatomic) NSUInteger frames;
@property (nonatomic) double seconds;
- (void)showOn:(CALayer *)layer moving:(BOOL)moving;
@end
TGPendantArt *TGPendantArtFor(NSString *design, NSString *color, BOOL lit);

// Data that the Makefile stored in this binary.
NSData *TGEmbedded(NSString *section);
// A soft round light, clear at its edges.
CAGradientLayer *TGGlowLayer(CGFloat diameter);
