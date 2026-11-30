#ifndef BS_RENDER_H
#define BS_RENDER_H
#include "render/scene.h"

#define BS_INTERNAL_W 480
#define BS_INTERNAL_H 270

typedef struct { unsigned fbo, color, depth; int w, h; } bs_target;

/* Uniform locations of the lit program (and its depth-only variants). */
typedef struct {
    int mvp, model, color, uvrect, rough, metal, emissive, flags, tex;
    int light_dir, light_color, ambient, eye, nlights, lpos, lcolor, lrange;
    int sun_vp, sun_shadow, cube_shadow, cube_light, cube_far, has_cube, ao, has_ao, screen;
    int fog_color, fog_density, fog_height;
} bs_lit_uniforms;

typedef struct bs_renderer {
    int w, h, is_es, ready;
    unsigned fbo, color_tex, depth_rb;          /* final low-res target (composite + 2D) */
    bs_target scene, copy, ssao, bloom_a, bloom_b, sun;
    unsigned cube_tex, cube_fbo;
    int sun_size, cube_size;
    unsigned prog_lit, prog_depth, prog_cube, prog_ui, prog_sky, prog_ssao, prog_water, prog_particle, prog_post;
    bs_lit_uniforms lu, du, cu;
    int u_screen, u_tex;
    unsigned ui_vao, ui_vbo, white_tex, quad_vao, quad_vbo, part_vao, part_vbo;
    bs_mesh *billboard, *water_plane;
    bs_mat4 sun_vp, view, proj;
    int last_draws, last_quads, last_particles;
} bs_renderer;

/* Fit an iw x ih image into win_w x win_h keeping aspect (letterbox). out = x, y, w, h */
void bs_letterbox(int win_w, int win_h, int iw, int ih, int out[4]);
/* Prepend #version/precision, the stage define and extra defines to a combined shader source. */
char *bs_shader_compose(const char *body, int is_es, int fragment, const char *defines);
/* View-projection of the sun shadow map: an orthographic box around `center`. */
bs_mat4 bs_sun_matrix(bs_vec3 light_dir, bs_vec3 center, float radius);

int  bs_render_init(bs_renderer *r, int w, int h, int is_es); /* 0 on success; needs GL */
void bs_render_shutdown(bs_renderer *r);
unsigned bs_shader_build(const char *src, int is_es, const char *defines, char *err, int errsz);
/* Draws the scene into the low-res target and scales it into the window; clears the lists. */
void bs_render_frame(bs_renderer *r, bs_scene *s, int win_w, int win_h);
/* WebXR: one view per eye. views/projs are 16 floats each (head-relative view = inverse eye pose),
   viewports 4 ints each, all inside framebuffer `fbo`. The scene's xr_origin/xr_yaw place the player. */
typedef struct { float view[16], proj[16]; int viewport[4]; } bs_xr_view;
void bs_render_frame_xr(bs_renderer *r, bs_scene *s, unsigned fbo, const bs_xr_view *views, int n);
bs_mat4 bs_xr_player_view(const bs_scene *s, const float *eye_view);
void bs_render_read_pixel(bs_renderer *r, int x, int y, unsigned char rgba[4]);
void bs_render_release_mesh(bs_mesh *m);
void bs_render_release_texture(bs_texture *t);
/* Save the low-res target as PNG (top row first). 0 on success. */
int  bs_render_screenshot(bs_renderer *r, const char *path);
#endif
