#import <Preferences/PSViewController.h>
#import "TGPickerCell.h"
#import "../src/TGLampView.h"

// Settings > Tuggle > Placement: a small live Lock Screen. Drag the lamp to where it should hang.
@interface TGPlacementController : PSViewController
@end

static UILabel *makeLabel(NSString *text, CGFloat size, UIFontWeight weight, UIColor *color) {
    UILabel *l = [UILabel new];
    l.text = text;
    l.font = [UIFont systemFontOfSize:size weight:weight];
    l.textColor = color;
    l.textAlignment = NSTextAlignmentCenter;
    return l;
}

@implementation TGPlacementController {
    UIView *_phone;  // the frame of the small phone
    UIView *_screen; // as large as the real screen, then scaled down to fit in the frame
    CAGradientLayer *_wallpaper;
    TGLampView *_lamp;
    TGPrefs *_prefs;
    UILabel *_date, *_clock, *_hint;
    UIVisualEffectView *_notification;
    NSArray<UIView *> *_corners;
    UISegmentedControl *_snap;
    UIButton *_reset;
    CGPoint _grab;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Placement";
    self.view.backgroundColor = UIColor.systemGroupedBackgroundColor;

    _phone = [UIView new];
    _phone.clipsToBounds = YES;
    _phone.layer.cornerCurve = kCACornerCurveContinuous;
    _phone.layer.borderWidth = 5;
    _phone.layer.borderColor = [UIColor colorWithWhite:0.08 alpha:1].CGColor;
    [self.view addSubview:_phone];

    _screen = [UIView new];
    [_phone addSubview:_screen];
    _wallpaper = [CAGradientLayer layer];
    _wallpaper.colors = @[(id)[UIColor colorWithRed:0.13 green:0.10 blue:0.25 alpha:1].CGColor,
                          (id)[UIColor colorWithRed:0.45 green:0.13 blue:0.24 alpha:1].CGColor,
                          (id)[UIColor colorWithRed:0.86 green:0.36 blue:0.24 alpha:1].CGColor];
    _wallpaper.endPoint = CGPointMake(0.7, 1);
    _wallpaper.startPoint = CGPointMake(0.3, 0);
    [_screen.layer addSublayer:_wallpaper];

    NSDateFormatter *format = [NSDateFormatter new];
    [format setLocalizedDateFormatFromTemplate:@"EEEEMMMMd"];
    UIColor *white = [UIColor colorWithWhite:1 alpha:0.92];
    _date = makeLabel([format stringFromDate:NSDate.date], 21, UIFontWeightSemibold, white);
    _clock = makeLabel(@"9:41", 92, UIFontWeightSemibold, white);
    [_screen addSubview:_date];
    [_screen addSubview:_clock];

    _notification = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemUltraThinMaterialDark]];
    _notification.clipsToBounds = YES;
    _notification.layer.cornerRadius = 22;
    UILabel *message = makeLabel(@"Your notifications show here", 15, UIFontWeightRegular, white);
    message.frame = _notification.contentView.bounds;
    message.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [_notification.contentView addSubview:message];
    [_screen addSubview:_notification];

    NSMutableArray *corners = [NSMutableArray new];
    for (NSString *symbol in @[@"flashlight.off.fill", @"camera.fill"]) {
        UIImageView *button = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:symbol]];
        button.contentMode = UIViewContentModeCenter;
        button.tintColor = white;
        button.backgroundColor = [UIColor colorWithWhite:0 alpha:0.35];
        button.layer.cornerRadius = 25;
        [_screen addSubview:button];
        [corners addObject:button];
    }
    _corners = corners;

    _lamp = [TGLampView new];
    _lamp.userInteractionEnabled = NO;
    [_screen addSubview:_lamp];
    // Dragging works from anywhere on the small screen, so a finger needn't cover the lamp.
    [_phone addGestureRecognizer:[[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(dragged:)]];
    _phone.isAccessibilityElement = YES;
    _phone.accessibilityLabel = @"Lock Screen preview. Use the Left, Center and Right buttons to place the lamp.";

    _hint = makeLabel(@"Drag to place your lamp. It saves when you let go.", 14, UIFontWeightRegular, UIColor.secondaryLabelColor);
    _hint.numberOfLines = 2;
    [self.view addSubview:_hint];

    _snap = [[UISegmentedControl alloc] initWithItems:@[@"Left", @"Center", @"Right"]];
    [_snap addTarget:self action:@selector(snapped) forControlEvents:UIControlEventValueChanged];
    [self.view addSubview:_snap];

    _reset = [UIButton buttonWithType:UIButtonTypeSystem];
    [_reset setTitle:@"Reset Position" forState:UIControlStateNormal];
    _reset.tintColor = TGAccent();
    _reset.titleLabel.font = [UIFont systemFontOfSize:16 weight:UIFontWeightSemibold];
    [_reset addTarget:self action:@selector(resetPlacement) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:_reset];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    _prefs = [TGPrefs current]; // the lamp may have been moved on the Lock Screen
    [_lamp applyPrefs:_prefs];
    [_lamp setLit:YES];
    [self showSnap];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    CGRect area = UIEdgeInsetsInsetRect(self.view.bounds, self.view.safeAreaInsets);
    CGFloat mid = CGRectGetMidX(area), bottom = CGRectGetMaxY(area), w = MIN(area.size.width - 40, 420);
    _reset.frame = CGRectMake(mid - w / 2, bottom - 52, w, 44);
    _snap.frame = CGRectMake(mid - w / 2, bottom - 96, w, 36);
    _hint.frame = CGRectMake(mid - w / 2, bottom - 146, w, 40);

    CGSize real = UIScreen.mainScreen.bounds.size;
    CGFloat room = MAX(bottom - 156 - area.origin.y - 14, 100);
    CGFloat scale = MIN(room / real.height, w / real.width);
    _phone.bounds = CGRectMake(0, 0, real.width * scale, real.height * scale);
    _phone.center = CGPointMake(mid, area.origin.y + 14 + room / 2);
    _phone.layer.cornerRadius = 48 * scale;
    _screen.bounds = (CGRect){CGPointZero, real};
    _screen.center = CGPointMake(CGRectGetMidX(_phone.bounds), CGRectGetMidY(_phone.bounds));
    _screen.transform = CGAffineTransformMakeScale(scale, scale);

    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    _wallpaper.frame = _screen.bounds;
    [CATransaction commit];
    _date.frame = CGRectMake(0, real.height * 0.1, real.width, 28);
    _clock.frame = CGRectMake(0, CGRectGetMaxY(_date.frame), real.width, 104);
    _notification.frame = CGRectMake(12, real.height * 0.72, real.width - 24, 68);
    _corners[0].frame = CGRectMake(46, real.height - 100, 50, 50);
    _corners[1].frame = CGRectMake(real.width - 96, real.height - 100, 50, 50);
    _lamp.frame = _screen.bounds;
}

