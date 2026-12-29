#import "TGHeaderView.h"
#import "TGPickerCell.h"
#import "../src/TGPendant.h"
#import "../src/TGPrefs.h"
#import "../src/TGSound.h"

static UIImage *picture(Class owner, NSString *name) {
    return [UIImage imageNamed:name inBundle:[NSBundle bundleForClass:owner] compatibleWithTraitCollection:nil];
}

static UILabel *makeLabel(NSString *text, UIFont *font, UIColor *color) {
    UILabel *l = [UILabel new];
    l.text = text;
    l.font = font;
    l.textColor = color;
    l.numberOfLines = 0;
    return l;
}

@implementation TGHeaderView {
    UIView *_card;
    CAGradientLayer *_background;
    UIImageView *_logo;
    UILabel *_title, *_subtitle, *_version;
    UIControl *_lamp; // hangs from the top edge and turns around that point
    CAShapeLayer *_chain;
    CALayer *_glow;
    UIImageView *_pendant;
    BOOL _lit;
}

- (instancetype)initWithFrame:(CGRect)frame {
    if (!(self = [super initWithFrame:frame])) return nil;
    _lit = YES;

    _card = [UIView new];
    _card.clipsToBounds = YES;
    _card.layer.cornerRadius = 26;
    _card.layer.cornerCurve = kCACornerCurveContinuous;
    [self addSubview:_card];

    _background = [CAGradientLayer layer];
    _background.colors = @[(id)[UIColor colorWithRed:0.62 green:0.09 blue:0.13 alpha:1].CGColor,
                           (id)[UIColor colorWithRed:0.24 green:0.04 blue:0.11 alpha:1].CGColor,
                           (id)[UIColor colorWithRed:0.07 green:0.04 blue:0.10 alpha:1].CGColor];
    _background.startPoint = CGPointZero;
    _background.endPoint = CGPointMake(1, 1);
    [_card.layer addSublayer:_background];

    _logo = [[UIImageView alloc] initWithImage:picture(self.class, @"logo")];
    _logo.layer.cornerRadius = 13;
    _logo.layer.cornerCurve = kCACornerCurveContinuous;
    _logo.clipsToBounds = YES;
    [_card addSubview:_logo];

    UIFont *heavy = [UIFont systemFontOfSize:34 weight:UIFontWeightHeavy];
    UIFontDescriptor *rounded = [heavy.fontDescriptor fontDescriptorWithDesign:UIFontDescriptorSystemDesignRounded];
    _title = makeLabel(@"Tuggle", rounded ? [UIFont fontWithDescriptor:rounded size:34] : heavy, UIColor.whiteColor);
    _subtitle = makeLabel(@"Pull the lamp.\nFlip a switch.", [UIFont systemFontOfSize:15 weight:UIFontWeightMedium], [UIColor colorWithWhite:1 alpha:0.75]);
    NSString *version = [[NSBundle bundleForClass:self.class] objectForInfoDictionaryKey:@"CFBundleShortVersionString"];
    _version = makeLabel([@"Version " stringByAppendingString:version ?: @"?"], [UIFont systemFontOfSize:12 weight:UIFontWeightSemibold], UIColor.whiteColor);
    _version.textAlignment = NSTextAlignmentCenter;
    _version.backgroundColor = [UIColor colorWithWhite:1 alpha:0.16];
    _version.layer.cornerRadius = 12;
    _version.clipsToBounds = YES;
    for (UIView *v in @[_title, _subtitle, _version]) [_card addSubview:v];

    _lamp = [UIControl new];
    _lamp.layer.anchorPoint = CGPointMake(0.5, 0);
    _lamp.bounds = CGRectMake(0, 0, 110, 190);
    [_lamp addTarget:self action:@selector(pull) forControlEvents:UIControlEventTouchUpInside];
    _lamp.isAccessibilityElement = YES;
    _lamp.accessibilityLabel = @"Preview lamp";
    _lamp.accessibilityTraits = UIAccessibilityTraitButton;
    _chain = [CAShapeLayer layer];
    _chain.lineCap = kCALineCapRound;
    UIBezierPath *line = [UIBezierPath bezierPath];
    [line moveToPoint:CGPointMake(55, -30)];
    [line addLineToPoint:CGPointMake(55, 72)];
    _chain.path = line.CGPath;
    _glow = TGGlowLayer(240);
    [_lamp.layer addSublayer:_glow];
    [_lamp.layer addSublayer:_chain];
    _pendant = [[UIImageView alloc] initWithFrame:CGRectMake(55 - 36, 72, 72, 108)];
    [_lamp addSubview:_pendant];
    [_card addSubview:_lamp];

    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(refresh) name:TGStyleChanged object:nil];
    [self refresh];
    return self;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    _card.frame = CGRectInset(self.bounds, 16, 10);
    CGFloat w = _card.bounds.size.width;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    _background.frame = _card.bounds;
    [CATransaction commit];
    CGFloat textWidth = w - 22 - 130;
    _logo.frame = CGRectMake(22, 22, 56, 56);
    _title.frame = CGRectMake(22, 88, textWidth, 42);
    _subtitle.frame = CGRectMake(22, 128, textWidth, 40);
    _version.frame = CGRectMake(22, 178, 104, 24);
    _lamp.center = CGPointMake(w - 72, 0); // its anchor is the top edge
}

