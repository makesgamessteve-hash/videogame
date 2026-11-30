#include "render/render.h"
#include "core/log.h"
#include "core/vfs.h"
#include "core/image.h"
#include "platform/gl.h"
#include <SDL3/SDL.h>
#include <stdio.h>

void bs_letterbox(int win_w, int win_h, int iw, int ih, int out[4]) {
    if ((long)win_w * ih <= (long)win_h * iw) { /* width-limited */
        out[2] = win_w;
        out[3] = (int)((long)win_w * ih / iw);
    } else {
        out[3] = win_h;
        out[2] = (int)((long)win_h * iw / ih);
    }
    out[0] = (win_w - out[2]) / 2;
    out[1] = (win_h - out[3]) / 2;
}

char *bs_shader_compose(const char *body, int is_es, int fragment) {
    const char *ver = is_es ? "#version 300 es\nprecision highp float;\nprecision highp int;\n"
                            : "#version 330 core\n";
    const char *stage = fragment ? "#define FRAGMENT 1\n" : "#define VERTEX 1\n";
    size_t n = SDL_strlen(ver) + SDL_strlen(stage) + SDL_strlen(body) + 1;
    char *s = SDL_malloc(n);
    SDL_snprintf(s, n, "%s%s%s", ver, stage, body);
    return s;
}

static unsigned compile(GLenum type, const char *src, char *err, int errsz) {
    GLuint sh = glCreateShader(type);
    glShaderSource(sh, 1, &src, NULL);
    glCompileShader(sh);
    GLint ok = 0;
    glGetShaderiv(sh, GL_COMPILE_STATUS, &ok);
    if (!ok) {
        glGetShaderInfoLog(sh, errsz, NULL, err);
        glDeleteShader(sh);
        return 0;
    }
    return sh;
}

unsigned bs_shader_build(const char *body, int is_es, char *err, int errsz) {
    char *vs_src = bs_shader_compose(body, is_es, 0), *fs_src = bs_shader_compose(body, is_es, 1);
    GLuint vs = compile(GL_VERTEX_SHADER, vs_src, err, errsz);
    GLuint fs = vs ? compile(GL_FRAGMENT_SHADER, fs_src, err, errsz) : 0;
    SDL_free(vs_src);
    SDL_free(fs_src);
    if (!fs) {
        if (vs) glDeleteShader(vs);
        return 0;
    }
    GLuint p = glCreateProgram();
    glAttachShader(p, vs);
    glAttachShader(p, fs);
    glLinkProgram(p);
    glDeleteShader(vs);
    glDeleteShader(fs);
    GLint ok = 0;
    glGetProgramiv(p, GL_LINK_STATUS, &ok);
    if (!ok) {
        glGetProgramInfoLog(p, errsz, NULL, err);
        glDeleteProgram(p);
        return 0;
    }
    return p;
}

static unsigned load_program(const char *path, int is_es) {
    char *src = bs_vfs_read(path, NULL), err[1024] = "missing file";
    unsigned p = src ? bs_shader_build(src, is_es, err, sizeof err) : 0;
    if (!p) BS_ERROR("shader %s: %s", path, err);
    SDL_free(src);
    return p;
}

