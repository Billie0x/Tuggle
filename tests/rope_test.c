// Checks the cord physics on a normal computer. Run through build.sh.
#include "../src/TGRope.h"
#include <math.h>
#include <stdio.h>

static int failures = 0;
#define CHECK(cond, ...) do { \
    bool passed_ = (cond); \
    printf("%s  ", passed_ ? "ok  " : "FAIL"); printf(__VA_ARGS__); printf("\n"); \
    if (!passed_) failures++; } while (0)

static TGNode tip(TGRope *r) { return r->nodes[TG_ROPE_NODES - 1]; }

static bool sane(TGRope *r) {
    for (int i = 0; i < TG_ROPE_NODES; i++) {
        if (!isfinite(r->nodes[i].x) || !isfinite(r->nodes[i].y)) return false;
        if (fabs(r->nodes[i].x - r->anchorX) > 1000 || fabs(r->nodes[i].y) > 1500) return false;
    }
    return true;
}

// Seconds until the cord rests, or -1 if it never does.
static double settle(TGRope *r, double fps) {
    for (int i = 0; i < 60 * fps; i++) if (!TGRopeStep(r, 1 / fps)) return i / fps;
    return -1;
}

int main(void) {
    double lengths[] = {80, 150, 320}, rates[] = {60, 120};
    for (int l = 0; l < 3; l++) for (int f = 0; f < 2; f++) {
        double len = lengths[l], fps = rates[f];
        TGRope r;
        TGRopeInit(&r, 300, -4, len);
        double t = settle(&r, fps);
        CHECK(t >= 0 && t < 2, "len %.0f at %.0f fps: hangs still from the start (%.2fs)", len, fps, t);
        CHECK(fabs(tip(&r).y - (len - 4)) < 4, "  bead hangs at the set length (%.1f)", tip(&r).y);

        TGRopeBeginDrag(&r);
        bool ok = true;
        double lowest = 0;
        for (int i = 0; i <= 60; i++) {
            TGRopeDrag(&r, 300 - i, -4 + len + i * 2.5);
            TGRopeStep(&r, 1 / fps);
            ok = ok && sane(&r);
        }
        CHECK(r.stage == 2, "  full pull reaches the second click");
        CHECK(TGRopeEndDrag(&r) == 2, "  release reports a long pull");
        double highest = 1e9;
        for (int i = 0; i < fps; i++) {
            TGRopeStep(&r, 1 / fps);
            ok = ok && sane(&r);
            highest = fmin(highest, tip(&r).y);
            lowest = fmax(lowest, tip(&r).y);
        }
        CHECK(highest < len - 9 && highest > len - 80, "  bounces up a little, not off the screen (%.1f)", highest - (len - 4));
        t = settle(&r, fps);
        CHECK(t >= 0 && t < 4, "  comes to rest again (%.2fs)", t + 1);
        CHECK(ok, "  never blows up");
        CHECK(fabs(tip(&r).x - 300) < 2, "  ends up straight below the anchor (%.2f)", tip(&r).x);

        TGRopeNudge(&r, 90);
        double swing = 0;
        for (int i = 0; i < fps; i++) { TGRopeStep(&r, 1 / fps); swing = fmax(swing, fabs(tip(&r).x - 300)); }
        CHECK(swing > 2 && swing < 60, "  a nudge makes it sway (%.1f pt)", swing);
    }

    for (int f = 0; f < 2; f++) { // carried across the screen and back, fast, while the cord changes length
        TGRope m;
        TGRopeInit(&m, 350, -4, 120);
        bool fine = true;
        double lag = 0;
        for (int i = 0; i < 90; i++) {
            double x = 195 + 155 * cos(i * 0.14), len = 120 + 2.2 * i;
            TGRopeMove(&m, x, len);
            TGRopeStep(&m, 1 / rates[f]);
            fine = fine && sane(&m) && hypot(tip(&m).x - x, tip(&m).y + 4) < len * 1.15;
            lag = fmax(lag, fabs(tip(&m).x - x));
        }
        CHECK(fine, "moving at %.0f fps: the lamp stays on its cord", rates[f]);
        CHECK(lag > 5, "  and swings behind the finger (%.0f pt)", lag);
        double end = m.anchorX, t = settle(&m, rates[f]);
        CHECK(t >= 0 && t < 5 && fabs(tip(&m).x - end) < 2, "  then settles in the new place (%.2fs)", t);
    }

    TGRope r;
    TGRopeInit(&r, 0, 0, 150);
    TGRopeBeginDrag(&r);
    CHECK(TGRopeDrag(&r, 0, 150 + 20) == 0, "a small touch is not a pull");
    CHECK(TGRopeDrag(&r, 0, 150 + 40) == 1, "40 pt is a short pull");
    CHECK(TGRopeDrag(&r, 0, 150 + 30) == 1, "a slight wobble back keeps the click");
    CHECK(TGRopeDrag(&r, 0, 150 + 115) == 2, "115 pt is a long pull");
    CHECK(TGRopeDrag(&r, 0, 150 + 102) == 2, "a slight wobble back keeps the second click");
    CHECK(TGRopeDrag(&r, 0, 150 + 80) == 1, "moving back turns long into short");
    CHECK(TGRopeDrag(&r, 0, 150 + 5) == 0, "moving all the way back cancels");
    CHECK(TGRopeDrag(&r, 0, 150 + 5000) == 2 && r.length < 150 + 96, "stretch is limited");
    CHECK(TGRopeDrag(&r, 0, 0) == 0 && TGRopeStep(&r, 5.0) && sane(&r), "finger on the anchor after a freeze is safe");

    printf(failures ? "\n%d FAILED\n" : "\nAll passed\n", failures);
    return failures != 0;
}
