#import "TGCordView.h"
#import "TGActions.h"
#import "TGPendant.h"
#import "TGRope.h"

static const CGFloat kTouch = 14;      // how far outside the lamp a touch still counts
static const CGFloat kInset = 40;      // distance from the side of the screen
static const NSTimeInterval kDoubleWindow = 0.4;

@interface TGCordView () <UIGestureRecognizerDelegate>
@end

@implementation TGCordView {
    TGRope _rope;
    TGPrefs *_prefs;
    CADisplayLink *_link;
    CAShapeLayer *_cordEdge, *_cord;
    CALayer *_pendant, *_picture, *_glow;
    UIImage *_off, *_on;
    TGPendantInfo _info;
    CGFloat _tilt;            // of the lamp, in radians
    UILabel *_label;
    UIVisualEffectView *_labelBox;
    UIImpactFeedbackGenerator *_haptic;
    CGPoint _grab;            // finger position relative to the end of the cord
    BOOL _secondPull;
    dispatch_block_t _pendingShort;
    NSUInteger _labelToken;
}

- (instancetype)initWithFrame:(CGRect)frame {
    if (!(self = [super initWithFrame:frame])) return nil;
    self.backgroundColor = UIColor.clearColor;
    self.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;

    _cordEdge = [CAShapeLayer layer];
    _cord = [CAShapeLayer layer];
    for (CAShapeLayer *l in @[_cordEdge, _cord]) {
        l.fillColor = nil;
        l.lineCap = kCALineCapRound;
        l.lineJoin = kCALineJoinRound;
        [self.layer addSublayer:l];
    }

    // The lamp swings around the point where it meets the cord.
    _pendant = [CALayer layer];
    _pendant.bounds = (CGRect){CGPointZero, TGPendantSize};
    _pendant.anchorPoint = CGPointMake(0.5, 0);
    _glow = TGGlowLayer(220);
    _glow.opacity = 0;
    [_pendant addSublayer:_glow];
    _picture = [CALayer layer];
    _picture.frame = _pendant.bounds;
    _picture.contentsScale = 3;
    [_pendant addSublayer:_picture];
    [self.layer addSublayer:_pendant];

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

#pragma mark - Settings

- (void)applyPrefs:(TGPrefs *)prefs {
    _prefs = prefs;
    [self cancelPendingShort];

    _info = TGPendantInfoFor(prefs.design);
    _off = TGPendantImage(prefs.design, prefs.color, NO);
    _on = TGPendantImage(prefs.design, prefs.color, YES);
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    _glow.position = CGPointMake(TGPendantSize.width / 2, _info.lightY);
    [CATransaction commit];
    [self setLit:NO];

    UIColor *paint = TGPaint(prefs.color);
    if (prefs.chain) {
        // Zero-length dashes with round ends draw as a row of little balls.
        _cordEdge.lineWidth = 1.2;
        _cordEdge.strokeColor = [paint colorWithAlphaComponent:0.6].CGColor;
        _cord.lineWidth = 4.4;
        _cord.lineDashPattern = @[@0.01, @6];
        _cord.strokeColor = paint.CGColor;
    } else {
        _cordEdge.lineWidth = 3.6;
        _cordEdge.strokeColor = [UIColor colorWithWhite:0 alpha:0.28].CGColor;
        _cord.lineWidth = 2.2;
        _cord.lineDashPattern = nil;
        _cord.strokeColor = [UIColor colorWithWhite:0.95 alpha:1].CGColor;
    }

    [self hang];
    [self refreshGlow];}

- (void)hang {
    CGFloat w = self.bounds.size.width, h = self.bounds.size.height;
    if (!_prefs || w <= 0 || h <= 0) return;
    CGFloat x = _prefs.onLeft ? kInset : w - kInset;
    CGFloat length = MIN(_prefs.length, h * 0.45); // stay reachable in landscape
    [self pause];
    TGRopeInit(&_rope, x, -4, length);
    _tilt = 0;
    [self draw];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat x = _prefs.onLeft ? kInset : self.bounds.size.width - kInset;
    if (!_rope.dragging && (_rope.restLength == 0 || fabs(_rope.anchorX - x) > 0.5)) [self hang];
}

#pragma mark - Drawing

- (CGPoint)tip {
    TGNode n = _rope.nodes[TG_ROPE_NODES - 1];
    return CGPointMake(n.x, n.y);
}

- (void)draw {
    UIBezierPath *path = [UIBezierPath bezierPath];
    TGNode *n = _rope.nodes;
    [path moveToPoint:CGPointMake(n[0].x, n[0].y)];
    for (int i = 1; i < TG_ROPE_NODES - 1; i++) {
        CGPoint mid = CGPointMake((n[i].x + n[i + 1].x) / 2, (n[i].y + n[i + 1].y) / 2);
        [path addQuadCurveToPoint:mid controlPoint:CGPointMake(n[i].x, n[i].y)];
    }
    [path addLineToPoint:self.tip];

    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    _cordEdge.path = path.CGPath;
    _cord.path = path.CGPath;
    _pendant.position = self.tip;
    _pendant.affineTransform = CGAffineTransformMakeRotation(_tilt);
    [CATransaction commit];
}

- (void)start {
    if (_link || !self.window) return;
    _link = [CADisplayLink displayLinkWithTarget:self selector:@selector(tick:)];
    _link.preferredFrameRateRange = CAFrameRateRangeMake(60, 120, 120);
    [_link addToRunLoop:NSRunLoop.mainRunLoop forMode:NSRunLoopCommonModes];
}

- (void)pause {
    [_link invalidate]; // also lets go of self
    _link = nil;
}

- (void)tick:(CADisplayLink *)link {
    CFTimeInterval dt = MIN(link.targetTimestamp - link.timestamp, 0.05);
    BOOL moving = TGRopeStep(&_rope, dt);
    // Follow the end of the cord, smoothly, and never flip over when it goes slack.
    TGNode a = _rope.nodes[TG_ROPE_NODES - 4], b = _rope.nodes[TG_ROPE_NODES - 1];
    CGFloat want = MIN(MAX(atan2(a.x - b.x, MAX(b.y - a.y, 1)), -0.9), 0.9);
    _tilt += (want - _tilt) * (1 - exp(-dt * 14));
    [self draw];
    if (!moving && fabs(_tilt - want) < 0.002) [self pause];
}

- (void)didMoveToWindow {
    [super didMoveToWindow];
    if (!self.window) [self pause];
}

- (void)sway {
    if (!_prefs.sway || _rope.dragging || UIAccessibilityIsReduceMotionEnabled()) return;
    TGRopeNudge(&_rope, _prefs.onLeft ? 90 : -90);
    [self start];
}

- (void)setLit:(BOOL)lit {
    _picture.contents = (id)(lit ? _on : _off).CGImage; // fades by itself
    _glow.opacity = lit ? 1 : 0;
}

- (void)refreshGlow {
    if (!_prefs.glow) {
        [self setLit:NO];
        return;
    }
    NSString *action = _prefs.shortAction;
    __weak TGCordView *weakSelf = self;
    TGQueryState(action, ^(TGState state) {
        TGCordView *me = weakSelf;
        if (me && [me->_prefs.shortAction isEqual:action]) [me setLit:me->_prefs.glow && state == TGStateOn];
    });
}

#pragma mark - Pulling

- (BOOL)pointInside:(CGPoint)p withEvent:(UIEvent *)event {
    CGPoint local = [_pendant convertPoint:p fromLayer:self.layer];
    return CGRectContainsPoint(CGRectMake(-kTouch, -kTouch, TGPendantSize.width + 2 * kTouch, _info.height + 2 * kTouch), local);
}

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)g shouldBeRequiredToFailByGestureRecognizer:(UIGestureRecognizer *)other {
    return YES;
}

