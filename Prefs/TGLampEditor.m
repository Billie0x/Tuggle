#import "TGLampEditor.h"
#import "TGPickerCell.h"
#import "TGPicture.h"
#import "TGTableController.h"
#import "../src/TGCordLayer.h"
#import "../src/TGLamps.h"

static const CGFloat kZoom = 1.8; // of the preview

@interface TGLampEditor () <UITextFieldDelegate>
@end

@implementation TGLampEditor {
    NSArray<UIImage *> *_frames;
    double _seconds;
    BOOL _busy, _again; // making the lamp, and whether to do it over because something changed meanwhile
    void (^_done)(NSDictionary *);
    TGPendantArt *_on, *_off;
    NSDictionary *_lamp; // as it looks now; nil if nothing is left of the picture
    NSString *_identifier, *_color;
    BOOL _lit;

    UIControl *_stage;
    TGCordLayer *_chain;
    CALayer *_glow;
    UIView *_preview;
    UILabel *_problem;
    UITextField *_name;
    UISegmentedControl *_shape;
    UISlider *_cut, *_size;
}

- (instancetype)initWithFrames:(NSArray<UIImage *> *)frames seconds:(double)seconds done:(void (^)(NSDictionary *))done {
    if (!(self = [super initWithNibName:nil bundle:nil])) return nil;
    _frames = frames;
    _seconds = seconds;
    _done = done;
    _identifier = [@"custom-" stringByAppendingString:NSUUID.UUID.UUIDString];
    _color = TGStoredString(@"color", @"brass");
    _lit = YES;
    return self;
}

static UILabel *caption(NSString *text) {
    UILabel *l = [UILabel new];
    l.text = text;
    l.font = [UIFont preferredFontForTextStyle:UIFontTextStyleSubheadline];
    l.textColor = UIColor.secondaryLabelColor;
    l.numberOfLines = 0;
    return l;
}

- (UISlider *)sliderFrom:(float)low to:(float)high at:(float)value label:(NSString *)label {
    UISlider *s = [UISlider new];
    s.minimumValue = low;
    s.maximumValue = high;
    s.value = value;
    s.accessibilityLabel = label;
    [s addTarget:self action:@selector(update) forControlEvents:UIControlEventValueChanged];
    return s;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"New Lamp";
    self.view.tintColor = TGAccent();
    self.view.backgroundColor = UIColor.systemGroupedBackgroundColor;
    self.modalInPresentation = YES; // a swipe shouldn't throw the lamp away
    self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemCancel target:self action:@selector(cancel)];
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemSave target:self action:@selector(save)];
    self.navigationController.navigationBar.tintColor = TGAccent();

    _stage = [UIControl new];
    _stage.backgroundColor = [UIColor colorWithRed:0.13 green:0.07 blue:0.16 alpha:1];
    _stage.layer.cornerRadius = 22;
    _stage.layer.cornerCurve = kCACornerCurveContinuous;
    _stage.clipsToBounds = YES;
    _stage.isAccessibilityElement = YES;
    _stage.accessibilityLabel = @"Lamp preview";
    _stage.accessibilityHint = @"Double tap to turn it on or off";
    [_stage addTarget:self action:@selector(toggle) forControlEvents:UIControlEventTouchUpInside];
    _glow = TGGlowLayer(300);
    [_stage.layer addSublayer:_glow];
    _chain = [TGCordLayer layer];
    [_chain useStyle:TGStoredString(@"style", @"chain") cordColor:TGStoredString(@"cordColor", @"auto") lampColor:_color];
    [_stage.layer addSublayer:_chain];
    _preview = [UIView new];
    _preview.userInteractionEnabled = NO;
    [_stage addSubview:_preview];
    _problem = caption(@"Nothing is left of the picture. Move Remove Background down.");
    _problem.textColor = UIColor.whiteColor;
    _problem.textAlignment = NSTextAlignmentCenter;
    _problem.hidden = YES;
    [_stage addSubview:_problem];
    [_stage.heightAnchor constraintEqualToConstant:240].active = YES;

    _name = [UITextField new];
    _name.placeholder = @"Name";
    _name.text = @"My Lamp";
    _name.borderStyle = UITextBorderStyleRoundedRect;
    _name.clearButtonMode = UITextFieldViewModeWhileEditing;
    _name.returnKeyType = UIReturnKeyDone;
    _name.autocapitalizationType = UITextAutocapitalizationTypeWords;
    _name.delegate = self;
    _shape = [[UISegmentedControl alloc] initWithItems:@[@"Original", @"Rounded", @"Circle"]];
    _shape.selectedSegmentIndex = TGShapeOriginal;
    [_shape addTarget:self action:@selector(update) forControlEvents:UIControlEventValueChanged];
    _cut = [self sliderFrom:0 to:1 at:0 label:@"Remove Background"];
    _size = [self sliderFrom:0.5 to:1 at:1 label:@"Size"];

    UILabel *tip = caption(_frames.count > 1 ? @"Tap the lamp to see it on and off. A long GIF loops its first 3 seconds." : @"Tap the lamp to see it on and off.");
    tip.textAlignment = NSTextAlignmentCenter;
    UILabel *cutTip = caption(@"Best for drawings and logos on one plain color. Leave it at zero if the background is already clear.");
    cutTip.font = [UIFont preferredFontForTextStyle:UIFontTextStyleFootnote];
    UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:@[
        _stage, tip, caption(@"Name"), _name, caption(@"Shape"), _shape, caption(@"Remove Background"), _cut, cutTip, caption(@"Size"), _size]];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 8;
    for (UIView *last in @[tip, _name, _shape, cutTip]) [stack setCustomSpacing:18 afterView:last];
    stack.translatesAutoresizingMaskIntoConstraints = NO;

    UIScrollView *scroll = [[UIScrollView alloc] initWithFrame:self.view.bounds];
    scroll.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    scroll.keyboardDismissMode = UIScrollViewKeyboardDismissModeOnDrag;
    [self.view addSubview:scroll];
    [scroll addSubview:stack];
    [NSLayoutConstraint activateConstraints:@[
        [stack.topAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.topAnchor constant:16],
        [stack.bottomAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.bottomAnchor constant:-24],
        [stack.leadingAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.leadingAnchor constant:20],
        [stack.trailingAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.trailingAnchor constant:-20],
    ]];
    [self update];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    CGFloat mid = _stage.bounds.size.width / 2, top = 46;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    [_chain drawFrom:CGPointMake(mid, -6) to:CGPointMake(mid, top + 2)];
    _glow.position = CGPointMake(mid, top + (_lamp ? TGLampInfo(_lamp).lightY : 45) * kZoom);
    [CATransaction commit];
    _preview.frame = CGRectMake(mid - TGPendantSize.width * kZoom / 2, top, TGPendantSize.width * kZoom, TGPendantSize.height * kZoom);
    _problem.frame = CGRectInset(_stage.bounds, 24, 24);
}

