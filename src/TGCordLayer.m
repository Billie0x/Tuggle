#import "TGCordLayer.h"
#import "TGPendant.h"

enum { kMost = 200 }; // decorations on one cord

NSArray<NSString *> *TGCords(void) { return @[@"chain", @"cord", @"rope", @"lights", @"vine", @"gold"]; }

NSString *TGCordName(NSString *style) {
    return @{@"chain": @"Ball Chain", @"cord": @"Cord", @"rope": @"Rope", @"lights": @"Fairy Lights",
             @"vine": @"Vines", @"gold": @"Gold Chain"}[style];
}

// Towards white for more than 0, towards black for less.
static UIColor *shade(UIColor *color, CGFloat amount) {
    CGFloat r = 0, g = 0, b = 0, a = 1, to = amount > 0 ? 1 : 0, k = fabs(amount);
    [color getRed:&r green:&g blue:&b alpha:&a];
    return [UIColor colorWithRed:r + (to - r) * k green:g + (to - g) * k blue:b + (to - b) * k alpha:a];
}

static UIColor *hex(uint32_t c) {
    return [UIColor colorWithRed:(c >> 16 & 255) / 255.0 green:(c >> 8 & 255) / 255.0 blue:(c & 255) / 255.0 alpha:1];
}

static CGPathRef copyPath(const TGSpot *line, int count) {
    CGMutablePathRef path = CGPathCreateMutable();
    for (int i = 0; i < count; i++) {
        if (i) CGPathAddLineToPoint(path, NULL, line[i].x, line[i].y);
        else CGPathMoveToPoint(path, NULL, line[i].x, line[i].y);
    }
    return path;
}

@implementation TGCordLayer {
    NSString *_style;
    NSArray<CAShapeLayer *> *_parts; // back to front
    BOOL _lit;
}

- (CAShapeLayer *)line:(UIColor *)color width:(CGFloat)width dash:(NSArray<NSNumber *> *)dash {
    CAShapeLayer *l = [CAShapeLayer layer];
    l.fillColor = nil;
    l.strokeColor = color.CGColor;
    l.lineWidth = width;
    l.lineDashPattern = dash;
    l.lineCap = kCALineCapRound;
    l.lineJoin = kCALineJoinRound;
    return l;
}

- (CAShapeLayer *)fill:(UIColor *)color {
    CAShapeLayer *l = [CAShapeLayer layer];
    l.fillColor = color.CGColor;
    return l;
}

- (void)useStyle:(NSString *)style cordColor:(NSString *)cordColor lampColor:(NSString *)lampColor {
    for (CALayer *l in _parts) [l removeFromSuperlayer];
    _style = style && [TGCords() containsObject:style] ? style : @"chain";
    UIColor *paint = TGCordPaint(cordColor, lampColor, _style), *shadow = [UIColor colorWithWhite:0 alpha:0.28];
    if ([_style isEqual:@"cord"]) {
        _parts = @[[self line:shadow width:3.6 dash:nil], [self line:paint width:2.2 dash:nil]];
    } else if ([_style isEqual:@"rope"]) {
        // A thick cord with short slanted lines across it, which look like twisted strands.
        _parts = @[[self line:shade(paint, -0.55) width:6 dash:nil], [self line:paint width:4.8 dash:nil],
                   [self line:shade(paint, -0.4) width:1 dash:nil]];
    } else if ([_style isEqual:@"gold"]) {
        // Links seen from the front, with their holes, and between them links seen from the side.
        CAShapeLayer *link = [self line:paint width:5 dash:@[@3.5, @7.5]], *hole = [self line:shade(paint, -0.72) width:1.7 dash:@[@3.5, @7.5]];
        CAShapeLayer *side = [self line:shade(paint, 0.35) width:1.8 dash:@[@3.7, @7.3]];
        side.lineDashPhase = 5.6;
        _parts = @[link, hole, side];
    } else if ([_style isEqual:@"vine"]) {
        _parts = @[[self line:shade(paint, -0.35) width:2 dash:nil], [self fill:shade(paint, -0.12)], [self fill:shade(paint, 0.25)]];
    } else if ([_style isEqual:@"lights"]) {
        NSArray *colors = TGIsColor(cordColor) ? @[paint, paint, paint, paint] : @[hex(0xFF5A5A), hex(0xFFC94D), hex(0x59D68B), hex(0x5AA9FF)];
        NSMutableArray *parts = [NSMutableArray arrayWithObject:[self line:hex(0x5B7D68) width:1.6 dash:nil]];
        // A soft glow out of two rings, which is much cheaper to swing than a blur.
        for (UIColor *c in colors) [parts addObject:[self fill:[c colorWithAlphaComponent:0.13]]];
        for (UIColor *c in colors) [parts addObject:[self fill:[c colorWithAlphaComponent:0.26]]];
        for (UIColor *c in colors) [parts addObject:[self fill:c]];
        _parts = parts;
    } else {
        // Zero-length dashes with round ends draw as a row of little balls.
        _parts = @[[self line:[paint colorWithAlphaComponent:0.6] width:1.2 dash:nil], [self line:paint width:4.4 dash:@[@0.01, @6]]];
    }
    for (CALayer *l in _parts) [self addSublayer:l];
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    [self showLit];
    [CATransaction commit];
}

- (void)setLit:(BOOL)lit {
    _lit = lit;
    [self showLit];
}

- (void)showLit {
    if (![_style isEqual:@"lights"]) return;
    for (NSUInteger i = 1; i < _parts.count; i++) _parts[i].opacity = _lit ? 1 : i <= 8 ? 0 : 0.45;
}