- (void)refresh {
    NSString *design = TGStoredString(@"design", @"bulb"), *color = TGStoredString(@"color", @"brass");
    _pendant.image = TGPendantImage(design, color, _lit);
    BOOL chain = ![TGStoredString(@"style", @"chain") isEqual:@"cord"];
    _chain.lineWidth = chain ? 4.4 : 2.6;
    _chain.lineDashPattern = chain ? @[@0.01, @6] : nil;
    _chain.strokeColor = TGCordPaint(TGStoredString(@"cordColor", @"auto"), color, chain).CGColor;
    _glow.position = CGPointMake(55, 72 + TGPendantInfoFor(design).lightY * 1.2);
    _glow.opacity = _lit ? 1 : 0;
}

- (void)pull {
    [[[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleRigid] impactOccurred];
    if ([TGPrefs current].sound) TGPlayClick(1, NO);
    [UIView animateWithDuration:0.12 animations:^{
        self->_lamp.transform = CGAffineTransformMakeTranslation(0, 22);
    } completion:^(BOOL finished) {
        self->_lit = !self->_lit;
        [self refresh];
        self->_lamp.transform = CGAffineTransformRotate(CGAffineTransformMakeTranslation(0, 22), 0.07);
        [UIView animateWithDuration:0.9 delay:0 usingSpringWithDamping:0.28 initialSpringVelocity:0
                            options:UIViewAnimationOptionAllowUserInteraction animations:^{
            self->_lamp.transform = CGAffineTransformIdentity;
        } completion:nil];
    }];
}

@end

@implementation TGCreditView {
    UIStackView *_row;
}

- (instancetype)initWithFrame:(CGRect)frame {
    if (!(self = [super initWithFrame:frame])) return nil;
    UIImageView *avatar = [[UIImageView alloc] initWithImage:picture(self.class, @"avatar")];
    avatar.contentMode = UIViewContentModeScaleAspectFill;
    avatar.clipsToBounds = YES;
    avatar.layer.cornerRadius = 24;
    avatar.layer.borderWidth = 2;
    avatar.layer.borderColor = TGAccent().CGColor;
    [avatar.widthAnchor constraintEqualToConstant:48].active = YES;
    [avatar.heightAnchor constraintEqualToConstant:48].active = YES;
    UILabel *name = makeLabel(@"Made By Billie", [UIFont systemFontOfSize:17 weight:UIFontWeightSemibold], UIColor.labelColor);

    _row = [[UIStackView alloc] initWithArrangedSubviews:@[avatar, name]];
    _row.alignment = UIStackViewAlignmentCenter;
    _row.spacing = 12;
    _row.translatesAutoresizingMaskIntoConstraints = NO;
    [self addSubview:_row];
    [_row.centerXAnchor constraintEqualToAnchor:self.centerXAnchor].active = YES;
    [_row.centerYAnchor constraintEqualToAnchor:self.centerYAnchor].active = YES;
    return self;
}

@end
