// Cord physics. Plain C with no iOS dependencies, so it can be tested on any computer.
#ifndef TG_ROPE_H
#define TG_ROPE_H

#include <stdbool.h>

#ifdef __cplusplus
extern "C" {
#endif

#define TG_ROPE_NODES 16

// How far past its resting length the cord must be pulled, in points of finger travel.
#define TG_PULL_SHORT 36.0
#define TG_PULL_LONG 110.0
// A click only un-clicks once the finger has moved back up by this much.
#define TG_PULL_HYSTERESIS 12.0

typedef struct {
    double x, y;   // position
    double px, py; // position one step ago
} TGNode;

typedef struct {
    TGNode nodes[TG_ROPE_NODES];
    double anchorX, anchorY;
    double restLength;
    double length;    // current length, longer than restLength while stretched
    double lengthVel;
    double accumulator;
    double calmTime;
    bool dragging;
    double fingerX, fingerY;
    int stage; // 0 = not pulled, 1 = first click, 2 = second click
} TGRope;

void TGRopeInit(TGRope *r, double anchorX, double anchorY, double restLength);
void TGRopeBeginDrag(TGRope *r);
// Moves the held bead towards the finger. Returns the new stage.
int TGRopeDrag(TGRope *r, double fingerX, double fingerY);
// Lets go. Returns the stage the pull ended on.
int TGRopeEndDrag(TGRope *r);
// Hangs the cord somewhere else or changes its length. The bead swings along.
void TGRopeMove(TGRope *r, double anchorX, double restLength);
// Pushes the bead sideways (points per second).
void TGRopeNudge(TGRope *r, double velocityX);
// Advances by dt seconds. Returns false once the cord is at rest, so drawing can stop.
bool TGRopeStep(TGRope *r, double dt);

#ifdef __cplusplus
}
#endif
#endif