- (void)pulled:(UILongPressGestureRecognizer *)g {
    CGPoint p = [g locationInView:self];
    switch (g.state) {
        case UIGestureRecognizerStateBegan: {
            _secondPull = _pendingShort != nil;
            [self cancelPendingShort];
            CGPoint b = self.tip;
            _grab = CGPointMake(p.x - b.x, p.y - b.y);
            TGRopeBeginDrag(&_rope);
            [_haptic prepare];
            [self start];
            break;
        }
        case UIGestureRecognizerStateChanged: {
            int before = _rope.stage;
            int now = TGRopeDrag(&_rope, p.x - _grab.x, p.y - _grab.y);
            if (now != before && _prefs.haptics) {
                [_haptic impactOccurredWithIntensity:now > before ? (now == 2 ? 1.0 : 0.75) : 0.4];
                [_haptic prepare];
            }
            break;
        }
        case UIGestureRecognizerStateEnded: {
            int stage = TGRopeEndDrag(&_rope);
            [self start];
            [self finishPull:stage];
            break;
        }
        default: // interrupted, for example by a call or the screen locking
            if (_rope.dragging) TGRopeEndDrag(&_rope);
            [self start];
            break;
    }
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
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(kDoubleWindow * NSEC_PER_SEC)), dispatch_get_main_queue(), _pendingShort);
    }
}

- (void)cancelPendingShort {
    if (_pendingShort) dispatch_block_cancel(_pendingShort);
    _pendingShort = nil;
}

- (void)run:(NSString *)action {
    if ([action isEqual:@"none"]) return;
    __weak TGCordView *weakSelf = self;
    TGRunAction(action, ^(NSString *label) {
        [weakSelf show:label];
        [weakSelf refreshGlow];
        // Radios take a moment to report their new state.
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC), dispatch_get_main_queue(), ^{ [weakSelf refreshGlow]; });
    });
}

- (void)show:(NSString *)text {
    if (!text) return;
    UIAccessibilityPostNotification(UIAccessibilityAnnouncementNotification, text);
    if (!_prefs.label) return;

    _label.text = text;
    [_label sizeToFit];
    CGSize s = CGSizeMake(ceil(_label.bounds.size.width) + 24, ceil(_label.bounds.size.height) + 12);
    CGFloat y = _rope.anchorY + _rope.restLength + _info.lightY - s.height / 2;
    CGFloat x = _prefs.onLeft ? _rope.anchorX + 38 : _rope.anchorX - 38 - s.width;
    _labelBox.frame = CGRectMake(x, y, s.width, s.height);
    _labelBox.layer.cornerRadius = s.height / 2;
    _label.center = CGPointMake(s.width / 2, s.height / 2);

    NSUInteger token = ++_labelToken;
    [UIView animateWithDuration:0.18 animations:^{ self->_labelBox.alpha = 1; }];
    __weak TGCordView *weakSelf = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        TGCordView *me = weakSelf;
        if (!me || me->_labelToken != token) return;
        [UIView animateWithDuration:0.3 animations:^{ me->_labelBox.alpha = 0; }];
    });
}

#pragma mark - VoiceOver

- (CGRect)accessibilityFrame {
    CGPoint t = self.tip;
    return UIAccessibilityConvertFrameToScreenCoordinates(CGRectMake(t.x - TGPendantSize.width / 2, t.y, TGPendantSize.width, _info.height), self);
}

- (BOOL)accessibilityActivate {
    [self run:_prefs.shortAction];
    return YES;
}

@end
