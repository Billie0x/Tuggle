// Cuts a picture out of a plain background. Plain C, so tests/cutout_test.c can check it anywhere.
// Pictures are RGBA, 8 bits each, premultiplied, with no padding between rows.
#include <stdbool.h>
#include <stdint.h>

typedef struct { int x, y, w, h; } TGBox;

// Clears the background, working inward from the edges so that the same color inside the
// picture stays. `amount` runs from 0 (nothing) to 1 (anything vaguely similar).
void TGRemoveBackground(uint8_t *pixels, int w, int h, double amount);

// The smallest box around everything visible. False if nothing is.
bool TGVisibleBox(const uint8_t *pixels, int w, int h, TGBox *box);

// The first row, going down the middle, where the picture is solid. Half way down if there is none.
int TGHookRow(const uint8_t *pixels, int w, int h);
