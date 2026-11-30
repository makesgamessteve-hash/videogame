#ifndef BS_LOOP_H
#define BS_LOOP_H
/* Fixed-timestep accumulator: the simulation always advances in steps of `step` seconds. */
typedef struct { double step, accum; int max_steps; } bs_loop;

void bs_loop_init(bs_loop *l, int hz);
/* Feed real elapsed time; returns how many fixed steps to simulate now (clamped). */
int bs_loop_advance(bs_loop *l, double real_dt);
/* Interpolation factor 0..1 between the last two simulated states. */
double bs_loop_alpha(const bs_loop *l);
#endif
