#ifndef KITE_RAY3_H
#define KITE_RAY3_H
#include "render/texture.h"
/* The KITE-32 raycaster chip: a grid map drawn in first person like 90s shooters. Walls, floors
   and ceilings are 16x16 cells of the sprite sheet; doors slide sideways; sprites stand in the
   world; fog fades everything into one colour. Map units are cells; angles are radians. */
#define R3_MAX_SPRITES 256
#define R3_MAX_COLS 640

typedef struct {
    short wall, floor, ceil;  /* sprite cells, -1 = none (floor/ceiling then use the flat colours) */
    unsigned char door;       /* a door sits in the middle of the cell */
} r3_tile;

typedef struct { float x, y, scale, z; int spr, cells; } r3_sprite; /* cells: 1 = 16x16, 2 = 32x32... */

typedef struct {
    int w, h;
    unsigned char *cells;     /* one tile character per cell */
    float *open;              /* door opening 0..1 per cell */
    r3_tile tile[256];
    float x, y, ang, z, pitch;           /* camera: z = eye height (0 floor, 1 ceiling), pitch in pixels */
    int vx, vy, vw, vh;                  /* view rectangle on the screen (vw 0 = whole screen) */
    unsigned fog, sky, ground;           /* colours 0xRRGGBBAA */
    float fog_dist;                      /* cells until everything is fog (0 = no fog) */
    r3_sprite spr[R3_MAX_SPRITES];
    int nspr;
    float zbuf[R3_MAX_COLS];
} kite_r3;

void  r3_init(kite_r3 *r);
void  r3_free(kite_r3 *r);
void  r3_set_tile(kite_r3 *r, int ch, int wall, int floor, int ceil, int door);
int   r3_set_map(kite_r3 *r, int w, int h, const char *const *rows); /* rows may be shorter than w */
void  r3_set_open(kite_r3 *r, int cx, int cy, float open);
int   r3_solid(const kite_r3 *r, int cx, int cy);                    /* walls, closed doors, outside */
void  r3_add_sprite(kite_r3 *r, float x, float y, int spr, float scale, float z, int cells);
float r3_ray(const kite_r3 *r, float x, float y, float ang, float maxd);
/* Draw into the screen using sprite-sheet cells; clears the sprite list. */
void  r3_render(kite_r3 *r, bs_texture *screen, const bs_texture *sheet);
#endif
