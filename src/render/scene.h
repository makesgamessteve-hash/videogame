#ifndef BS_SCENE_H
#define BS_SCENE_H
#include "core/mathx.h"
#include "render/mesh.h"
#include "render/texture.h"
#include "render/particles.h"

/* Everything a frame needs to be drawn: camera, lights, atmosphere, 3D items, water and 2D quads.
   Filled by scripts each frame; consumed (and cleared) by the renderer. Pure data, no GL. */
#define BS_MAX_POINT_LIGHTS 8
#define BS_MAX_WATER 8

enum { BS_DRAW_BILLBOARD = 1, BS_DRAW_ALPHA_TEST = 2, BS_DRAW_NO_SHADOW = 4, BS_DRAW_UNLIT = 8 };

typedef struct {
    bs_texture *tex;        /* NULL = white */
    float color[4];         /* tint */
    float uv[4];            /* u0, v0, u1, v1 sub-rectangle of the texture */
    float rough, metal, emissive;
    int flags;
} bs_material;

typedef struct {
    bs_mesh *mesh;
    bs_mat4 model;
    bs_material mat;
} bs_draw_item;

typedef struct { float x, y, u, v; unsigned char r, g, b, a; } bs_vert2d;
typedef struct { bs_texture *tex; int first, count; } bs_cmd2d; /* tex NULL = solid colour */
typedef struct { bs_vec3 pos, color; float range; } bs_point_light;
typedef struct { float x0, z0, x1, z1, y; float color[3]; } bs_water;

typedef enum { BS_TIER_HIGH, BS_TIER_MOBILE } bs_tier;

typedef struct {
    bs_vec3 eye, target;
    float fov_deg;
    bs_vec3 light_dir, light_color, ambient, clear;
    float time_of_day, storm;          /* sky: hours 0..24, storm 0..1 */
    bs_vec3 fog_color;
    float fog_density, fog_height;
    float shafts, bloom, exposure;     /* strengths */
    float comfort;                     /* VR tunnel vignette 0..1 */
    int dither, tier;
    float sun_shadow_radius;           /* half-size of the sun shadow box around the camera */
    int shadow_light;                  /* index of the point light that casts shadows, -1 none */
    float time;                        /* animation clock for water etc. */
    bs_vec3 xr_origin;                 /* WebXR: where the player's feet are, and which way they face */
    float xr_yaw;
    bs_point_light lights[BS_MAX_POINT_LIGHTS];
    int nlights;
    bs_water water[BS_MAX_WATER];
    int nwater;
    bs_particles *particles;           /* persistent, owned by the app (may be NULL) */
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
bs_material bs_material_default(void);
void bs_scene_add(bs_scene *s, bs_mesh *m, bs_mat4 model, const bs_material *mat);
int  bs_scene_light(bs_scene *s, bs_vec3 pos, bs_vec3 color, float range); /* -1 when full */
int  bs_scene_water(bs_scene *s, const bs_water *w);                       /* -1 when full */
bs_mat4 bs_scene_view(const bs_scene *s);
bs_mat4 bs_scene_proj(const bs_scene *s, float aspect);
/* Sun/moon direction, light colours, ambient and fog for a time of day (hours) and storm 0..1. */
void bs_scene_sky(bs_scene *s, float hours, float storm);
/* Model matrix for a billboard item turned toward the camera around the Y axis. */
bs_mat4 bs_billboard_model(const bs_mat4 *placed, bs_vec3 eye);

/* 2D in internal-resolution pixels, origin top-left. Colours are 0xRRGGBBAA. */
void bs_scene_quad(bs_scene *s, bs_texture *tex, float x, float y, float w, float h,
                   float u0, float v0, float u1, float v1, unsigned rgba);
/* Draw UTF-8 text with the 8x8 Latin-1 font atlas; returns the width in pixels. */
int bs_scene_text(bs_scene *s, bs_texture *font, const char *utf8, float x, float y, int scale, unsigned rgba);
int bs_text_width(const char *utf8, int scale);
#endif
