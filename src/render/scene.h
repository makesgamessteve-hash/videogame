#ifndef BS_SCENE_H
#define BS_SCENE_H
#include "core/mathx.h"
#include "render/mesh.h"

/* Everything a frame needs to be drawn: camera, light and a list of mesh instances.
   Filled by scripts each frame; consumed (and cleared) by the renderer. Pure data, no GL. */
typedef struct {
    bs_mesh *mesh;
    bs_mat4 model;
    float color[3];
} bs_draw_item;

typedef struct {
    bs_vec3 eye, target;
    float fov_deg;
    bs_vec3 light_dir, light_color, ambient, clear;
    bs_draw_item *items;
    int count, cap;
} bs_scene;

void bs_scene_init(bs_scene *s);
void bs_scene_free(bs_scene *s);
void bs_scene_clear(bs_scene *s);
void bs_scene_add(bs_scene *s, bs_mesh *m, bs_mat4 model, float r, float g, float b);
bs_mat4 bs_scene_view(const bs_scene *s);
bs_mat4 bs_scene_proj(const bs_scene *s, float aspect);
#endif
