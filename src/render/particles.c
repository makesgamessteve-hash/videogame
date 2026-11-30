#include "render/particles.h"
#include <string.h>

static const char *names[BS_PK_COUNT] = {"fire", "smoke", "spark", "rain", "magic"};

float bs_rand01(unsigned *s) {
    *s = *s * 1664525u + 1013904223u;
    return (float)(*s >> 8) / 16777216.0f;
}

static float rnd(bs_particles *ps, float lo, float hi) { return lo + (hi - lo) * bs_rand01(&ps->rng); }

void bs_particles_init(bs_particles *ps, unsigned seed) {
    memset(ps, 0, sizeof *ps);
    ps->rng = seed ? seed : 1;
}

int bs_particles_kind(const char *name) {
    for (int i = 0; i < BS_PK_COUNT; i++)
        if (strcmp(names[i], name) == 0) return i;
    return -1;
}

int bs_particles_emit(bs_particles *ps, int kind, bs_vec3 pos, int n, float spread, const float *tint) {
    int made = 0;
    for (; made < n && ps->count < BS_MAX_PARTICLES; made++) {
        bs_particle *p = &ps->p[ps->count++];
        memset(p, 0, sizeof *p);
        p->kind = (unsigned char)kind;
        p->pos = bs_v3(pos.x + rnd(ps, -spread, spread), pos.y + rnd(ps, -spread, spread) * 0.3f,
                       pos.z + rnd(ps, -spread, spread));
        float c[4] = {1, 1, 1, 1};
        switch (kind) {
        case BS_PK_FIRE:
            p->vel = bs_v3(rnd(ps, -0.05f, 0.05f), rnd(ps, 0.3f, 0.6f), rnd(ps, -0.05f, 0.05f));
            p->max_life = rnd(ps, 0.4f, 0.8f); p->size = rnd(ps, 0.04f, 0.07f); p->grow = -0.05f; p->additive = 1;
            break;
        case BS_PK_SMOKE:
            p->vel = bs_v3(rnd(ps, -0.05f, 0.05f), rnd(ps, 0.15f, 0.3f), rnd(ps, -0.05f, 0.05f));
            p->max_life = rnd(ps, 1.5f, 3.0f); p->size = rnd(ps, 0.05f, 0.1f); p->grow = 0.12f;
            c[0] = c[1] = c[2] = 0.35f; c[3] = 0.35f;
            break;
        case BS_PK_SPARK:
            p->vel = bs_v3(rnd(ps, -1, 1), rnd(ps, 0.5f, 2), rnd(ps, -1, 1));
            p->max_life = rnd(ps, 0.3f, 0.7f); p->size = 0.015f; p->additive = 1;
            c[1] = 0.8f; c[2] = 0.4f;
            break;
        case BS_PK_RAIN:
            p->vel = bs_v3(0, rnd(ps, -9, -7), 0);
            p->max_life = 1.2f; p->size = 0.012f;
            c[0] = 0.7f; c[1] = 0.75f; c[2] = 0.9f; c[3] = 0.5f;
            break;
        default: /* magic */
            p->vel = bs_v3(rnd(ps, -0.3f, 0.3f), rnd(ps, 0.2f, 0.8f), rnd(ps, -0.3f, 0.3f));
            p->max_life = rnd(ps, 0.6f, 1.4f); p->size = rnd(ps, 0.02f, 0.05f); p->additive = 1;
            c[0] = rnd(ps, 0.3f, 1); c[1] = rnd(ps, 0.3f, 1); c[2] = 1;
            break;
        }
        if (tint) for (int i = 0; i < 4; i++) c[i] *= tint[i];
        memcpy(p->color, c, sizeof c);
        p->life = p->max_life;
    }
    return made;
}

void bs_particles_update(bs_particles *ps, float dt) {
    for (int i = 0; i < ps->count;) {
        bs_particle *p = &ps->p[i];
        p->life -= dt;
        if (p->life <= 0) {
            *p = ps->p[--ps->count]; /* swap-remove */
            continue;
        }
        if (p->kind == BS_PK_SPARK) p->vel.y -= 9.8f * dt;
        if (p->kind == BS_PK_SMOKE || p->kind == BS_PK_RAIN) p->vel = bs_v3_add(p->vel, bs_v3_scale(ps->wind, dt));
        p->pos = bs_v3_add(p->pos, bs_v3_scale(p->vel, dt));
        p->size += p->grow * dt;
        if (p->size < 0.002f) p->size = 0.002f;
        i++;
    }
}

void bs_particle_look(const bs_particle *p, float rgba[4], float *size) {
    float t = 1.0f - p->life / p->max_life; /* 0 at birth .. 1 at death */
    memcpy(rgba, p->color, sizeof p->color);
    if (p->kind == BS_PK_FIRE) { /* yellow -> orange -> red */
        rgba[0] = 1.0f;
        rgba[1] = 0.85f * (1 - t) + 0.15f;
        rgba[2] = 0.35f * (1 - t * 2 > 0 ? 1 - t * 2 : 0);
    }
    rgba[3] *= (1 - t) * (t < 0.1f ? t * 10 : 1);
    *size = p->size;
}
