#import "TGCordView.h"
#import "TGActions.h"
#import "TGSound.h"

static const CGFloat kTouch = 14;        // how far outside the lamp a touch still counts
static const CGFloat kStill = 10;        // a hold may wobble by this much
static const NSTimeInterval kHold = 0.6; // how long until the lamp can be moved
static const NSTimeInterval kDoubleWindow = 0.4;
static const NSTimeInterval kSettle = 1.5; // how long a switch may take to report a pull

static dispatch_time_t after(NSTimeInterval seconds) {
    return dispatch_time(DISPATCH_TIME_NOW, (int64_t)(seconds * NSEC_PER_SEC));
}

@interface TGCordView () <UIGestureRecognizerDelegate>
@end

@implementation TGCordView {
    UILabel *_label;
    UIVisualEffectView *_labelBox;
    UIImpactFeedbackGenerator *_haptic;
    CGPoint _start, _finger;  // where the touch began and is now
    CGPoint _grab;            // finger position relative to what it is dragging
    BOOL _secondPull, _moving;
    dispatch_block_t _pendingShort, _pendingHold;
    NSUInteger _labelToken, _checks;
    NSTimer *_watch;
    BOOL _shining;            // whether the light is on
    NSString *_follow;        // the switch that can also change the light from elsewhere
    TGState _seen;            // how that switch was last time
    CFTimeInterval _settled;  // until then, its changes come from a pull
    BOOL _silent;             // the phone is, or may be, in Silent Mode
}

- (instancetype)initWithFrame:(CGRect)frame {
    if (!(self = [super initWithFrame:frame])) return nil;
    self.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.still = YES; // until it is awake

    _labelBox = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemThinMaterialDark]];
    _labelBox.clipsToBounds = YES;
    _labelBox.alpha = 0;
    _labelBox.userInteractionEnabled = NO;
    _label = [UILabel new];
    _label.font = [UIFont systemFontOfSize:13 weight:UIFontWeightSemibold];
    _label.textColor = UIColor.whiteColor;
    [_labelBox.contentView addSubview:_label];
    [self addSubview:_labelBox];

    _haptic = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleRigid];

    // A zero-delay press starts at once and beats the Lock Screen's own swipes and long presses.
    UILongPressGestureRecognizer *pull = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(pulled:)];
    pull.minimumPressDuration = 0;
    pull.allowableMovement = CGFLOAT_MAX;
    pull.delegate = self;
    [self addGestureRecognizer:pull];

    self.isAccessibilityElement = YES;
    self.accessibilityLabel = @"Tuggle lamp";
    self.accessibilityHint = @"Double tap for a short pull";
    self.accessibilityTraits = UIAccessibilityTraitButton;
    return self;
}

- (void)applyPrefs:(TGPrefs *)prefs {
    [self cancel:&_pendingShort];
    [self cancel:&_pendingHold];
    _moving = NO;
    [super applyPrefs:prefs]; // starts out dark
    [self chooseSwitch];
    [self showLight];
    [self refreshGlow];
}

- (void)sway {
    if (!_prefs.sway || _rope.dragging || _moving || UIAccessibilityIsReduceMotionEnabled()) return;
    [self nudge:_prefs.position < 0.5 ? 90 : -90];
}

#pragma mark - Light

- (void)showLight {
    [self setLit:_prefs.glow && _shining];
}

// Every pull flips the light, whatever the pull does and whichever lamp is hanging.
- (void)flipLight:(NSString *)action {
    _shining = !_shining;
    if (TGIsSwitch(action)) {
        _follow = action;
        _seen = TGStateUnknown;
    }
    _settled = CACurrentMediaTime() + kSettle;
    [self showLight];
}

// Until the first pull: the flashlight if any pull has it, or else the first pull that is a switch.
- (void)chooseSwitch {
    NSArray<NSString *> *pulls = @[_prefs.shortAction, _prefs.longAction, _prefs.doubleAction];
    if (_follow && [pulls containsObject:_follow]) return;
    _follow = nil;
    _seen = TGStateUnknown;
    for (NSString *action in pulls) if (!_follow && TGIsSwitch(action)) _follow = action;
    if ([pulls containsObject:@"flashlight"]) _follow = @"flashlight";
}