// Many frames take a moment, so this works in the background and always ends with the latest choices.
- (void)update {
    self.navigationItem.rightBarButtonItem.enabled = NO;
    if (_busy) {
        _again = YES;
        return;
    }
    _busy = YES;
    NSArray *frames = _frames;
    NSString *identifier = _identifier, *color = _color;
    double seconds = _seconds, remove = _cut.value, size = _size.value;
    TGShape shape = _shape.selectedSegmentIndex;
    __weak TGLampEditor *weakSelf = self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSMutableDictionary *made = [TGMakeLampPicture(frames, seconds, remove, shape, size) mutableCopy];
        made[@"id"] = identifier;
        made[@"name"] = @"My Lamp"; // the real one is read when saving
        NSDictionary *lamp = TGCheckedLamp(made);
        TGPendantArt *on = lamp ? TGLampArt(lamp, color, YES) : nil, *off = lamp ? TGLampArt(lamp, color, NO) : nil;
        dispatch_async(dispatch_get_main_queue(), ^{ [weakSelf finish:lamp on:on off:off]; });
    });
}

- (void)finish:(NSDictionary *)lamp on:(TGPendantArt *)on off:(TGPendantArt *)off {
    _lamp = lamp;
    _on = on;
    _off = off;
    _busy = NO;
    [self show];
    [self.view setNeedsLayout];
    self.navigationItem.rightBarButtonItem.enabled = lamp && !_again;
    if (!_again) return;
    _again = NO;
    [self update];
}

- (void)show {
    TGPendantArt *art = _lit ? _on : _off;
    if (art) [art showOn:_preview.layer moving:YES];
    _preview.hidden = !art;
    _glow.opacity = _lit && _lamp ? 1 : 0;
    [_chain setLit:_lit];
    _problem.hidden = _lamp != nil;
}

- (void)toggle {
    _lit = !_lit;
    [[[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleRigid] impactOccurred];
    [self show];
}

- (BOOL)textFieldShouldReturn:(UITextField *)field {
    [field resignFirstResponder];
    return YES;
}

- (void)cancel {
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (void)save {
    if (!_lamp) return;
    NSMutableDictionary *lamp = [_lamp mutableCopy];
    lamp[@"name"] = TGShortName(_name.text) ?: @"My Lamp";
    void (^done)(NSDictionary *) = _done;
    [self dismissViewControllerAnimated:YES completion:^{ done(lamp); }];
}

@end
