#ifndef BS_RENDER_H
#define BS_RENDER_H
#include "render/scene.h"

#define BS_INTERNAL_W 480
#define BS_INTERNAL_H 270

typedef struct bs_renderer {
    int w, h, is_es, ready;
    unsigned fbo, color_tex, depth_rb;
    unsigned prog_lit, prog_ui;
    int u_mvp, u_model, u_color, u_light_dir, u_light_color, u_ambient, u_eye;
    int u_nlights, u_lpos, u_lcolor, u_lrange;
    int u_screen, u_tex;
    unsigned ui_vao, ui_vbo, white_tex;
    int last_draws, last_quads;
} bs_renderer;

/* Fit an iw x ih image into win_w x win_h keeping aspect (letterbox). out = x, y, w, h */
void bs_letterbox(int win_w, int win_h, int iw, int ih, int out[4]);
/* Prepend the right #version/precision/stage defines to a combined shader source. */
char *bs_shader_compose(const char *body, int is_es, int fragment);

int  bs_render_init(bs_renderer *r, int w, int h, int is_es); /* 0 on success; needs GL */
void bs_render_shutdown(bs_renderer *r);
unsigned bs_shader_build(const char *src, int is_es, char *err, int errsz);
/* Draws the scene into the low-res target and scales it into the window; clears the list. */
void bs_render_frame(bs_renderer *r, bs_scene *s, int win_w, int win_h);
void bs_render_read_pixel(bs_renderer *r, int x, int y, unsigned char rgba[4]);
void bs_render_release_mesh(bs_mesh *m);
void bs_render_release_texture(bs_texture *t);
/* Save the low-res target as PNG (top row first). 0 on success. */
int  bs_render_screenshot(bs_renderer *r, const char *path);
#endif
