#include "TGCutout.h"
#include <math.h>
#include <stdlib.h>

#define CLEAR 8 // alpha below this can't be seen

static double distance(const uint8_t *a, const uint8_t *b) {
    double r = a[0] - b[0], g = a[1] - b[1], bl = a[2] - b[2];
    return sqrt(r * r + g * g + bl * bl);
}

// The i-th pixel around the edge, for i from 0 to 2 * (w + h) - 1. Corners come up twice.
static int edge(int i, int w, int h) {
    if (i < w) return i;
    i -= w;
    if (i < w) return (h - 1) * w + i;
    i -= w;
    if (i < h) return i * w;
    return (i - h) * w + w - 1;
}

void TGRemoveBackground(uint8_t *px, int w, int h, double amount) {
    if (w < 1 || h < 1 || !(amount > 0)) return;
    double limit = 220 * fmin(amount, 1);
    int around = 2 * (w + h);

    // The background is the color that most of the edge agrees on, out of a few samples.
    int clear = 0, best = -1, votes = 0;
    for (int i = 0; i < around; i++) clear += px[4 * edge(i, w, h) + 3] < CLEAR;
    if (clear * 2 > around) return; // already cut out
    for (int s = 0; s < 16; s++) {
        int at = edge((int)((long)around * s / 16), w, h), n = 0;
        if (px[4 * at + 3] < CLEAR) continue;
        for (int i = 0; i < around; i++) n += distance(px + 4 * at, px + 4 * edge(i, w, h)) < 30;
        if (n > votes) { votes = n; best = at; }
    }
    if (best < 0) return;
    uint8_t back[3] = {px[4 * best], px[4 * best + 1], px[4 * best + 2]};

    uint8_t *gone = calloc((size_t)w * h, 1);
    int *stack = malloc(sizeof(int) * (size_t)w * h);
    if (!gone || !stack) { free(gone); free(stack); return; }
    int top = 0;
#define VISIT(i) do { int i_ = (i); \
    if (!gone[i_] && (px[4 * i_ + 3] < CLEAR || distance(px + 4 * i_, back) <= limit)) { gone[i_] = 1; stack[top++] = i_; } } while (0)
    for (int i = 0; i < around; i++) VISIT(edge(i, w, h));
    while (top) {
        int i = stack[--top], x = i % w, y = i / w;
        if (x > 0) VISIT(i - 1);
        if (x < w - 1) VISIT(i + 1);
        if (y > 0) VISIT(i - w);
        if (y < h - 1) VISIT(i + w);
    }
#undef VISIT

    for (int i = 0; i < w * h; i++) {
        double keep = 1;
        int x = i % w, y = i / w;
        if (gone[i]) {
            keep = 0;
        } else if ((x > 0 && gone[i - 1]) || (x < w - 1 && gone[i + 1]) || (y > 0 && gone[i - w]) || (y < h - 1 && gone[i + w])) {
            // Softens the cut where the picture blends into the background.
            keep = fmin((distance(px + 4 * i, back) - limit) / (limit * 0.5), 1);
        }
        if (keep < 1) for (int c = 0; c < 4; c++) px[4 * i + c] = (uint8_t)lround(px[4 * i + c] * keep);
    }
    free(gone);
    free(stack);
}

bool TGVisibleBox(const uint8_t *px, int w, int h, TGBox *box) {
    int left = w, top = h, right = -1, bottom = -1;
    for (int y = 0; y < h; y++) for (int x = 0; x < w; x++) {
        if (px[4 * (y * w + x) + 3] < CLEAR) continue;
        if (x < left) left = x;
        if (x > right) right = x;
        if (y < top) top = y;
        bottom = y;
    }
    if (right < 0) return false;
    *box = (TGBox){left, top, right - left + 1, bottom - top + 1};
    return true;
}

int TGHookRow(const uint8_t *px, int w, int h) {
    for (int y = 0; y < h; y++) if (px[4 * (y * w + w / 2) + 3] >= 128) return y;
    return h / 2;
}
