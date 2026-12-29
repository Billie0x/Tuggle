// Checks the background remover on a normal computer. Run through build.sh.
#include "../Prefs/TGCutout.h"
#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static int failures = 0;
#define CHECK(cond, ...) do { \
    bool passed_ = (cond); \
    printf("%s  ", passed_ ? "ok  " : "FAIL"); printf(__VA_ARGS__); printf("\n"); \
    if (!passed_) failures++; } while (0)

enum { W = 80, H = 100 };
static uint8_t px[W * H * 4];

static void set(int x, int y, int r, int g, int b, int a) {
    uint8_t *p = px + 4 * (y * W + x);
    p[0] = r * a / 255; p[1] = g * a / 255; p[2] = b * a / 255; p[3] = a;
}
static int alpha(int x, int y) { return px[4 * (y * W + x) + 3]; }

// A red ring with a white middle on a slightly noisy white background, soft at its rim.
static void ring(void) {
    srand(1);
    for (int y = 0; y < H; y++) for (int x = 0; x < W; x++) {
        double d = hypot(x - 40, y - 50);
        double red = d < 12 ? 0 : fmax(0, fmin(1, 26 - d)); // 1 = all red
        int white = 255 - rand() % 9;
        set(x, y, (int)(white + (220 - white) * red), (int)(white * (1 - red) + 20 * red), (int)(white * (1 - red) + 20 * red), 255);
    }
}

int main(void) {
    TGBox box;

    ring();
    TGRemoveBackground(px, W, H, 0);
    CHECK(alpha(0, 0) == 255 && alpha(40, 50) == 255, "amount 0 changes nothing");

    ring();
    TGRemoveBackground(px, W, H, 0.2);
    CHECK(alpha(0, 0) == 0 && alpha(W - 1, H - 1) == 0 && alpha(40, 5) == 0, "a noisy background goes");
    CHECK(alpha(40, 50) == 255, "the same color inside the picture stays");
    CHECK(alpha(58, 50) == 255, "the picture itself stays solid");
    CHECK(TGVisibleBox(px, W, H, &box) && abs(box.x - 15) <= 1 && abs(box.y - 25) <= 1 && abs(box.w - 51) <= 2 && abs(box.h - 51) <= 2,
          "trimmed to the ring: %d,%d %dx%d", box.x, box.y, box.w, box.h);
    CHECK(abs(TGHookRow(px, W, H) - 25) <= 1, "the cord reaches the ring's top: row %d", TGHookRow(px, W, H));
    bool premultiplied = true;
    for (int i = 0; i < W * H; i++) for (int c = 0; c < 3; c++) premultiplied &= px[4 * i + c] <= px[4 * i + 3];
    CHECK(premultiplied, "colors never exceed their alpha");

    // Already has a clear background, with white parts reaching inward.
    memset(px, 0, sizeof px);
    for (int y = 20; y < 60; y++) for (int x = 20; x < 60; x++) set(x, y, 255, 255, 255, 255);
    TGRemoveBackground(px, W, H, 1);
    CHECK(alpha(40, 40) == 255 && alpha(20, 20) == 255, "a picture that is already cut out stays whole");

    // Touches one edge: the background is still the more common color.
    for (int y = 0; y < H; y++) for (int x = 0; x < W; x++) set(x, y, 30, 60, 200, 255);
    for (int y = 40; y < H; y++) for (int x = 25; x < 55; x++) set(x, y, 250, 220, 40, 255);
    TGRemoveBackground(px, W, H, 0.3);
    CHECK(alpha(5, 5) == 0 && alpha(40, 70) == 255 && alpha(40, H - 1) == 255, "a picture that touches the edge survives");

    for (int y = 0; y < H; y++) for (int x = 0; x < W; x++) set(x, y, 90, 90, 90, 255);
    TGRemoveBackground(px, W, H, 0.5);
    CHECK(!TGVisibleBox(px, W, H, &box), "a blank picture leaves nothing, and says so");
    CHECK(TGHookRow(px, W, H) == H / 2, "no solid part in the middle: half way down");

    // Odd sizes must not read outside the picture (build.sh runs this with a sanitizer if it can).
    int sizes[][2] = {{1, 1}, {1, 40}, {40, 1}, {2, 3}};
    bool fine = true;
    for (int s = 0; s < 4; s++) {
        int w = sizes[s][0], h = sizes[s][1];
        uint8_t *small = malloc(4 * w * h);
        memset(small, 255, 4 * w * h);
        TGRemoveBackground(small, w, h, 0.5);
        fine &= !TGVisibleBox(small, w, h, &box) && TGHookRow(small, w, h) == h / 2;
        free(small);
    }
    CHECK(fine, "tiny and thin pictures work");

    printf("%d failed\n", failures);
    return failures != 0;
}
