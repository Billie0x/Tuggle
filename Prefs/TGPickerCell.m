#import "TGPickerCell.h"
#import "../src/TGCordLayer.h"
#import "../src/TGPendant.h"
#import "../src/TGPrefs.h"

NSNotificationName const TGStyleChanged = @"TGStyleChanged";

UIColor *TGAccent(void) {
    return [UIColor colorWithRed:0.93 green:0.27 blue:0.2 alpha:1];
}

NSString *TGStoredString(NSString *key, NSString *fallback) {
    id value = CFBridgingRelease(CFPreferencesCopyAppValue((__bridge CFStringRef)key, TG_DOMAIN));
    return [value isKindOfClass:NSString.class] ? value : fallback;
}

void TGSettingsChanged(void) {
    CFPreferencesAppSynchronize(TG_DOMAIN);
    CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(), TG_CHANGED, NULL, NULL, YES);
    [NSNotificationCenter.defaultCenter postNotificationName:TGStyleChanged object:nil];
}

void TGChoose(NSString *key, NSString *value) {
    CFPreferencesSetAppValue((__bridge CFStringRef)key, (__bridge CFStringRef)value, TG_DOMAIN);
    [[UISelectionFeedbackGenerator new] selectionChanged];
    TGSettingsChanged();
}

#pragma mark - Designs

@interface TGDesignTile : UIControl
@property (nonatomic, copy) NSString *design;
@property (nonatomic, strong) UIImageView *picture;
@property (nonatomic, strong) UILabel *name;
@end

@implementation TGDesignTile

- (instancetype)initWithDesign:(NSString *)design {
    if (!(self = [super initWithFrame:CGRectZero])) return nil;
    _design = design;
    self.layer.cornerRadius = 14;
    self.layer.cornerCurve = kCACornerCurveContinuous;
    self.layer.borderWidth = 2;
    _picture = [UIImageView new];
    _picture.contentMode = UIViewContentModeScaleAspectFit;
    _name = [UILabel new];
    _name.text = TGDesignName(design);
    _name.textAlignment = NSTextAlignmentCenter;
    _name.adjustsFontSizeToFitWidth = YES;
    _name.minimumScaleFactor = 0.7;
    [self addSubview:_picture];
    [self addSubview:_name];
    self.isAccessibilityElement = YES;
    self.accessibilityLabel = _name.text;
    return self;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat w = self.bounds.size.width, h = self.bounds.size.height;
    _picture.frame = CGRectMake(0, 10, w, h - 38);
    _name.frame = CGRectMake(3, h - 25, w - 6, 18);
}

- (void)showSelected:(BOOL)selected color:(NSString *)color {
    self.selected = selected;
    _picture.image = TGPendantImage(_design, color, selected);
    _name.font = [UIFont systemFontOfSize:12 weight:selected ? UIFontWeightSemibold : UIFontWeightRegular];
    _name.textColor = selected ? TGAccent() : UIColor.secondaryLabelColor;
    self.backgroundColor = selected ? [TGAccent() colorWithAlphaComponent:0.12] : UIColor.tertiarySystemFillColor;
    self.layer.borderColor = (selected ? TGAccent() : UIColor.clearColor).CGColor;
    self.accessibilityTraits = UIAccessibilityTraitButton | (selected ? UIAccessibilityTraitSelected : 0);
}

@end

// Lets a swipe start on a lamp. Normally a control keeps the touch to itself.
@interface TGSwipeView : UIScrollView
@end

@implementation TGSwipeView
- (BOOL)touchesShouldCancelInContentView:(UIView *)view { return YES; }
@end

static const CGFloat kTileWidth = 92, kTileGap = 8, kGroupGap = 22, kInset = 14;

@interface TGDesignCell () <UIScrollViewDelegate>
@end

@implementation TGDesignCell {
    UISegmentedControl *_groups;
    TGSwipeView *_swipe;
    NSArray<TGDesignTile *> *_tiles;
    NSMutableArray<NSNumber *> *_starts; // where each group begins
    NSString *_shown; // the design that was last scrolled to
}

- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)identifier specifier:(PSSpecifier *)specifier {
    if (!(self = [super initWithStyle:style reuseIdentifier:identifier specifier:specifier])) return nil;
    self.selectionStyle = UITableViewCellSelectionStyleNone;
    _groups = [[UISegmentedControl alloc] initWithItems:TGDesignGroups()];
    _groups.selectedSegmentIndex = 0;
    [_groups addTarget:self action:@selector(jump) forControlEvents:UIControlEventValueChanged];
    [self.contentView addSubview:_groups];

    _swipe = [TGSwipeView new];
    _swipe.showsHorizontalScrollIndicator = NO;
    _swipe.alwaysBounceHorizontal = YES;
    _swipe.scrollsToTop = NO;
    _swipe.decelerationRate = UIScrollViewDecelerationRateFast;
    _swipe.delegate = self;
    [self.contentView addSubview:_swipe];

    NSMutableArray *tiles = [NSMutableArray new];
    _starts = [NSMutableArray new];
    CGFloat x = kInset;
    for (NSUInteger g = 0; g < TGDesignGroups().count; g++) {
        if (g) x += kGroupGap - kTileGap;
        [_starts addObject:@(x - kInset)];
        for (NSString *design in TGDesignsInGroup(g)) {
            TGDesignTile *tile = [[TGDesignTile alloc] initWithDesign:design];
            tile.frame = CGRectMake(x, 0, kTileWidth, 140);
            [tile addTarget:self action:@selector(tapped:) forControlEvents:UIControlEventTouchUpInside];
            [_swipe addSubview:tile];
            [tiles addObject:tile];
            x += kTileWidth + kTileGap;
        }
    }
    _tiles = tiles;
    _swipe.contentSize = CGSizeMake(x - kTileGap + kInset, 140);
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(refresh) name:TGStyleChanged object:nil];
    [self refresh];
    return self;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat w = self.contentView.bounds.size.width;
    _groups.frame = CGRectMake(kInset, 14, w - 2 * kInset, 32);
    _swipe.frame = CGRectMake(0, 60, w, 140);
    [self scrollToChosen:NO];
}

- (void)tapped:(TGDesignTile *)tile { TGChoose(@"design", tile.design); }

- (void)refresh {
    NSString *design = TGStoredString(@"design", @"bulb"), *color = TGStoredString(@"color", @"brass");
    for (TGDesignTile *tile in _tiles) [tile showSelected:[tile.design isEqual:design] color:color];
    [self scrollToChosen:YES];
}

// Brings the lamp in use into view, but only when it is a different one than before.
- (void)scrollToChosen:(BOOL)animated {
    NSString *design = TGStoredString(@"design", @"bulb");
    if (_swipe.bounds.size.width <= 0 || [design isEqual:_shown]) return;
    _shown = design;
    for (TGDesignTile *tile in _tiles) {
        if (![tile.design isEqual:design]) continue;
        [self scrollTo:CGRectGetMidX(tile.frame) - _swipe.bounds.size.width / 2 animated:animated];
        for (NSUInteger g = 0; g < _starts.count; g++) if ([TGDesignsInGroup(g) containsObject:design]) _groups.selectedSegmentIndex = g;
    }
}

- (void)scrollTo:(CGFloat)x animated:(BOOL)animated {
    CGFloat end = MAX(_swipe.contentSize.width - _swipe.bounds.size.width, 0);
    [_swipe setContentOffset:CGPointMake(MIN(MAX(x, 0), end), 0) animated:animated];
}

- (void)jump {
    [self scrollTo:_starts[_groups.selectedSegmentIndex].doubleValue animated:YES];
}

// Highlights the group in the middle while a finger is swiping.
- (void)scrollViewDidScroll:(UIScrollView *)view {
    if (!view.dragging && !view.decelerating) return;
    [self showGroup];
}

- (void)showGroup {
    CGFloat middle = CGRectGetMidX(_swipe.bounds);
    NSInteger group = 0;
    for (NSUInteger g = 1; g < _starts.count; g++) if (middle >= _starts[g].doubleValue) group = g;
    if (_groups.selectedSegmentIndex != group) _groups.selectedSegmentIndex = group;
}

