#import "TGLampView.h"

static const CGFloat kInset = 40;     // the closest the cord gets to the side of the screen
static const CGFloat kTop = -4;       // the cord starts just above the screen
static const CGFloat kMinLength = 40;
static const CGFloat kMaxHeight = 0.65; // the lamp's lowest point to hang from, as part of the screen

@implementation TGLampView {
    CADisplayLink *_link;
    CAShapeLayer *_cordEdge, *_cord;
    CALayer *_pendant, *_picture, *_glow;
    UIImage *_off, *_on;
    CGFloat _tilt; // of the lamp, in radians
    CGSize _hungIn;
}

- (instancetype)initWithFrame:(CGRect)frame {
    if (!(self = [super initWithFrame:frame])) return nil;
    self.backgroundColor = UIColor.clearColor;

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
    return self;
}

- (void)applyPrefs:(TGPrefs *)prefs {
    _prefs = prefs;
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
}

#pragma mark - Position

- (CGFloat)limitLength:(CGFloat)length {
    return MAX(MIN(length, self.bounds.size.height * kMaxHeight - TGPendantSize.height), kMinLength);
}

- (void)hang {
    CGSize size = self.bounds.size;
    if (!_prefs || size.width <= 0 || size.height <= 0) return;
    _hungIn = size;
    [self pause];
    TGRopeInit(&_rope, kInset + _prefs.position * (size.width - 2 * kInset), kTop, [self limitLength:_prefs.length]);
    _tilt = 0;
    [self draw];
}

- (void)moveToX:(CGFloat)x length:(CGFloat)length {
    CGFloat room = self.bounds.size.width - 2 * kInset;
    if (!_prefs || room <= 0) return;
    _prefs.position = MIN(MAX((x - kInset) / room, 0), 1);
    _prefs.length = [self limitLength:length];
    TGRopeMove(&_rope, kInset + _prefs.position * room, _prefs.length);
    [self start];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    if (!CGSizeEqualToSize(_hungIn, self.bounds.size)) [self hang];
}

- (CGPoint)tip {
    TGNode n = _rope.nodes[TG_ROPE_NODES - 1];
    return CGPointMake(n.x, n.y);
}

- (CGRect)lampFrame {
    return CGRectMake(_rope.anchorX - TGPendantSize.width / 2, _rope.anchorY + _rope.restLength, TGPendantSize.width, _info.height);
}

- (BOOL)lampContains:(CGPoint)point margin:(CGFloat)m {
    CGPoint p = [_pendant convertPoint:point fromLayer:self.layer];
    return CGRectContainsPoint(CGRectMake(-m, -m, TGPendantSize.width + 2 * m, _info.height + 2 * m), p);
}

#pragma mark - Drawing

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

- (void)setLit:(BOOL)lit {
    CGImageRef image = (lit ? _on : _off).CGImage;
    if (_picture.contents == (__bridge id)image) return;
    _picture.contents = (__bridge id)image; // fades by itself
    _glow.opacity = lit ? 1 : 0;
}

- (void)nudge:(CGFloat)velocity {
    TGRopeNudge(&_rope, velocity);
    [self start];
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

@end