// Follows the switch when it is turned on or off somewhere else, such as in Control Center.
- (void)refreshGlow {
    NSString *action = _follow;
    if (!action || !_prefs.glow) return;
    __weak TGCordView *weakSelf = self;
    TGQueryState(action, ^(TGState state) {
        TGCordView *me = weakSelf;
        if (!me || ![me->_follow isEqual:action] || state == TGStateUnknown) return;
        BOOL changed = state != me->_seen;
        me->_seen = state;
        // Right after a pull, the change is the pull's own, and the light has already flipped.
        if (!changed || CACurrentMediaTime() < me->_settled) return;
        me->_shining = state == TGStateOn;
        [me showLight];
    });
}

- (void)setAwake:(BOOL)awake {
    if (awake == _awake) return;
    _awake = awake;
    self.still = !awake;
    [_watch invalidate];
    _watch = nil;
    if (!awake) return;
    __weak TGCordView *weakSelf = self;
    _watch = [NSTimer timerWithTimeInterval:0.5 repeats:YES block:^(NSTimer *timer) {
        TGCordView *me = weakSelf;
        if (!me) [timer invalidate];
        else [me checkSwitch];
    }];
    _watch.tolerance = 0.2;
    [NSRunLoop.mainRunLoop addTimer:_watch forMode:NSRunLoopCommonModes];
}

- (void)checkSwitch {
    if (self.hidden || !self.window || !_prefs.glow) return;
    // These two have to ask another process, so ask less often.
    BOOL slow = [_follow isEqual:@"dnd"] || [_follow isEqual:@"lowpower"];
    if (++_checks % (slow ? 4 : 1) == 0) [self refreshGlow];
}

#pragma mark - Touches

- (BOOL)pointInside:(CGPoint)p withEvent:(UIEvent *)event {
    return [self lampContains:p margin:kTouch];
}

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)g shouldBeRequiredToFailByGestureRecognizer:(UIGestureRecognizer *)other {
    return YES;
}

- (void)pulled:(UILongPressGestureRecognizer *)g {
    _finger = [g locationInView:self];
    switch (g.state) {
        case UIGestureRecognizerStateBegan: {
            _secondPull = _pendingShort != nil;
            [self cancel:&_pendingShort];
            _start = _finger;
            _grab = CGPointMake(_finger.x - self.tip.x, _finger.y - self.tip.y);
            TGRopeBeginDrag(&_rope);
            [_haptic prepare];
            if (_prefs.sound && _prefs.soundInSilent) {
                TGQueryState(@"silent", ^(TGState state) { self->_silent = state != TGStateOff; });
            }
            [self start];
            if (_prefs.holdToMove) [self waitForHold];
            break;
        }
        case UIGestureRecognizerStateChanged:
            if (_moving) {
                [self moveToX:_finger.x - _grab.x length:_finger.y - _grab.y];
            } else {
                if (hypot(_finger.x - _start.x, _finger.y - _start.y) > kStill) [self cancel:&_pendingHold];
                [self stretch];
            }
            break;
        case UIGestureRecognizerStateEnded:
            [self cancel:&_pendingHold];
            if (_moving) {
                [self finishMove];
            } else {
                int stage = TGRopeEndDrag(&_rope);
                [self start];
                [self finishPull:stage];
            }
            break;
        default: // interrupted, for example by a call or the screen locking
            [self cancel:&_pendingHold];
            if (_moving) {
                [self finishMove];
            } else if (_rope.dragging) {
                TGRopeEndDrag(&_rope);
                [self start];
            }
            break;
    }
}

- (void)cancel:(dispatch_block_t __strong *)block {
    if (*block) dispatch_block_cancel(*block);
    *block = nil;
}

#pragma mark - Moving

- (void)waitForHold {
    __weak TGCordView *weakSelf = self;
    [self cancel:&_pendingHold];
    _pendingHold = dispatch_block_create(0, ^{ [weakSelf beginMove]; });
    dispatch_after(after(kHold), dispatch_get_main_queue(), _pendingHold);
}