#pragma mark - Placing

- (void)dragged:(UIPanGestureRecognizer *)pan {
    CGPoint p = [pan locationInView:_screen];
    CGRect lamp = _lamp.lampFrame;
    if (pan.state == UIGestureRecognizerStateBegan) {
        _grab = CGPointMake(p.x - CGRectGetMidX(lamp), p.y - _prefs.length);
    } else if (pan.state == UIGestureRecognizerStateChanged) {
        [_lamp moveToX:p.x - _grab.x length:p.y - _grab.y];
        [self showSnap];
    } else if (pan.state == UIGestureRecognizerStateEnded || pan.state == UIGestureRecognizerStateCancelled) {
        [[[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleRigid] impactOccurred];
        [self save];
    }
}

- (void)placeAt:(CGFloat)position length:(CGFloat)length {
    _prefs.position = position;
    _prefs.length = length;
    [_lamp hang];
    [_lamp nudge:position < 0.5 ? 90 : -90];
    [self showSnap];
    [self save];
}

- (void)snapped {
    [self placeAt:_snap.selectedSegmentIndex / 2.0 length:_prefs.length];
}

- (void)resetPlacement {
    [self placeAt:TG_DEFAULT_POSITION length:TG_DEFAULT_LENGTH];
}

// Highlights Left, Center or Right only when the lamp really hangs there.
- (void)showSnap {
    NSInteger nearest = lround(_prefs.position * 2);
    BOOL exact = fabs(_prefs.position * 2 - nearest) < 0.02;
    _snap.selectedSegmentIndex = exact ? nearest : UISegmentedControlNoSegment;
}

- (void)save {
    [_prefs savePlacement];
    CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(), TG_CHANGED, NULL, NULL, YES);
}

@end