int bs_render_init(bs_renderer *r, int w, int h, int is_es) {
    SDL_zerop(r);
    r->w = w; r->h = h; r->is_es = is_es;
    r->prog_lit = load_program("shaders/lit.glsl", is_es);
    r->prog_ui = r->prog_lit ? load_program("shaders/ui.glsl", is_es) : 0;
    if (!r->prog_ui) {
        bs_render_shutdown(r);
        return -1;
    }
#define U(name) r->u_##name = glGetUniformLocation(r->prog_lit, "u_" #name)
    U(mvp); U(model); U(color); U(light_dir); U(light_color); U(ambient); U(eye);
    U(nlights); U(lpos); U(lcolor); U(lrange);
#undef U
    r->u_screen = glGetUniformLocation(r->prog_ui, "u_screen");
    r->u_tex = glGetUniformLocation(r->prog_ui, "u_tex");
    glGenVertexArrays(1, &r->ui_vao);
    glBindVertexArray(r->ui_vao);
    glGenBuffers(1, &r->ui_vbo);
    glBindBuffer(GL_ARRAY_BUFFER, r->ui_vbo);
    glEnableVertexAttribArray(0);
    glVertexAttribPointer(0, 2, GL_FLOAT, GL_FALSE, sizeof(bs_vert2d), (void *)0);
    glEnableVertexAttribArray(1);
    glVertexAttribPointer(1, 2, GL_FLOAT, GL_FALSE, sizeof(bs_vert2d), (void *)(sizeof(float) * 2));
    glEnableVertexAttribArray(2);
    glVertexAttribPointer(2, 4, GL_UNSIGNED_BYTE, GL_TRUE, sizeof(bs_vert2d), (void *)(sizeof(float) * 4));
    glBindVertexArray(0);
    static const unsigned char white[4] = {255, 255, 255, 255};
    glGenTextures(1, &r->white_tex);
    glBindTexture(GL_TEXTURE_2D, r->white_tex);
    glTexImage2D(GL_TEXTURE_2D, 0, GL_RGBA8, 1, 1, 0, GL_RGBA, GL_UNSIGNED_BYTE, white);
    glGenTextures(1, &r->color_tex);
    glBindTexture(GL_TEXTURE_2D, r->color_tex);
    glTexImage2D(GL_TEXTURE_2D, 0, GL_RGBA8, w, h, 0, GL_RGBA, GL_UNSIGNED_BYTE, NULL);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_NEAREST);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_NEAREST);
    glGenRenderbuffers(1, &r->depth_rb);
    glBindRenderbuffer(GL_RENDERBUFFER, r->depth_rb);
    glRenderbufferStorage(GL_RENDERBUFFER, GL_DEPTH_COMPONENT24, w, h);
    glGenFramebuffers(1, &r->fbo);
    glBindFramebuffer(GL_FRAMEBUFFER, r->fbo);
    glFramebufferTexture2D(GL_FRAMEBUFFER, GL_COLOR_ATTACHMENT0, GL_TEXTURE_2D, r->color_tex, 0);
    glFramebufferRenderbuffer(GL_FRAMEBUFFER, GL_DEPTH_ATTACHMENT, GL_RENDERBUFFER, r->depth_rb);
    int complete = glCheckFramebufferStatus(GL_FRAMEBUFFER) == GL_FRAMEBUFFER_COMPLETE;
    glBindFramebuffer(GL_FRAMEBUFFER, 0);
    if (!complete) {
        BS_ERROR("low-res framebuffer incomplete");
        bs_render_shutdown(r);
        return -1;
    }
    r->ready = 1;
    return 0;
}

void bs_render_shutdown(bs_renderer *r) {
    if (r->fbo) glDeleteFramebuffers(1, &r->fbo);
    if (r->depth_rb) glDeleteRenderbuffers(1, &r->depth_rb);
    if (r->color_tex) glDeleteTextures(1, &r->color_tex);
    if (r->prog_lit) glDeleteProgram(r->prog_lit);
    if (r->prog_ui) glDeleteProgram(r->prog_ui);
    if (r->ui_vbo) glDeleteBuffers(1, &r->ui_vbo);
    if (r->ui_vao) glDeleteVertexArrays(1, &r->ui_vao);
    if (r->white_tex) glDeleteTextures(1, &r->white_tex);
    SDL_zerop(r);
}

