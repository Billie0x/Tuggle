// Checks the cord curve on a normal computer. Run through build.sh.
#include "../src/TGCurve.h"
#include <math.h>
#include <stdbool.h>
#include <stdio.h>

static int failures = 0;
#define CHECK(cond, ...) do { \
    bool passed_ = (cond); \
    printf("%s  ", passed_ ? "ok  " : "FAIL"); printf(__VA_ARGS__); printf("\n"); \
    if (!passed_) failures++; } while (0)

int main(void) {
    TGSpot line[TG_CURVE_MAX];
    TGStep steps[64];

    TGSpot straight[2] = {{50, 0}, {50, 120}};
    int n = TGCurveSmooth(straight, 2, line, TG_CURVE_MAX);
    CHECK(n == 2 && line[1].y == 120, "two nodes make a straight line");
    TGCurveSpread(line, n, steps, 12);
    CHECK(fabs(steps[0].y - 5) < 1e-9 && fabs(steps[11].y - 115) < 1e-9, "spots sit in the middle of their share");
    CHECK(fabs(steps[3].dx) < 1e-9 && fabs(steps[3].dy - 1) < 1e-9, "a hanging cord points down");

    TGSpot swing[16];
    for (int i = 0; i < 16; i++) swing[i] = (TGSpot){100 + 40 * sin(i * 0.2), i * 8};
    n = TGCurveSmooth(swing, 16, line, TG_CURVE_MAX);
    CHECK(n > 16 && n <= TG_CURVE_MAX, "a full cord fits (%d points)", n);
    CHECK(line[0].x == swing[0].x && line[n - 1].x == swing[15].x && line[n - 1].y == swing[15].y, "it still starts and ends where the cord does");
    TGCurveSpread(line, n, steps, 40);
    double low = 1e9, high = 0;
    bool unit = true;
    for (int i = 0; i < 40; i++) {
        unit &= fabs(hypot(steps[i].dx, steps[i].dy) - 1) < 1e-9;
        if (!i) continue;
        double gap = hypot(steps[i].x - steps[i - 1].x, steps[i].y - steps[i - 1].y);
        low = fmin(low, gap);
        high = fmax(high, gap);
    }
    CHECK(high - low < 0.1, "spots on a swinging cord are evenly spread (%.2f to %.2f)", low, high);
    CHECK(unit, "directions are one long");

    TGSpot many[200];
    for (int i = 0; i < 200; i++) many[i] = (TGSpot){i, i};
    n = TGCurveSmooth(many, 200, line, TG_CURVE_MAX);
    CHECK(n <= TG_CURVE_MAX && line[n - 1].x == 199, "too many nodes don't overflow");

    TGSpot stuck[3] = {{5, 5}, {5, 5}, {5, 5}};
    n = TGCurveSmooth(stuck, 3, line, TG_CURVE_MAX);
    TGCurveSpread(line, n, steps, 4);
    CHECK(steps[3].x == 5 && steps[3].y == 5 && steps[3].dy == 1, "a cord without length is harmless");
    return failures != 0;
}