@end

#pragma mark - Cords

@interface TGCordTile : UIControl
@property (nonatomic, copy) NSString *style;
@end

@implementation TGCordTile {
    TGCordLayer *_cord;
    UILabel *_name;
}

- (instancetype)initWithCord:(NSString *)style {
    if (!(self = [super initWithFrame:CGRectZero])) return nil;
    _style = style;
    self.clipsToBounds = YES;
    self.layer.cornerRadius = 14;
    self.layer.cornerCurve = kCACornerCurveContinuous;
    self.layer.borderWidth = 2;
    _cord = [TGCordLayer layer];
    [self.layer addSublayer:_cord];
    _name = [UILabel new];
    _name.text = TGCordName(style);
    _name.textAlignment = NSTextAlignmentCenter;
    _name.adjustsFontSizeToFitWidth = YES;
    _name.minimumScaleFactor = 0.7;
    [self addSubview:_name];
    self.isAccessibilityElement = YES;
    self.accessibilityLabel = _name.text;
    return self;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat w = self.bounds.size.width, h = self.bounds.size.height;
    _name.frame = CGRectMake(3, h - 25, w - 6, 18);
    TGSpot bend[8];
    for (int i = 0; i < 8; i++) bend[i] = (TGSpot){w / 2 + 5 * sin(i * 0.9), -6 + i * (h - 28) / 7};
    [_cord drawAlong:bend count:8 rest:h - 28];
}

- (void)showSelected:(BOOL)selected {
    self.selected = selected;
    [_cord useStyle:_style cordColor:TGStoredString(@"cordColor", @"auto") lampColor:TGStoredString(@"color", @"brass")];
    [_cord setLit:YES];
    [self setNeedsLayout];
    _name.font = [UIFont systemFontOfSize:12 weight:selected ? UIFontWeightSemibold : UIFontWeightRegular];
    _name.textColor = selected ? TGAccent() : UIColor.secondaryLabelColor;
    self.backgroundColor = selected ? [TGAccent() colorWithAlphaComponent:0.12] : UIColor.tertiarySystemFillColor;
    self.layer.borderColor = (selected ? TGAccent() : UIColor.clearColor).CGColor;
    self.accessibilityTraits = UIAccessibilityTraitButton | (selected ? UIAccessibilityTraitSelected : 0);
}

@end

@implementation TGCordStyleCell {
    TGSwipeView *_swipe;
    NSArray<TGCordTile *> *_tiles;
    NSString *_shown; // the style that was last scrolled to
}

- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)identifier specifier:(PSSpecifier *)specifier {
    if (!(self = [super initWithStyle:style reuseIdentifier:identifier specifier:specifier])) return nil;
    self.selectionStyle = UITableViewCellSelectionStyleNone;
    _swipe = [TGSwipeView new];
    _swipe.showsHorizontalScrollIndicator = NO;
    _swipe.alwaysBounceHorizontal = YES;
    _swipe.scrollsToTop = NO;
    [self.contentView addSubview:_swipe];
    NSMutableArray *tiles = [NSMutableArray new];
    CGFloat x = kInset;
    for (NSString *cord in TGCords()) {
        TGCordTile *tile = [[TGCordTile alloc] initWithCord:cord];
        tile.frame = CGRectMake(x, 0, 80, 104);
        [tile addTarget:self action:@selector(tapped:) forControlEvents:UIControlEventTouchUpInside];
        [_swipe addSubview:tile];
        [tiles addObject:tile];
        x += 80 + kTileGap;
    }
    _tiles = tiles;
    _swipe.contentSize = CGSizeMake(x - kTileGap + kInset, 104);
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(refresh) name:TGStyleChanged object:nil];
    [self refresh];
    return self;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    _swipe.frame = CGRectMake(0, 14, self.contentView.bounds.size.width, 104);
    [self scrollToChosen:NO];
}

- (void)tapped:(TGCordTile *)tile { TGChoose(@"style", tile.style); }

