#include "TGCurve.h"
#include <math.h>

#define BENDS 6 // points per rounded corner

int TGCurveSmooth(const TGSpot *n, int count, TGSpot *out, int max) {
    int made = 0;
    if (count < 1 || max < 2) return 0;
    out[made++] = n[0];
    TGSpot from = n[0];
    for (int i = 1; i < count - 1 && made + BENDS < max; i++) {
        TGSpot to = {(n[i].x + n[i + 1].x) / 2, (n[i].y + n[i + 1].y) / 2};
        for (int b = 1; b <= BENDS; b++) {
            double t = (double)b / BENDS, u = 1 - t;
            out[made++] = (TGSpot){u * u * from.x + 2 * u * t * n[i].x + t * t * to.x,
                                   u * u * from.y + 2 * u * t * n[i].y + t * t * to.y};
        }
        from = to;
    }
    if (count > 1) out[made++] = n[count - 1];
    return made;
}

double TGCurveLength(const TGSpot *line, int count) {
    double length = 0;
    for (int i = 1; i < count; i++) length += hypot(line[i].x - line[i - 1].x, line[i].y - line[i - 1].y);
    return length;
}

void TGCurveSpread(const TGSpot *line, int count, TGStep *out, int steps) {
    double share = TGCurveLength(line, count) / (steps > 0 ? steps : 1), passed = 0;
    TGStep last = {count > 0 ? line[0].x : 0, count > 0 ? line[0].y : 0, 0, 1};
    int made = 0;
    for (int i = 1; i < count && made < steps; i++) {
        double dx = line[i].x - line[i - 1].x, dy = line[i].y - line[i - 1].y, part = hypot(dx, dy);
        if (part < 1e-6) continue; // too short to have a direction
        last.dx = dx / part;
        last.dy = dy / part;
        while (made < steps && (made + 0.5) * share <= passed + part) {
            double at = (made + 0.5) * share - passed;
            last.x = line[i - 1].x + last.dx * at;
            last.y = line[i - 1].y + last.dy * at;
            out[made++] = last;
        }
        passed += part;
    }
    while (made < steps) out[made++] = last; // a line without any length
}