static void upload(bs_mesh *m) {
    glGenVertexArrays(1, &m->vao);
    glBindVertexArray(m->vao);
    glGenBuffers(1, &m->vbo);
    glBindBuffer(GL_ARRAY_BUFFER, m->vbo);
    glBufferData(GL_ARRAY_BUFFER, (GLsizeiptr)(sizeof(float) * BS_VERTEX_FLOATS * m->nverts), m->verts, GL_STATIC_DRAW);
    glGenBuffers(1, &m->ibo);
    glBindBuffer(GL_ELEMENT_ARRAY_BUFFER, m->ibo);
    glBufferData(GL_ELEMENT_ARRAY_BUFFER, (GLsizeiptr)(sizeof(unsigned) * m->nindices), m->indices, GL_STATIC_DRAW);
    const GLsizei stride = sizeof(float) * BS_VERTEX_FLOATS;
    for (int a = 0; a < 3; a++) {
        static const int sizes[3] = {3, 3, 2}, offs[3] = {0, 3, 6};
        glEnableVertexAttribArray((GLuint)a);
        glVertexAttribPointer((GLuint)a, sizes[a], GL_FLOAT, GL_FALSE, stride, (void *)(sizeof(float) * offs[a]));
    }
}

void bs_render_release_mesh(bs_mesh *m) {
    if (!m->vao) return;
    glDeleteVertexArrays(1, &m->vao);
    glDeleteBuffers(1, &m->vbo);
    glDeleteBuffers(1, &m->ibo);
    m->vao = m->vbo = m->ibo = 0;
}

void bs_render_release_texture(bs_texture *t) {
    if (!t->gl) return;
    glDeleteTextures(1, &t->gl);
    t->gl = 0;
}

static void bind_texture(bs_renderer *r, bs_texture *t) {
    if (!t) {
        glBindTexture(GL_TEXTURE_2D, r->white_tex);
        return;
    }
    if (!t->gl) {
        glGenTextures(1, &t->gl);
        glBindTexture(GL_TEXTURE_2D, t->gl);
        glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_NEAREST);
        glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_NEAREST);
        glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_S, GL_CLAMP_TO_EDGE);
        glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_T, GL_CLAMP_TO_EDGE);
        glTexImage2D(GL_TEXTURE_2D, 0, GL_RGBA8, t->w, t->h, 0, GL_RGBA, GL_UNSIGNED_BYTE, t->pixels);
        t->dirty = 0;
    }
    glBindTexture(GL_TEXTURE_2D, t->gl);
    if (t->dirty) {
        glTexSubImage2D(GL_TEXTURE_2D, 0, 0, 0, t->w, t->h, GL_RGBA, GL_UNSIGNED_BYTE, t->pixels);
        t->dirty = 0;
    }
}

static void draw_2d(bs_renderer *r, bs_scene *s) {
    r->last_quads = s->nverts / 6;
    if (!s->nverts) return;
    glDisable(GL_DEPTH_TEST);
    glDisable(GL_CULL_FACE);
    glEnable(GL_BLEND);
    glBlendFunc(GL_SRC_ALPHA, GL_ONE_MINUS_SRC_ALPHA);
    glUseProgram(r->prog_ui);
    glUniform2f(r->u_screen, (float)r->w, (float)r->h);
    glUniform1i(r->u_tex, 0);
    glActiveTexture(GL_TEXTURE0);
    glBindVertexArray(r->ui_vao);
    glBindBuffer(GL_ARRAY_BUFFER, r->ui_vbo);
    glBufferData(GL_ARRAY_BUFFER, (GLsizeiptr)(sizeof(bs_vert2d) * s->nverts), s->verts, GL_STREAM_DRAW);
    for (int i = 0; i < s->ncmds; i++) {
        bind_texture(r, s->cmds[i].tex);
        glDrawArrays(GL_TRIANGLES, s->cmds[i].first, s->cmds[i].count);
    }
    glBindVertexArray(0);
    glDisable(GL_BLEND);
}

