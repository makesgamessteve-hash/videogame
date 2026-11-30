#ifndef BS_VOXEL_H
#define BS_VOXEL_H
#include <stddef.h>
#include "render/mesh.h"
#include "render/texture.h"
/* Voxel models: MagicaVoxel .vox parsing (untrusted input: fully bounds-checked) and greedy
   meshing with per-vertex ambient occlusion. Colour index 0 = empty, 1..255 = palette[i-1]. */
typedef struct { int sx, sy, sz; unsigned char *v; } bs_vox_frame; /* z is up, like MagicaVoxel */

typedef struct {
    int nframes;
    bs_vox_frame *frames;
    unsigned palette[256]; /* 0xRRGGBBAA */
} bs_vox;

bs_vox *bs_vox_new(int sx, int sy, int sz, int nframes);
bs_vox *bs_vox_parse(const void *data, size_t size, char *err, int errsz);
void bs_vox_free(bs_vox *v);
int  bs_vox_get(const bs_vox_frame *f, int x, int y, int z);
void bs_vox_set(bs_vox_frame *f, int x, int y, int z, int c);
/* Mesh one frame (units: voxels, pivot at bottom centre, engine Y-up). Returns NULL if empty. */
bs_mesh *bs_vox_mesh(const bs_vox_frame *f);
/* 256x4 palette texture; row r holds the colours darkened for ambient-occlusion level r. */
bs_texture *bs_vox_palette_texture(const bs_vox *v);
#endif