- (void)refresh {
    NSString *style = TGStoredString(@"style", @"chain");
    for (TGCordTile *tile in _tiles) [tile showSelected:[tile.style isEqual:style]];
    [self scrollToChosen:YES];
}

- (void)scrollToChosen:(BOOL)animated {
    NSString *style = TGStoredString(@"style", @"chain");
    CGFloat w = _swipe.bounds.size.width;
    if (w <= 0 || [style isEqual:_shown]) return;
    _shown = style;
    for (TGCordTile *tile in _tiles) {
        if (![tile.style isEqual:style]) continue;
        CGFloat end = MAX(_swipe.contentSize.width - w, 0);
        [_swipe setContentOffset:CGPointMake(MIN(MAX(CGRectGetMidX(tile.frame) - w / 2, 0), end), 0) animated:animated];
    }
}

@end

#pragma mark - Colors

static NSString *const kAuto = @"auto", *const kAny = @"any"; // the two dots that aren't one fixed color

@interface TGColorDot : UIControl
@property (nonatomic, copy) NSString *color;
@end

@implementation TGColorDot {
    CAShapeLayer *_ring, *_dot;
    CAGradientLayer *_rainbow;
}

- (instancetype)initWithColor:(NSString *)color {
    if (!(self = [super initWithFrame:CGRectZero])) return nil;
    _color = color;
    _ring = [CAShapeLayer layer];
    _ring.fillColor = nil;
    _ring.strokeColor = TGAccent().CGColor;
    _ring.lineWidth = 2.5;
    [self.layer addSublayer:_ring];
    if ([color isEqual:kAny]) {
        _rainbow = [CAGradientLayer layer];
        _rainbow.type = kCAGradientLayerConic;
        _rainbow.startPoint = CGPointMake(0.5, 0.5);
        _rainbow.endPoint = CGPointMake(0.5, 0);
        NSMutableArray *hues = [NSMutableArray new];
        for (int i = 0; i <= 6; i++) [hues addObject:(id)[UIColor colorWithHue:i / 6.0 saturation:0.85 brightness:1 alpha:1].CGColor];
        _rainbow.colors = hues;
        _rainbow.bounds = CGRectMake(0, 0, 30, 30);
        _rainbow.cornerRadius = 15;
        [self.layer addSublayer:_rainbow];
    }
    _dot = [CAShapeLayer layer];
    _dot.strokeColor = [UIColor colorWithWhite:0.5 alpha:0.35].CGColor;
    _dot.lineWidth = 1;
    [self.layer addSublayer:_dot];
    if ([color isEqual:kAuto]) {
        UILabel *name = [[UILabel alloc] initWithFrame:self.bounds];
        name.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        name.text = @"Auto";
        name.textAlignment = NSTextAlignmentCenter;
        name.font = [UIFont systemFontOfSize:10 weight:UIFontWeightBold];
        name.textColor = UIColor.labelColor;
        [self addSubview:name];
    }
    self.isAccessibilityElement = YES;
    self.accessibilityLabel = [color isEqual:kAuto] ? @"Automatic" : [color isEqual:kAny] ? @"Pick any color" : TGColorName(color);
    return self;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGPoint c = CGPointMake(CGRectGetMidX(self.bounds), CGRectGetMidY(self.bounds));
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    _rainbow.position = c;
    _dot.path = [UIBezierPath bezierPathWithArcCenter:c radius:_rainbow ? 9 : 15 startAngle:0 endAngle:2 * M_PI clockwise:YES].CGPath;
    _ring.path = [UIBezierPath bezierPathWithArcCenter:c radius:19 startAngle:0 endAngle:2 * M_PI clockwise:YES].CGPath;
    [CATransaction commit];
}

