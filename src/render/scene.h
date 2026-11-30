#ifndef BS_SCENE_H
#define BS_SCENE_H
#include "core/mathx.h"
#include "render/mesh.h"
#include "render/texture.h"

/* Everything a frame needs to be drawn: camera, lights, 3D mesh instances and 2D quads.
   Filled by scripts each frame; consumed (and cleared) by the renderer. Pure data, no GL. */
#define BS_MAX_POINT_LIGHTS 8

typedef struct {
    bs_mesh *mesh;
    bs_mat4 model;
    float color[3];
} bs_draw_item;

typedef struct { float x, y, u, v; unsigned char r, g, b, a; } bs_vert2d;
typedef struct { bs_texture *tex; int first, count; } bs_cmd2d; /* tex NULL = solid colour */
typedef struct { bs_vec3 pos, color; float range; } bs_point_light;

typedef struct {
    bs_vec3 eye, target;
    float fov_deg;
    bs_vec3 light_dir, light_color, ambient, clear;
    bs_point_light lights[BS_MAX_POINT_LIGHTS];
    int nlights;
    bs_draw_item *items;
    int count, cap;
    bs_vert2d *verts;
    int nverts, vcap;
    bs_cmd2d *cmds;
    int ncmds, ccap;
} bs_scene;

void bs_scene_init(bs_scene *s);
void bs_scene_free(bs_scene *s);
void bs_scene_clear(bs_scene *s);
void bs_scene_add(bs_scene *s, bs_mesh *m, bs_mat4 model, float r, float g, float b);
int  bs_scene_light(bs_scene *s, bs_vec3 pos, bs_vec3 color, float range); /* -1 when full */
bs_mat4 bs_scene_view(const bs_scene *s);
bs_mat4 bs_scene_proj(const bs_scene *s, float aspect);

/* 2D in internal-resolution pixels, origin top-left. Colours are 0xRRGGBBAA. */
void bs_scene_quad(bs_scene *s, bs_texture *tex, float x, float y, float w, float h,
                   float u0, float v0, float u1, float v1, unsigned rgba);
/* Draw UTF-8 text with the 8x8 Latin-1 font atlas; returns the width in pixels. */
int bs_scene_text(bs_scene *s, bs_texture *font, const char *utf8, float x, float y, int scale, unsigned rgba);
int bs_text_width(const char *utf8, int scale);
#endif
