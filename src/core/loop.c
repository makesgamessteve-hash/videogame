#include "core/loop.h"

void bs_loop_init(bs_loop *l, int hz) { l->step = 1.0 / hz; l->accum = 0; l->max_steps = 5; }

int bs_loop_advance(bs_loop *l, double real_dt) {
    if (real_dt < 0) real_dt = 0;
    l->accum += real_dt;
    int n = (int)(l->accum / l->step);
    l->accum -= n * l->step;
    if (n > l->max_steps) { n = l->max_steps; l->accum = 0; } /* spiral-of-death guard */
    return n;
}

double bs_loop_alpha(const bs_loop *l) { return l->accum / l->step; }