// `chosen` is the color in use. The rainbow dot shows it in its middle when it is one of a kind.
- (void)showChosen:(NSString *)chosen {
    BOOL any = [_color isEqual:kAny], automatic = [_color isEqual:kAuto], own = TGIsColor(chosen) && ![TGColors() containsObject:chosen];
    BOOL selected = any ? own : automatic ? !TGIsColor(chosen) : [_color isEqual:chosen];
    UIColor *fill = automatic ? UIColor.tertiarySystemFillColor : any ? (own ? TGPaint(chosen) : UIColor.whiteColor) : TGPaint(_color);
    _dot.fillColor = [fill resolvedColorWithTraitCollection:self.traitCollection].CGColor;
    _ring.opacity = selected ? 1 : 0;
    self.accessibilityTraits = UIAccessibilityTraitButton | (selected ? UIAccessibilityTraitSelected : 0);
}

@end

@implementation TGColorCell {
    NSArray<TGColorDot *> *_dots;
}

- (NSString *)tg_key { return @"color"; }
- (NSString *)tg_fallback { return @"brass"; }
- (NSArray<NSString *> *)tg_choices { return [TGColors() arrayByAddingObject:kAny]; }
- (UIColor *)tg_paint { return TGPaint(TGStoredString(@"color", @"brass")); }

- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)identifier specifier:(PSSpecifier *)specifier {
    if (!(self = [super initWithStyle:style reuseIdentifier:identifier specifier:specifier])) return nil;
    self.selectionStyle = UITableViewCellSelectionStyleNone;
    NSMutableArray *dots = [NSMutableArray new];
    for (NSString *color in self.tg_choices) {
        TGColorDot *dot = [[TGColorDot alloc] initWithColor:color];
        [dot addTarget:self action:@selector(tapped:) forControlEvents:UIControlEventTouchUpInside];
        [dots addObject:dot];
    }
    _dots = dots;
    UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:dots];
    row.distribution = UIStackViewDistributionFillEqually;
    row.frame = CGRectInset(self.contentView.bounds, 6, 6);
    row.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [self.contentView addSubview:row];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(refresh) name:TGStyleChanged object:nil];
    [self refresh];
    return self;
}

- (void)refresh {
    NSString *chosen = TGStoredString(self.tg_key, self.tg_fallback);
    for (TGColorDot *dot in _dots) [dot showChosen:chosen];
}

- (void)traitCollectionDidChange:(UITraitCollection *)before {
    [super traitCollectionDidChange:before];
    [self refresh]; // light and dark
}

- (void)tapped:(TGColorDot *)dot {
    if (![dot.color isEqual:kAny]) {
        TGChoose(self.tg_key, dot.color);
        return;
    }
    UIResponder *page = self;
    while (page && ![page isKindOfClass:UIViewController.class]) page = page.nextResponder;
    UIColorPickerViewController *picker = [UIColorPickerViewController new];
    picker.title = [self.tg_key isEqual:@"color"] ? @"Lamp Color" : @"Cord Color";
    picker.supportsAlpha = NO;
    picker.selectedColor = self.tg_paint;
    picker.delegate = self;
    // An iPad shows it in a bubble that needs somewhere to point at.
    picker.modalPresentationStyle = UIModalPresentationPopover;
    picker.popoverPresentationController.sourceView = dot;
    picker.popoverPresentationController.sourceRect = dot.bounds;
    [(UIViewController *)page presentViewController:picker animated:YES completion:nil];
}

- (void)colorPickerViewController:(UIColorPickerViewController *)picker didSelectColor:(UIColor *)color continuously:(BOOL)continuously {
    if (continuously) return; // wait until the finger lets go
    NSString *hex = TGHexColor(color);
    if (![hex isEqual:TGStoredString(self.tg_key, self.tg_fallback)]) TGChoose(self.tg_key, hex);
}

@end

@implementation TGCordColorCell
- (NSString *)tg_key { return @"cordColor"; }
- (NSString *)tg_fallback { return kAuto; }
- (NSArray<NSString *> *)tg_choices { return [@[kAuto] arrayByAddingObjectsFromArray:super.tg_choices]; }
- (UIColor *)tg_paint {
    return TGCordPaint(TGStoredString(@"cordColor", kAuto), TGStoredString(@"color", @"brass"), TGStoredString(@"style", @"chain"));
}
@end