- (void)drawFrom:(CGPoint)top to:(CGPoint)bottom {
    TGSpot ends[2] = {{top.x, top.y}, {bottom.x, bottom.y}};
    [self drawAlong:ends count:2 rest:hypot(bottom.x - top.x, bottom.y - top.y)];
}

- (void)drawAlong:(const TGSpot *)nodes count:(int)count rest:(CGFloat)rest {
    TGSpot line[TG_CURVE_MAX];
    int n = TGCurveSmooth(nodes, count, line, TG_CURVE_MAX);
    if (n < 2 || !_parts.count) return;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    if ([_style isEqual:@"vine"]) [self drawVine:line count:n rest:rest];
    else if ([_style isEqual:@"lights"]) [self drawLights:line count:n rest:rest];
    else {
        CGPathRef path = copyPath(line, n);
        for (CAShapeLayer *l in _parts) l.path = path;
        CGPathRelease(path);
        if ([_style isEqual:@"rope"]) [self drawTwists:line count:n rest:rest];
    }
    [CATransaction commit];
}

static int spread(const TGSpot *line, int count, CGFloat rest, CGFloat gap, TGStep *out) {
    int steps = (int)MIN(MAX(lround(rest / gap), 1), kMost);
    TGCurveSpread(line, count, out, steps);
    return steps;
}

- (void)drawTwists:(const TGSpot *)line count:(int)n rest:(CGFloat)rest {
    TGStep at[kMost];
    int steps = spread(line, n, rest, 3.6, at);
    CGMutablePathRef path = CGPathCreateMutable();
    for (int i = 0; i < steps; i++) {
        TGStep s = at[i]; // sideways is (-dy, dx)
        CGPathMoveToPoint(path, NULL, s.x + s.dy * 1.9 - s.dx * 1.5, s.y - s.dx * 1.9 - s.dy * 1.5);
        CGPathAddLineToPoint(path, NULL, s.x - s.dy * 1.9 + s.dx * 1.5, s.y + s.dx * 1.9 + s.dy * 1.5);
    }
    _parts[2].path = path;
    CGPathRelease(path);
}

// A line that winds a little from side to side.
static CGPathRef copyWinding(const TGSpot *line, int n, CGFloat rest, CGFloat width, CGFloat wave) {
    TGStep at[kMost];
    int steps = spread(line, n, rest, 3, at);
    CGMutablePathRef path = CGPathCreateMutable();
    CGPathMoveToPoint(path, NULL, line[0].x, line[0].y);
    for (int i = 0; i < steps; i++) {
        CGFloat off = width * sin((i + 0.5) * 3 * 2 * M_PI / wave);
        CGPathAddLineToPoint(path, NULL, at[i].x - at[i].dy * off, at[i].y + at[i].dx * off);
    }
    CGPathAddLineToPoint(path, NULL, line[n - 1].x, line[n - 1].y);
    return path;
}

- (void)drawVine:(const TGSpot *)line count:(int)n rest:(CGFloat)rest {
    CGPathRef stem = copyWinding(line, n, rest, 1.6, 28);
    _parts[0].path = stem;
    CGPathRelease(stem);
    TGStep at[kMost];
    int steps = spread(line, n, rest, 9, at);
    CGMutablePathRef leaves[2] = {CGPathCreateMutable(), CGPathCreateMutable()};
    for (int i = 0; i < steps; i++) {
        TGStep s = at[i];
        CGFloat side = i % 2 ? 1 : -1, size = i % 3 == 1 ? 7.5 : 10;
        // Leaves point outward and a little down.
        CGFloat x = -s.dy * side * 0.84 + s.dx * 0.54, y = s.dx * side * 0.84 + s.dy * 0.54;
        CGPoint tip = CGPointMake(s.x + x * size, s.y + y * size), mid = CGPointMake(s.x + x * size * 0.4, s.y + y * size * 0.4);
        CGFloat fat = size * 0.48;
        CGMutablePathRef leaf = leaves[i % 3 == 1];
        CGPathMoveToPoint(leaf, NULL, s.x, s.y);
        CGPathAddQuadCurveToPoint(leaf, NULL, mid.x - y * fat, mid.y + x * fat, tip.x, tip.y);
        CGPathAddQuadCurveToPoint(leaf, NULL, mid.x + y * fat, mid.y - x * fat, s.x, s.y);
        CGPathCloseSubpath(leaf);
    }
    for (int i = 0; i < 2; i++) {
        _parts[1 + i].path = leaves[i];
        CGPathRelease(leaves[i]);
    }
}

- (void)drawLights:(const TGSpot *)line count:(int)n rest:(CGFloat)rest {
    CGPathRef wire = copyWinding(line, n, rest, 1.3, 30);
    _parts[0].path = wire;
    CGPathRelease(wire);
    TGStep at[kMost];
    int steps = spread(line, n, rest, 13, at);
    CGMutablePathRef rings[3][4]; // outer glow, inner glow, bulb
    const CGFloat sizes[3] = {8, 5.2, 3.1};
    for (int r = 0; r < 3; r++) for (int c = 0; c < 4; c++) rings[r][c] = CGPathCreateMutable();
    for (int i = 0; i < steps; i++) {
        TGStep s = at[i];
        CGFloat side = i % 2 ? 1 : -1, x = s.x - s.dy * side * 3.4, y = s.y + s.dx * side * 3.4;
        for (int r = 0; r < 3; r++) CGPathAddEllipseInRect(rings[r][i % 4], NULL, CGRectMake(x - sizes[r], y - sizes[r], 2 * sizes[r], 2 * sizes[r]));
    }
    for (int r = 0; r < 3; r++) for (int c = 0; c < 4; c++) {
        _parts[1 + r * 4 + c].path = rings[r][c];
        CGPathRelease(rings[r][c]);
    }
}

@end
