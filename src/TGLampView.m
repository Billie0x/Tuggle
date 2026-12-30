#import "TGLampView.h"
#import "TGCordLayer.h"

static const CGFloat kInset = 40;     // the closest the cord gets to the side of the screen
static const CGFloat kTop = -4;       // the cord starts just above the screen
static const CGFloat kMinLength = 40;
static const CGFloat kMaxHeight = 0.65; // the lamp's lowest point to hang from, as part of the screen

@implementation TGLampView {
    CADisplayLink *_link;
    TGCordLayer *_cord;
    CALayer *_pendant, *_picture, *_glow;
    TGPendantArt *_off, *_on;
    BOOL _lit;
    CGFloat _tilt; // of the lamp, in radians
    CGSize _hungIn;
}

- (instancetype)initWithFrame:(CGRect)frame {
    if (!(self = [super initWithFrame:frame])) return nil;
    self.backgroundColor = UIColor.clearColor;

    _cord = [TGCordLayer layer];
    [self.layer addSublayer:_cord];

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
    _off = TGPendantArtFor(prefs.design, prefs.color, NO);
    _on = TGPendantArtFor(prefs.design, prefs.color, YES);
    [_cord useStyle:prefs.style cordColor:prefs.cordColor lampColor:prefs.color];
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    _glow.position = CGPointMake(TGPendantSize.width / 2, _info.lightY);
    [CATransaction commit];
    [self setLit:NO];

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
    TGSpot spots[TG_ROPE_NODES];
    for (int i = 0; i < TG_ROPE_NODES; i++) spots[i] = (TGSpot){_rope.nodes[i].x, _rope.nodes[i].y};
    [_cord drawAlong:spots count:TG_ROPE_NODES rest:_rope.restLength];

    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    _pendant.position = self.tip;
    _pendant.affineTransform = CGAffineTransformMakeRotation(_tilt);
    [CATransaction commit];
}

- (void)setLit:(BOOL)lit {
    _lit = lit;
    _glow.opacity = lit ? 1 : 0;
    [_cord setLit:lit];
    [self showPicture];
}

- (void)showPicture {
    [(_lit ? _on : _off) showOn:_picture moving:!_still && self.window];
}

- (void)setStill:(BOOL)still {
    if (still == _still) return;
    _still = still;
    [self showPicture];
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
    [self showPicture];
}

@end