- (void)beginMove {
    _pendingHold = nil;
    _secondPull = NO;
    _moving = YES;
    TGRopeEndDrag(&_rope);
    _grab = CGPointMake(_finger.x - _rope.anchorX, _finger.y - _rope.restLength);
    if (_prefs.haptics) [_haptic impactOccurred];
    [self start];
    [self show:@"Drag to move"];
}

- (void)finishMove {
    _moving = NO;
    [_prefs savePlacement];
    if (_prefs.haptics) [_haptic impactOccurredWithIntensity:0.6];
}

#pragma mark - Pulling

- (void)stretch {
    int before = _rope.stage;
    int now = TGRopeDrag(&_rope, _finger.x - _grab.x, _finger.y - _grab.y);
    if (now > before && _prefs.sound) TGPlayClick(now, _prefs.soundInSilent && _silent);
    if (now == before || !_prefs.haptics) return;
    [_haptic impactOccurredWithIntensity:now > before ? (now == 2 ? 1.0 : 0.75) : 0.4];
    [_haptic prepare];
}

- (void)finishPull:(int)stage {
    BOOL second = _secondPull;
    _secondPull = NO;
    if (second) {
        [self run:stage > 0 ? _prefs.doubleAction : _prefs.shortAction];
    } else if (stage == 2) {
        [self run:_prefs.longAction];
    } else if (stage == 1) {
        if ([_prefs.doubleAction isEqual:@"none"]) {
            [self run:_prefs.shortAction];
            return;
        }
        // A second pull may be coming, so hold on for a moment.
        __weak TGCordView *weakSelf = self;
        _pendingShort = dispatch_block_create(0, ^{
            TGCordView *me = weakSelf;
            if (!me) return;
            me->_pendingShort = nil;
            [me run:me->_prefs.shortAction];
        });
        dispatch_after(after(kDoubleWindow), dispatch_get_main_queue(), _pendingShort);
    }
}

- (void)run:(NSString *)action {
    [self flipLight:action];
    if ([action isEqual:@"none"]) return;
    __weak TGCordView *weakSelf = self;
    TGRunAction(action, ^(NSString *label) {
        [weakSelf show:label];
        // Notes the new state while it still counts as the pull's own. Radios need a moment to report it.
        [weakSelf refreshGlow];
        dispatch_after(after(kSettle * 0.8), dispatch_get_main_queue(), ^{ [weakSelf refreshGlow]; });
    });
}

- (void)show:(NSString *)text {
    if (!text) return;
    UIAccessibilityPostNotification(UIAccessibilityAnnouncementNotification, text);
    if (!_prefs.label) return;

    _label.text = text;
    [_label sizeToFit];
    CGSize s = CGSizeMake(ceil(_label.bounds.size.width) + 24, ceil(_label.bounds.size.height) + 12);
    CGRect lamp = self.lampFrame;
    // On whichever side has more room.
    CGFloat x = CGRectGetMidX(lamp) < self.bounds.size.width / 2 ? CGRectGetMaxX(lamp) + 8 : CGRectGetMinX(lamp) - 8 - s.width;
    _labelBox.frame = CGRectMake(x, lamp.origin.y + _info.lightY - s.height / 2, s.width, s.height);
    _labelBox.layer.cornerRadius = s.height / 2;
    _label.center = CGPointMake(s.width / 2, s.height / 2);

    NSUInteger token = ++_labelToken;
    [UIView animateWithDuration:0.18 animations:^{ self->_labelBox.alpha = 1; }];
    __weak TGCordView *weakSelf = self;
    dispatch_after(after(1.5), dispatch_get_main_queue(), ^{
        TGCordView *me = weakSelf;
        if (!me || me->_labelToken != token) return;
        [UIView animateWithDuration:0.3 animations:^{ me->_labelBox.alpha = 0; }];
    });
}

#pragma mark - VoiceOver

- (CGRect)accessibilityFrame {
    return UIAccessibilityConvertFrameToScreenCoordinates(self.lampFrame, self);
}

- (BOOL)accessibilityActivate {
    [self run:_prefs.shortAction];
    return YES;
}

@end