void bs_render_frame(bs_renderer *r, bs_scene *s, int win_w, int win_h) {
    glBindFramebuffer(GL_FRAMEBUFFER, r->fbo);
    glViewport(0, 0, r->w, r->h);
    glEnable(GL_DEPTH_TEST);
    glEnable(GL_CULL_FACE);
    glClearColor(s->clear.x, s->clear.y, s->clear.z, 1);
    glClear(GL_COLOR_BUFFER_BIT | GL_DEPTH_BUFFER_BIT);
    glUseProgram(r->prog_lit);
    bs_mat4 vp = bs_m4_mul(bs_scene_proj(s, (float)r->w / r->h), bs_scene_view(s));
    glUniform3f(r->u_light_dir, s->light_dir.x, s->light_dir.y, s->light_dir.z);
    glUniform3f(r->u_light_color, s->light_color.x, s->light_color.y, s->light_color.z);
    glUniform3f(r->u_ambient, s->ambient.x, s->ambient.y, s->ambient.z);
    glUniform3f(r->u_eye, s->eye.x, s->eye.y, s->eye.z);
    float lp[3 * BS_MAX_POINT_LIGHTS], lc[3 * BS_MAX_POINT_LIGHTS], lr[BS_MAX_POINT_LIGHTS];
    for (int i = 0; i < s->nlights; i++) {
        SDL_memcpy(&lp[i * 3], &s->lights[i].pos, sizeof(float) * 3);
        SDL_memcpy(&lc[i * 3], &s->lights[i].color, sizeof(float) * 3);
        lr[i] = s->lights[i].range;
    }
    glUniform1i(r->u_nlights, s->nlights);
    if (s->nlights) {
        glUniform3fv(r->u_lpos, s->nlights, lp);
        glUniform3fv(r->u_lcolor, s->nlights, lc);
        glUniform1fv(r->u_lrange, s->nlights, lr);
    }
    for (int i = 0; i < s->count; i++) {
        bs_draw_item *it = &s->items[i];
        if (!it->mesh->vao) upload(it->mesh);
        bs_mat4 mvp = bs_m4_mul(vp, it->model);
        glUniformMatrix4fv(r->u_mvp, 1, GL_FALSE, mvp.m);
        glUniformMatrix4fv(r->u_model, 1, GL_FALSE, it->model.m);
        glUniform3f(r->u_color, it->color[0], it->color[1], it->color[2]);
        glBindVertexArray(it->mesh->vao);
        glDrawElements(GL_TRIANGLES, it->mesh->nindices, GL_UNSIGNED_INT, 0);
    }
    glBindVertexArray(0);
    r->last_draws = s->count;
    draw_2d(r, s);
    bs_scene_clear(s);

    /* nearest-neighbor upscale into the letterboxed window area */
    int lb[4];
    bs_letterbox(win_w, win_h, r->w, r->h, lb);
    glBindFramebuffer(GL_FRAMEBUFFER, 0);
    glViewport(0, 0, win_w, win_h);
    glClearColor(0, 0, 0, 1);
    glClear(GL_COLOR_BUFFER_BIT);
    glBindFramebuffer(GL_READ_FRAMEBUFFER, r->fbo);
    glBlitFramebuffer(0, 0, r->w, r->h, lb[0], lb[1], lb[0] + lb[2], lb[1] + lb[3], GL_COLOR_BUFFER_BIT, GL_NEAREST);
    glBindFramebuffer(GL_READ_FRAMEBUFFER, 0);
}

void bs_render_read_pixel(bs_renderer *r, int x, int y, unsigned char rgba[4]) {
    glBindFramebuffer(GL_FRAMEBUFFER, r->fbo);
    glReadPixels(x, y, 1, 1, GL_RGBA, GL_UNSIGNED_BYTE, rgba);
    glBindFramebuffer(GL_FRAMEBUFFER, 0);
}

int bs_render_screenshot(bs_renderer *r, const char *path) {
    unsigned char *px = SDL_malloc((size_t)r->w * (size_t)r->h * 4);
    glBindFramebuffer(GL_FRAMEBUFFER, r->fbo);
    glPixelStorei(GL_PACK_ALIGNMENT, 1);
    glReadPixels(0, 0, r->w, r->h, GL_RGBA, GL_UNSIGNED_BYTE, px);
    glBindFramebuffer(GL_FRAMEBUFFER, 0);
    int rc = bs_image_write_png(path, r->w, r->h, px, 1);
    SDL_free(px);
    return rc;
}
