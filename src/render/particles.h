#ifndef BS_PARTICLES_H
#define BS_PARTICLES_H
#include "core/mathx.h"
/* CPU particle pool with presets (fire, smoke, spark, rain, magic). Deterministic: own RNG,
   advanced only in fixed simulation steps. */
#define BS_MAX_PARTICLES 4096

typedef enum { BS_PK_FIRE, BS_PK_SMOKE, BS_PK_SPARK, BS_PK_RAIN, BS_PK_MAGIC, BS_PK_COUNT } bs_particle_kind;

typedef struct {
    bs_vec3 pos, vel;
    float life, max_life, size, grow;
    float color[4];
    unsigned char kind, additive;
} bs_particle;

typedef struct {
    bs_particle p[BS_MAX_PARTICLES];
    int count;
    unsigned rng;
    bs_vec3 wind;
} bs_particles;

void bs_particles_init(bs_particles *ps, unsigned seed);
int  bs_particles_kind(const char *name); /* -1 if unknown */
/* Spawn n particles of a preset around pos (spread = radius). Returns how many fit. */
int  bs_particles_emit(bs_particles *ps, int kind, bs_vec3 pos, int n, float spread, const float *tint);
void bs_particles_update(bs_particles *ps, float dt);
/* Current colour/size of a particle after ageing (colour ramps, fading). */
void bs_particle_look(const bs_particle *p, float rgba[4], float *size);
float bs_rand01(unsigned *state);
#endif
