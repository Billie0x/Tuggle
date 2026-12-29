#include "TGRope.h"
#include <math.h>

#define STEP (1.0 / 240.0)
#define ITERATIONS 24
#define GRAVITY 2600.0
#define DRAG 2.4           // air resistance, higher settles sooner
#define SPRING_K 900.0     // how hard a stretched cord snaps back
#define SPRING_C 15.0      // how quickly that bounce dies out
#define MAX_STRETCH 95.0   // the cord never looks longer than this past its rest length
#define MAX_SPEED 480.0    // caps the snap-back, or a long pull would fling the bead off screen
#define TIP_INV_MASS 0.3   // the bead is heavier than the cord
#define LAST (TG_ROPE_NODES - 1)

void TGRopeInit(TGRope *r, double ax, double ay, double rest) {
    *r = (TGRope){0};
    r->anchorX = ax;
    r->anchorY = ay;
    r->restLength = rest;
    r->length = rest;
    for (int i = 0; i < TG_ROPE_NODES; i++) {
        TGNode *n = &r->nodes[i];
        n->x = n->px = ax;
        n->y = n->py = ay + rest * i / LAST;
    }
}

static double rubber(double pull) {
    return MAX_STRETCH * (1.0 - 1.0 / (pull * 0.8 / MAX_STRETCH + 1.0));
}

void TGRopeBeginDrag(TGRope *r) {
    r->dragging = true;
    r->stage = 0;
    r->calmTime = 0;
    r->lengthVel = 0;
    r->fingerX = r->nodes[LAST].x;
    r->fingerY = r->nodes[LAST].y;
}

int TGRopeDrag(TGRope *r, double fx, double fy) {
    double dx = fx - r->anchorX, dy = fy - r->anchorY;
    double dist = hypot(dx, dy);
    double pull = dist - r->restLength;

    if (pull > 0) {
        r->length = r->restLength + rubber(pull);
        r->fingerX = r->anchorX + dx / dist * r->length;
        r->fingerY = r->anchorY + dy / dist * r->length;
    } else {
        r->length = r->restLength;
        r->fingerX = fx;
        r->fingerY = fy;
    }

    if (pull >= TG_PULL_LONG) {
        r->stage = 2;
    } else if (pull >= TG_PULL_SHORT) {
        if (r->stage < 1 || pull < TG_PULL_LONG - TG_PULL_HYSTERESIS) r->stage = 1;
    } else if (pull < TG_PULL_SHORT - TG_PULL_HYSTERESIS) {
        r->stage = 0;
    } else if (r->stage == 2) {
        r->stage = 1;
    }
    return r->stage;
}

int TGRopeEndDrag(TGRope *r) {
    int stage = r->stage;
    r->dragging = false;
    r->stage = 0;
    r->calmTime = 0;
    return stage;
}

void TGRopeMove(TGRope *r, double ax, double rest) {
    r->anchorX = ax;
    r->restLength = r->length = rest;
    r->lengthVel = 0;
    r->calmTime = 0;
}

void TGRopeNudge(TGRope *r, double vx) {
    // Later nodes move more, as if the cord had been brushed near the bead.
    for (int i = 1; i < TG_ROPE_NODES; i++) r->nodes[i].px -= vx * STEP * i / LAST;
    r->calmTime = 0;
}

static double substep(TGRope *r) {
    if (!r->dragging) {
        double stretch = r->length - r->restLength;
        r->lengthVel += (-SPRING_K * stretch - SPRING_C * r->lengthVel) * STEP;
        r->length += r->lengthVel * STEP;
    }

    const double keep = exp(-DRAG * STEP);
    double startX[TG_ROPE_NODES], startY[TG_ROPE_NODES];
    for (int i = 1; i < TG_ROPE_NODES; i++) {
        TGNode *n = &r->nodes[i];
        startX[i] = n->x;
        startY[i] = n->y;
        double vx = (n->x - n->px) * keep, vy = (n->y - n->py) * keep;
        n->px = n->x;
        n->py = n->y;
        n->x += vx;
        n->y += vy + GRAVITY * STEP * STEP;
    }

    const double seg = r->length / LAST;
    for (int k = 0; k < ITERATIONS; k++) {
        r->nodes[0].x = r->anchorX;
        r->nodes[0].y = r->anchorY;
        if (r->dragging) {
            r->nodes[LAST].x = r->fingerX;
            r->nodes[LAST].y = r->fingerY;
        }
        for (int i = 0; i < LAST; i++) {
            TGNode *a = &r->nodes[i], *b = &r->nodes[i + 1];
            double dx = b->x - a->x, dy = b->y - a->y;
            double d = hypot(dx, dy);
            if (d <= seg) continue; // rope can go slack, it only resists being pulled
            double wa = i == 0 ? 0 : 1;
            double wb = i + 1 == LAST ? (r->dragging ? 0 : TIP_INV_MASS) : 1;
            double f = (d - seg) / d / (wa + wb);
            a->x += dx * f * wa;
            a->y += dy * f * wa;
            b->x -= dx * f * wb;
            b->y -= dy * f * wb;
        }
    }

    if (!r->dragging) {
        // When the cord is moved quickly the loop above can't keep up, so never let it get too long.
        for (int i = 1; i < TG_ROPE_NODES; i++) {
            TGNode *n = &r->nodes[i];
            double dx = n->x - r->anchorX, dy = n->y - r->anchorY;
            double d = hypot(dx, dy), most = seg * i * 1.05;
            if (d <= most) continue;
            n->x = r->anchorX + dx / d * most;
            n->y = r->anchorY + dy / d * most;
        }
        for (int i = 1; i < TG_ROPE_NODES; i++) {
            TGNode *n = &r->nodes[i];
            double vx = n->x - n->px, vy = n->y - n->py, v = hypot(vx, vy);
            if (v <= MAX_SPEED * STEP) continue;
            double f = MAX_SPEED * STEP / v;
            n->px = n->x - vx * f;
            n->py = n->y - vy * f;
        }
    }

    double moved = 0;
    for (int i = 1; i < TG_ROPE_NODES; i++) {
        moved = fmax(moved, hypot(r->nodes[i].x - startX[i], r->nodes[i].y - startY[i]));
    }
    return moved / STEP; // fastest node, points per second
}

bool TGRopeStep(TGRope *r, double dt) {
    // After a hiccup, slow down for a moment instead of jumping.
    r->accumulator += fmin(fmax(dt, 0), 0.05);
    while (r->accumulator >= STEP) {
        r->accumulator -= STEP;
        double speed = substep(r);
        r->calmTime = speed < 4 ? r->calmTime + STEP : 0;
    }
    return r->dragging || r->calmTime < 0.4;
}
