// Follows the hanging cord, so that leaves, bulbs and twists can be placed along it.
// Plain C with no iOS dependencies, so it can be tested on any computer.
#ifndef TG_CURVE_H
#define TG_CURVE_H

#ifdef __cplusplus
extern "C" {
#endif

#define TG_CURVE_MAX 128 // points in a smoothed line

typedef struct { double x, y; } TGSpot;
typedef struct { double x, y, dx, dy; } TGStep; // a place on the line and the direction there, one long

// Rounds off the corners between the nodes. Returns how many points it wrote.
int TGCurveSmooth(const TGSpot *nodes, int count, TGSpot *out, int max);
double TGCurveLength(const TGSpot *line, int count);
// Places `steps` spots evenly along the line, each in the middle of its share.
void TGCurveSpread(const TGSpot *line, int count, TGStep *out, int steps);

#ifdef __cplusplus
}
#endif
#endif
