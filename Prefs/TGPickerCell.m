#import "TGPickerCell.h"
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

static UIStackView *stack(NSArray<UIView *> *views, UILayoutConstraintAxis axis, CGFloat spacing) {
    UIStackView *s = [[UIStackView alloc] initWithArrangedSubviews:views];
    s.axis = axis;
    s.distribution = UIStackViewDistributionFillEqually;
    s.spacing = spacing;
    return s;
}

// Fills the cell with the views, five to a row.
static void addGrid(PSTableCell *cell, NSArray<UIView *> *views, CGFloat spacing, CGFloat inset) {
    cell.selectionStyle = UITableViewCellSelectionStyleNone;
    NSMutableArray *rows = [NSMutableArray new];
    for (NSUInteger i = 0; i < views.count; i += 5) {
        NSArray *some = [views subarrayWithRange:NSMakeRange(i, MIN(5, views.count - i))];
        [rows addObject:stack(some, UILayoutConstraintAxisHorizontal, spacing)];
    }
    UIStackView *row = stack(rows, UILayoutConstraintAxisVertical, spacing);
    row.translatesAutoresizingMaskIntoConstraints = NO;
    [cell.contentView addSubview:row];
    [NSLayoutConstraint activateConstraints:@[
        [row.leadingAnchor constraintEqualToAnchor:cell.contentView.leadingAnchor constant:inset],
        [row.trailingAnchor constraintEqualToAnchor:cell.contentView.trailingAnchor constant:-inset],
        [row.topAnchor constraintEqualToAnchor:cell.contentView.topAnchor constant:inset],
        [row.bottomAnchor constraintEqualToAnchor:cell.contentView.bottomAnchor constant:-inset],
    ]];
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

@implementation TGDesignCell {
    NSArray<TGDesignTile *> *_tiles;
}

- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)identifier specifier:(PSSpecifier *)specifier {
    if (!(self = [super initWithStyle:style reuseIdentifier:identifier specifier:specifier])) return nil;
    NSMutableArray *tiles = [NSMutableArray new];
    for (NSString *design in TGDesigns()) {
        TGDesignTile *tile = [[TGDesignTile alloc] initWithDesign:design];
        [tile addTarget:self action:@selector(tapped:) forControlEvents:UIControlEventTouchUpInside];
        [tiles addObject:tile];
    }
    _tiles = tiles;
    addGrid(self, tiles, 8, 12);
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(refresh) name:TGStyleChanged object:nil];
    [self refresh];
    return self;
}

- (void)tapped:(TGDesignTile *)tile { TGChoose(@"design", tile.design); }

- (void)refresh {
    NSString *design = TGStoredString(@"design", @"bulb"), *color = TGStoredString(@"color", @"brass");
    for (TGDesignTile *tile in _tiles) [tile showSelected:[tile.design isEqual:design] color:color];
}

@end

#pragma mark - Colors

@interface TGColorDot : UIControl
@property (nonatomic, copy) NSString *color;
@end

@implementation TGColorDot {
    CAShapeLayer *_ring, *_dot;
}

- (instancetype)initWithColor:(NSString *)color {
    if (!(self = [super initWithFrame:CGRectZero])) return nil;
    _color = color;
    _dot = [CAShapeLayer layer];
    _dot.fillColor = TGPaint(color).CGColor;
    _dot.strokeColor = [UIColor colorWithWhite:0.5 alpha:0.35].CGColor;
    _dot.lineWidth = 1;
    _ring = [CAShapeLayer layer];
    _ring.fillColor = nil;
    _ring.strokeColor = TGAccent().CGColor;
    _ring.lineWidth = 2.5;
    [self.layer addSublayer:_ring];
    [self.layer addSublayer:_dot];
    self.isAccessibilityElement = YES;
    self.accessibilityLabel = TGColorName(color);
    return self;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGPoint c = CGPointMake(CGRectGetMidX(self.bounds), CGRectGetMidY(self.bounds));
    _dot.path = [UIBezierPath bezierPathWithArcCenter:c radius:15 startAngle:0 endAngle:2 * M_PI clockwise:YES].CGPath;
    _ring.path = [UIBezierPath bezierPathWithArcCenter:c radius:20 startAngle:0 endAngle:2 * M_PI clockwise:YES].CGPath;
}

- (void)showSelected:(BOOL)selected {
    _ring.opacity = selected ? 1 : 0;
    self.accessibilityTraits = UIAccessibilityTraitButton | (selected ? UIAccessibilityTraitSelected : 0);
}

@end

@implementation TGColorCell {
    NSArray<TGColorDot *> *_dots;
}

- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)identifier specifier:(PSSpecifier *)specifier {
    if (!(self = [super initWithStyle:style reuseIdentifier:identifier specifier:specifier])) return nil;
    NSMutableArray *dots = [NSMutableArray new];
    for (NSString *color in TGColors()) {
        TGColorDot *dot = [[TGColorDot alloc] initWithColor:color];
        [dot addTarget:self action:@selector(tapped:) forControlEvents:UIControlEventTouchUpInside];
        [dots addObject:dot];
    }
    _dots = dots;
    addGrid(self, dots, 0, 6);
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(refresh) name:TGStyleChanged object:nil];
    [self refresh];
    return self;
}

- (void)tapped:(TGColorDot *)dot { TGChoose(@"color", dot.color); }

- (void)refresh {
    NSString *color = TGStoredString(@"color", @"brass");
    for (TGColorDot *dot in _dots) [dot showSelected:[dot.color isEqual:color]];
}

@end
