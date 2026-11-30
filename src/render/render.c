#include "render/render.h"
#include "core/log.h"
#include "core/vfs.h"
#include "core/image.h"
#include "platform/gl.h"
#include <SDL3/SDL.h>
#include <math.h>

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

char *bs_shader_compose(const char *body, int is_es, int fragment, const char *defines) {
    const char *ver = is_es ? "#version 300 es\nprecision highp float;\nprecision highp int;\n"
                              "precision highp sampler2DShadow;\nprecision highp samplerCubeShadow;\n"
                            : "#version 330 core\n";
    const char *stage = fragment ? "#define FRAGMENT 1\n" : "#define VERTEX 1\n";
    if (!defines) defines = "";
    size_t n = SDL_strlen(ver) + SDL_strlen(stage) + SDL_strlen(defines) + SDL_strlen(body) + 2;
    char *s = SDL_malloc(n);
    SDL_snprintf(s, n, "%s%s%s\n%s", ver, stage, defines, body);
    return s;
}

bs_mat4 bs_sun_matrix(bs_vec3 light_dir, bs_vec3 c, float radius) {
    bs_vec3 d = bs_v3_norm(light_dir);
    bs_vec3 up = fabsf(d.y) > 0.99f ? bs_v3(1, 0, 0) : bs_v3(0, 1, 0);
    bs_mat4 view = bs_m4_look_at(bs_v3_sub(c, bs_v3_scale(d, radius * 2)), c, up);
    bs_mat4 ortho = bs_m4_identity();
    float n = 0.1f, f = radius * 4;
    ortho.m[0] = 1 / radius;
    ortho.m[5] = 1 / radius;
    ortho.m[10] = -2 / (f - n);
    ortho.m[14] = -(f + n) / (f - n);
    return bs_m4_mul(ortho, view);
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

unsigned bs_shader_build(const char *body, int is_es, const char *defines, char *err, int errsz) {
    char *vs_src = bs_shader_compose(body, is_es, 0, defines), *fs_src = bs_shader_compose(body, is_es, 1, defines);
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

static unsigned load_program(const char *path, int is_es, const char *defines) {
    char *src = bs_vfs_read(path, NULL), err[1024] = "missing file";
    unsigned p = src ? bs_shader_build(src, is_es, defines, err, sizeof err) : 0;
    if (!p) BS_ERROR("shader %s: %s", path, err);
    SDL_free(src);
    return p;
}

static void lit_uniforms(unsigned p, bs_lit_uniforms *u) {
#define U(n) u->n = glGetUniformLocation(p, "u_" #n)
    U(mvp); U(model); U(color); U(uvrect); U(rough); U(metal); U(emissive); U(flags); U(tex);
    U(light_dir); U(light_color); U(ambient); U(eye); U(nlights); U(lpos); U(lcolor); U(lrange);
    U(sun_vp); U(sun_shadow); U(cube_shadow); U(cube_light); U(cube_far); U(has_cube); U(ao); U(has_ao); U(screen);
    U(fog_color); U(fog_density); U(fog_height);
#undef U
}

static void tex_params(GLenum target, GLenum filter) {
    glTexParameteri(target, GL_TEXTURE_MIN_FILTER, (GLint)filter);
    glTexParameteri(target, GL_TEXTURE_MAG_FILTER, (GLint)filter);
    glTexParameteri(target, GL_TEXTURE_WRAP_S, GL_CLAMP_TO_EDGE);
    glTexParameteri(target, GL_TEXTURE_WRAP_T, GL_CLAMP_TO_EDGE);
}

/* colour (RGBA8) and/or depth texture target; depth-only targets compare for shadow lookups */
static int make_target(bs_target *t, int w, int h, int color, int depth, int shadow) {
    t->w = w; t->h = h;
    glGenFramebuffers(1, &t->fbo);
    glBindFramebuffer(GL_FRAMEBUFFER, t->fbo);
    if (color) {
        glGenTextures(1, &t->color);
        glBindTexture(GL_TEXTURE_2D, t->color);
        glTexImage2D(GL_TEXTURE_2D, 0, GL_RGBA8, w, h, 0, GL_RGBA, GL_UNSIGNED_BYTE, NULL);
        tex_params(GL_TEXTURE_2D, GL_LINEAR);
        glFramebufferTexture2D(GL_FRAMEBUFFER, GL_COLOR_ATTACHMENT0, GL_TEXTURE_2D, t->color, 0);
    } else {
        GLenum none = GL_NONE;
        glDrawBuffers(1, &none);
        glReadBuffer(GL_NONE);
    }
    if (depth) {
        glGenTextures(1, &t->depth);
        glBindTexture(GL_TEXTURE_2D, t->depth);
        glTexImage2D(GL_TEXTURE_2D, 0, GL_DEPTH_COMPONENT24, w, h, 0, GL_DEPTH_COMPONENT, GL_UNSIGNED_INT, NULL);
        tex_params(GL_TEXTURE_2D, shadow ? GL_LINEAR : GL_NEAREST);
        if (shadow) {
            glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_COMPARE_MODE, GL_COMPARE_REF_TO_TEXTURE);
            glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_COMPARE_FUNC, GL_LEQUAL);
        }
        glFramebufferTexture2D(GL_FRAMEBUFFER, GL_DEPTH_ATTACHMENT, GL_TEXTURE_2D, t->depth, 0);
    }
    int ok = glCheckFramebufferStatus(GL_FRAMEBUFFER) == GL_FRAMEBUFFER_COMPLETE;
    glBindFramebuffer(GL_FRAMEBUFFER, 0);
    return ok;
}

static void free_target(bs_target *t) {
    if (t->fbo) glDeleteFramebuffers(1, &t->fbo);
    if (t->color) glDeleteTextures(1, &t->color);
    if (t->depth) glDeleteTextures(1, &t->depth);
    SDL_zerop(t);
}

static bs_mesh *unit_quad(int horizontal) {
    /* billboard: x -0.5..0.5, y 0..1 facing +z; water: x/z 0..1 facing +y */
    static const float bb[] = {-0.5f, 0, 0, 0, 0, 1, 0, 1, 0.5f, 0, 0, 0, 0, 1, 1, 1,
                               0.5f, 1, 0, 0, 0, 1, 1, 0, -0.5f, 1, 0, 0, 0, 1, 0, 0};
    static const float wp[] = {0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 0, 1, 0, 0, 1,
                               1, 0, 1, 0, 1, 0, 1, 1, 1, 0, 0, 0, 1, 0, 1, 0};
    static const unsigned idx[] = {0, 1, 2, 0, 2, 3};
    return bs_mesh_create(horizontal ? wp : bb, 4, idx, 6);
}

int bs_render_init(bs_renderer *r, int w, int h, int is_es) {
    SDL_zerop(r);
    r->w = w; r->h = h; r->is_es = is_es;
    r->sun_size = 1024;
    r->cube_size = 256;
    struct { unsigned *dst; const char *file, *defs; } progs[] = {
        {&r->prog_lit, "shaders/lit.glsl", NULL},
        {&r->prog_depth, "shaders/lit.glsl", "#define DEPTH_ONLY 1\n"},
        {&r->prog_cube, "shaders/lit.glsl", "#define DEPTH_ONLY 1\n#define CUBE_DEPTH 1\n"},
        {&r->prog_ui, "shaders/ui.glsl", NULL},
        {&r->prog_sky, "shaders/sky.glsl", NULL},
        {&r->prog_ssao, "shaders/ssao.glsl", NULL},
        {&r->prog_water, "shaders/water.glsl", NULL},
        {&r->prog_particle, "shaders/particle.glsl", NULL},
        {&r->prog_post, "shaders/post.glsl", NULL},
    };
    for (size_t i = 0; i < SDL_arraysize(progs); i++) {
        *progs[i].dst = load_program(progs[i].file, is_es, progs[i].defs);
        if (!*progs[i].dst) {
            bs_render_shutdown(r);
            return -1;
        }
    }
    lit_uniforms(r->prog_lit, &r->lu);
    lit_uniforms(r->prog_depth, &r->du);
    lit_uniforms(r->prog_cube, &r->cu);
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
    glGenVertexArrays(1, &r->part_vao);
    glBindVertexArray(r->part_vao);
    glGenBuffers(1, &r->part_vbo);
    glBindBuffer(GL_ARRAY_BUFFER, r->part_vbo);
    for (int a = 0; a < 3; a++) {
        static const int sizes[3] = {3, 2, 4}, offs[3] = {0, 3, 5};
        glEnableVertexAttribArray((GLuint)a);
        glVertexAttribPointer((GLuint)a, sizes[a], GL_FLOAT, GL_FALSE, sizeof(float) * 9, (void *)(sizeof(float) * offs[a]));
    }
    glGenVertexArrays(1, &r->quad_vao); /* empty VAO for full-screen triangles (gl_VertexID) */
    glBindVertexArray(0);

    static const unsigned char white[4] = {255, 255, 255, 255};
    glGenTextures(1, &r->white_tex);
    glBindTexture(GL_TEXTURE_2D, r->white_tex);
    glTexImage2D(GL_TEXTURE_2D, 0, GL_RGBA8, 1, 1, 0, GL_RGBA, GL_UNSIGNED_BYTE, white);
    tex_params(GL_TEXTURE_2D, GL_NEAREST);

    /* cube shadow map for the one shadow-casting point light */
    glGenTextures(1, &r->cube_tex);
    glBindTexture(GL_TEXTURE_CUBE_MAP, r->cube_tex);
    for (int f = 0; f < 6; f++)
        glTexImage2D(GL_TEXTURE_CUBE_MAP_POSITIVE_X + f, 0, GL_DEPTH_COMPONENT24, r->cube_size, r->cube_size, 0,
                     GL_DEPTH_COMPONENT, GL_UNSIGNED_INT, NULL);
    tex_params(GL_TEXTURE_CUBE_MAP, GL_LINEAR);
    glTexParameteri(GL_TEXTURE_CUBE_MAP, GL_TEXTURE_WRAP_R, GL_CLAMP_TO_EDGE);
    glTexParameteri(GL_TEXTURE_CUBE_MAP, GL_TEXTURE_COMPARE_MODE, GL_COMPARE_REF_TO_TEXTURE);
    glTexParameteri(GL_TEXTURE_CUBE_MAP, GL_TEXTURE_COMPARE_FUNC, GL_LEQUAL);
    glGenFramebuffers(1, &r->cube_fbo);
    glBindFramebuffer(GL_FRAMEBUFFER, r->cube_fbo);
    GLenum none = GL_NONE;
    glDrawBuffers(1, &none);
    glReadBuffer(GL_NONE);
    glBindFramebuffer(GL_FRAMEBUFFER, 0);

    int ok = make_target(&r->scene, w, h, 1, 1, 0) && make_target(&r->copy, w, h, 1, 1, 0) &&
             make_target(&r->ssao, w, h, 1, 0, 0) && make_target(&r->bloom_a, w / 2, h / 2, 1, 0, 0) &&
             make_target(&r->bloom_b, w / 2, h / 2, 1, 0, 0) &&
             make_target(&r->sun, r->sun_size, r->sun_size, 0, 1, 1);
    glGenTextures(1, &r->color_tex);
    glBindTexture(GL_TEXTURE_2D, r->color_tex);
    glTexImage2D(GL_TEXTURE_2D, 0, GL_RGBA8, w, h, 0, GL_RGBA, GL_UNSIGNED_BYTE, NULL);
    tex_params(GL_TEXTURE_2D, GL_NEAREST);
    glGenRenderbuffers(1, &r->depth_rb);
    glBindRenderbuffer(GL_RENDERBUFFER, r->depth_rb);
    glRenderbufferStorage(GL_RENDERBUFFER, GL_DEPTH_COMPONENT24, w, h);
    glGenFramebuffers(1, &r->fbo);
    glBindFramebuffer(GL_FRAMEBUFFER, r->fbo);
    glFramebufferTexture2D(GL_FRAMEBUFFER, GL_COLOR_ATTACHMENT0, GL_TEXTURE_2D, r->color_tex, 0);
    glFramebufferRenderbuffer(GL_FRAMEBUFFER, GL_DEPTH_ATTACHMENT, GL_RENDERBUFFER, r->depth_rb);
    ok = ok && glCheckFramebufferStatus(GL_FRAMEBUFFER) == GL_FRAMEBUFFER_COMPLETE;
    glBindFramebuffer(GL_FRAMEBUFFER, 0);
    if (!ok) {
        BS_ERROR("low-res framebuffer incomplete");
        bs_render_shutdown(r);
        return -1;
    }
    r->billboard = unit_quad(0);
    r->water_plane = unit_quad(1);
    r->ready = 1;
    return 0;
}

void bs_render_shutdown(bs_renderer *r) {
    unsigned progs[] = {r->prog_lit, r->prog_depth, r->prog_cube, r->prog_ui, r->prog_sky,
                        r->prog_ssao, r->prog_water, r->prog_particle, r->prog_post};
    for (size_t i = 0; i < SDL_arraysize(progs); i++)
        if (progs[i]) glDeleteProgram(progs[i]);
    bs_target *ts[] = {&r->scene, &r->copy, &r->ssao, &r->bloom_a, &r->bloom_b, &r->sun};
    for (size_t i = 0; i < SDL_arraysize(ts); i++) free_target(ts[i]);
    if (r->fbo) glDeleteFramebuffers(1, &r->fbo);
    if (r->cube_fbo) glDeleteFramebuffers(1, &r->cube_fbo);
    if (r->depth_rb) glDeleteRenderbuffers(1, &r->depth_rb);
    unsigned texs[] = {r->color_tex, r->white_tex, r->cube_tex};
    for (size_t i = 0; i < SDL_arraysize(texs); i++)
        if (texs[i]) glDeleteTextures(1, &texs[i]);
    unsigned bufs[] = {r->ui_vbo, r->part_vbo}, vaos[] = {r->ui_vao, r->part_vao, r->quad_vao};
    for (size_t i = 0; i < SDL_arraysize(bufs); i++)
        if (bufs[i]) glDeleteBuffers(1, &bufs[i]);
    for (size_t i = 0; i < SDL_arraysize(vaos); i++)
        if (vaos[i]) glDeleteVertexArrays(1, &vaos[i]);
    bs_mesh_free(r->billboard);
    bs_mesh_free(r->water_plane);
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
        glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_S, GL_REPEAT);
        glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_T, GL_REPEAT);
        glTexImage2D(GL_TEXTURE_2D, 0, GL_RGBA8, t->w, t->h, 0, GL_RGBA, GL_UNSIGNED_BYTE, t->pixels);
        t->dirty = 0;
    }
    glBindTexture(GL_TEXTURE_2D, t->gl);
    if (t->dirty) {
        glTexSubImage2D(GL_TEXTURE_2D, 0, 0, 0, t->w, t->h, GL_RGBA, GL_UNSIGNED_BYTE, t->pixels);
        t->dirty = 0;
    }
}

static void bind_unit(int unit, GLenum target, unsigned tex) {
    glActiveTexture(GL_TEXTURE0 + (GLenum)unit);
    glBindTexture(target, tex);
}

static void fullscreen(bs_renderer *r) {
    glBindVertexArray(r->quad_vao);
    glDrawArrays(GL_TRIANGLES, 0, 3);
}

static int U(unsigned p, const char *n) { return glGetUniformLocation(p, n); }
static void u3(unsigned p, const char *n, bs_vec3 v) { glUniform3f(U(p, n), v.x, v.y, v.z); }

/* Per-frame lighting uniforms of the lit program. */
static void setup_lit(bs_renderer *r, const bs_scene *s, const bs_lit_uniforms *u, int with_cube) {
    glUniform3f(u->light_dir, s->light_dir.x, s->light_dir.y, s->light_dir.z);
    glUniform3f(u->light_color, s->light_color.x, s->light_color.y, s->light_color.z);
    glUniform3f(u->ambient, s->ambient.x, s->ambient.y, s->ambient.z);
    glUniform3f(u->eye, s->eye.x, s->eye.y, s->eye.z);
    glUniform3f(u->fog_color, s->fog_color.x, s->fog_color.y, s->fog_color.z);
    glUniform1f(u->fog_density, s->fog_density);
    glUniform1f(u->fog_height, s->fog_height);
    glUniform2f(u->screen, (float)r->w, (float)r->h);
    float lp[3 * BS_MAX_POINT_LIGHTS], lc[3 * BS_MAX_POINT_LIGHTS], lr[BS_MAX_POINT_LIGHTS];
    for (int i = 0; i < s->nlights; i++) {
        SDL_memcpy(&lp[i * 3], &s->lights[i].pos, sizeof(float) * 3);
        SDL_memcpy(&lc[i * 3], &s->lights[i].color, sizeof(float) * 3);
        lr[i] = s->lights[i].range;
    }
    glUniform1i(u->nlights, s->nlights);
    if (s->nlights) {
        glUniform3fv(u->lpos, s->nlights, lp);
        glUniform3fv(u->lcolor, s->nlights, lc);
        glUniform1fv(u->lrange, s->nlights, lr);
    }
    glUniformMatrix4fv(u->sun_vp, 1, GL_FALSE, r->sun_vp.m);
    glUniform1i(u->tex, 0);
    glUniform1i(u->sun_shadow, 1);
    glUniform1i(u->cube_shadow, 2);
    glUniform1i(u->ao, 3);
    glUniform1i(u->has_cube, with_cube);
    glUniform1i(u->has_ao, s->tier == BS_TIER_HIGH);
    if (with_cube) {
        const bs_point_light *l = &s->lights[s->shadow_light];
        glUniform3f(u->cube_light, l->pos.x, l->pos.y, l->pos.z);
        glUniform1f(u->cube_far, l->range);
    }
}

static void draw_items(bs_renderer *r, const bs_scene *s, const bs_lit_uniforms *u, bs_mat4 vp, int shadow_pass) {
    for (int i = 0; i < s->count; i++) {
        const bs_draw_item *it = &s->items[i];
        const bs_material *m = &it->mat;
        if (shadow_pass && (m->flags & BS_DRAW_NO_SHADOW)) continue;
        if (!it->mesh->vao) upload(it->mesh);
        bs_mat4 model = (m->flags & BS_DRAW_BILLBOARD) ? bs_billboard_model(&it->model, s->eye) : it->model;
        bs_mat4 mvp = bs_m4_mul(vp, model);
        glUniformMatrix4fv(u->mvp, 1, GL_FALSE, mvp.m);
        glUniformMatrix4fv(u->model, 1, GL_FALSE, model.m);
        glUniform4f(u->color, m->color[0], m->color[1], m->color[2], m->color[3]);
        glUniform4f(u->uvrect, m->uv[0], m->uv[1], m->uv[2] - m->uv[0], m->uv[3] - m->uv[1]);
        glUniform1f(u->rough, m->rough);
        glUniform1f(u->metal, m->metal);
        glUniform1f(u->emissive, m->emissive);
        glUniform1i(u->flags, m->flags);
        glActiveTexture(GL_TEXTURE0);
        bind_texture(r, m->tex);
        glBindVertexArray(it->mesh->vao);
        glDrawElements(GL_TRIANGLES, it->mesh->nindices, GL_UNSIGNED_INT, 0);
    }
}

static void shadow_passes(bs_renderer *r, const bs_scene *s) {
    glEnable(GL_DEPTH_TEST);
    glDepthMask(GL_TRUE);
    glDisable(GL_CULL_FACE); /* thin generated geometry casts from both sides */
    glEnable(GL_POLYGON_OFFSET_FILL);
    glPolygonOffset(2.0f, 4.0f);
    int sun_size = s->tier == BS_TIER_HIGH ? r->sun_size : r->sun_size / 2;
    glBindFramebuffer(GL_FRAMEBUFFER, r->sun.fbo);
    glViewport(0, 0, sun_size, sun_size);
    glClear(GL_DEPTH_BUFFER_BIT);
    glUseProgram(r->prog_depth);
    glUniform1i(r->du.tex, 0);
    draw_items(r, s, &r->du, r->sun_vp, 1);
    if (s->shadow_light >= 0 && s->tier == BS_TIER_HIGH) {
        static const bs_vec3 dirs[6] = {{1, 0, 0}, {-1, 0, 0}, {0, 1, 0}, {0, -1, 0}, {0, 0, 1}, {0, 0, -1}};
        static const bs_vec3 ups[6] = {{0, -1, 0}, {0, -1, 0}, {0, 0, 1}, {0, 0, -1}, {0, -1, 0}, {0, -1, 0}};
        const bs_point_light *l = &s->lights[s->shadow_light];
        bs_mat4 proj = bs_m4_perspective(3.14159265f / 2, 1, 0.05f, l->range);
        glUseProgram(r->prog_cube);
        glUniform1i(r->cu.tex, 0);
        glUniform3f(r->cu.cube_light, l->pos.x, l->pos.y, l->pos.z);
        glUniform1f(r->cu.cube_far, l->range);
        glBindFramebuffer(GL_FRAMEBUFFER, r->cube_fbo);
        glViewport(0, 0, r->cube_size, r->cube_size);
        for (int f = 0; f < 6; f++) {
            glFramebufferTexture2D(GL_FRAMEBUFFER, GL_DEPTH_ATTACHMENT, GL_TEXTURE_CUBE_MAP_POSITIVE_X + (GLenum)f, r->cube_tex, 0);
            glClear(GL_DEPTH_BUFFER_BIT);
            bs_mat4 view = bs_m4_look_at(l->pos, bs_v3_add(l->pos, dirs[f]), ups[f]);
            draw_items(r, s, &r->cu, bs_m4_mul(proj, view), 1);
        }
    }
    glDisable(GL_POLYGON_OFFSET_FILL);
}

static void draw_particles(bs_renderer *r, const bs_scene *s, bs_mat4 vp) {
    const bs_particles *ps = s->particles;
    r->last_particles = ps ? ps->count : 0;
    if (!r->last_particles) return;
    bs_vec3 f = bs_v3_norm(bs_v3_sub(s->target, s->eye));
    bs_vec3 right = bs_v3_norm(bs_v3_cross(f, bs_v3(0, 1, 0))), up = bs_v3_cross(right, f);
    float *v = SDL_malloc(sizeof(float) * 9 * 6 * (size_t)ps->count);
    int n = 0, nadd = 0;
    /* two passes so alpha-blended particles come first, additive ones after */
    for (int pass = 0; pass < 2; pass++) {
        for (int i = 0; i < ps->count; i++) {
            const bs_particle *p = &ps->p[i];
            if (p->additive != pass) continue;
            float c[4], sz;
            bs_particle_look(p, c, &sz);
            static const float corner[6][2] = {{-1, -1}, {1, -1}, {1, 1}, {-1, -1}, {1, 1}, {-1, 1}};
            for (int k = 0; k < 6; k++) {
                float *o = &v[(n++) * 9];
                bs_vec3 q = bs_v3_add(p->pos, bs_v3_add(bs_v3_scale(right, corner[k][0] * sz), bs_v3_scale(up, corner[k][1] * sz)));
                o[0] = q.x; o[1] = q.y; o[2] = q.z;
                o[3] = corner[k][0]; o[4] = corner[k][1];
                SDL_memcpy(&o[5], c, sizeof c);
            }
            nadd += pass * 6;
        }
    }
    glUseProgram(r->prog_particle);
    glUniformMatrix4fv(U(r->prog_particle, "u_vp"), 1, GL_FALSE, vp.m);
    glUniform1i(U(r->prog_particle, "u_depth"), 4);
    glUniform2f(U(r->prog_particle, "u_screen"), (float)r->w, (float)r->h);
    glUniform2f(U(r->prog_particle, "u_near_far"), 0.05f, 200.0f);
    bind_unit(4, GL_TEXTURE_2D, r->copy.depth);
    glBindVertexArray(r->part_vao);
    glBindBuffer(GL_ARRAY_BUFFER, r->part_vbo);
    glBufferData(GL_ARRAY_BUFFER, (GLsizeiptr)(sizeof(float) * 9 * n), v, GL_STREAM_DRAW);
    SDL_free(v);
    glEnable(GL_BLEND);
    glBlendFunc(GL_SRC_ALPHA, GL_ONE_MINUS_SRC_ALPHA);
    glDrawArrays(GL_TRIANGLES, 0, n - nadd);
    glBlendFunc(GL_SRC_ALPHA, GL_ONE);
    glDrawArrays(GL_TRIANGLES, n - nadd, nadd);
    glDisable(GL_BLEND);
}

static void draw_water(bs_renderer *r, const bs_scene *s, bs_mat4 vp, bs_mat4 inv_vp) {
    if (!s->nwater) return;
    if (!r->water_plane->vao) upload(r->water_plane);
    unsigned p = r->prog_water;
    glUseProgram(p);
    glUniform1i(U(p, "u_scene"), 4);
    glUniform1i(U(p, "u_depth"), 5);
    bind_unit(4, GL_TEXTURE_2D, r->copy.color);
    bind_unit(5, GL_TEXTURE_2D, r->copy.depth);
    glUniform2f(U(p, "u_screen"), (float)r->w, (float)r->h);
    glUniform1f(U(p, "u_time"), s->time);
    u3(p, "u_eye", s->eye);
    u3(p, "u_light_dir", s->light_dir);
    u3(p, "u_light_color", s->light_color);
    u3(p, "u_ambient", s->ambient);
    glUniformMatrix4fv(U(p, "u_inv_vp"), 1, GL_FALSE, inv_vp.m);
    glUniform1f(U(p, "u_tod"), s->time_of_day);
    glUniform1f(U(p, "u_storm"), s->storm);
    glBindVertexArray(r->water_plane->vao);
    for (int i = 0; i < s->nwater; i++) {
        const bs_water *w = &s->water[i];
        bs_mat4 model = bs_m4_mul(bs_m4_translate(bs_v3(w->x0, w->y, w->z0)), bs_m4_scale(bs_v3(w->x1 - w->x0, 1, w->z1 - w->z0)));
        bs_mat4 mvp = bs_m4_mul(vp, model);
        glUniformMatrix4fv(U(p, "u_mvp"), 1, GL_FALSE, mvp.m);
        glUniformMatrix4fv(U(p, "u_model"), 1, GL_FALSE, model.m);
        glUniform3f(U(p, "u_color"), w->color[0], w->color[1], w->color[2]);
        glDrawElements(GL_TRIANGLES, 6, GL_UNSIGNED_INT, 0);
    }
}

static void post_pass(bs_renderer *r, bs_target *dst, int mode, unsigned src, float dx, float dy) {
    unsigned p = r->prog_post;
    glBindFramebuffer(GL_FRAMEBUFFER, dst ? dst->fbo : r->fbo);
    glViewport(0, 0, dst ? dst->w : r->w, dst ? dst->h : r->h);
    glUniform1i(U(p, "u_mode"), mode);
    glUniform2f(U(p, "u_dir"), dx, dy);
    bind_unit(0, GL_TEXTURE_2D, src);
    fullscreen(r);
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
    glDisable(GL_BLEND);
}

static bs_mat4 inverse(bs_mat4 m) {
    float inv[16], *a = m.m;
    inv[0] = a[5]*a[10]*a[15] - a[5]*a[11]*a[14] - a[9]*a[6]*a[15] + a[9]*a[7]*a[14] + a[13]*a[6]*a[11] - a[13]*a[7]*a[10];
    inv[4] = -a[4]*a[10]*a[15] + a[4]*a[11]*a[14] + a[8]*a[6]*a[15] - a[8]*a[7]*a[14] - a[12]*a[6]*a[11] + a[12]*a[7]*a[10];
    inv[8] = a[4]*a[9]*a[15] - a[4]*a[11]*a[13] - a[8]*a[5]*a[15] + a[8]*a[7]*a[13] + a[12]*a[5]*a[11] - a[12]*a[7]*a[9];
    inv[12] = -a[4]*a[9]*a[14] + a[4]*a[10]*a[13] + a[8]*a[5]*a[14] - a[8]*a[6]*a[13] - a[12]*a[5]*a[10] + a[12]*a[6]*a[9];
    inv[1] = -a[1]*a[10]*a[15] + a[1]*a[11]*a[14] + a[9]*a[2]*a[15] - a[9]*a[3]*a[14] - a[13]*a[2]*a[11] + a[13]*a[3]*a[10];
    inv[5] = a[0]*a[10]*a[15] - a[0]*a[11]*a[14] - a[8]*a[2]*a[15] + a[8]*a[3]*a[14] + a[12]*a[2]*a[11] - a[12]*a[3]*a[10];
    inv[9] = -a[0]*a[9]*a[15] + a[0]*a[11]*a[13] + a[8]*a[1]*a[15] - a[8]*a[3]*a[13] - a[12]*a[1]*a[11] + a[12]*a[3]*a[9];
    inv[13] = a[0]*a[9]*a[14] - a[0]*a[10]*a[13] - a[8]*a[1]*a[14] + a[8]*a[2]*a[13] + a[12]*a[1]*a[10] - a[12]*a[2]*a[9];
    inv[2] = a[1]*a[6]*a[15] - a[1]*a[7]*a[14] - a[5]*a[2]*a[15] + a[5]*a[3]*a[14] + a[13]*a[2]*a[7] - a[13]*a[3]*a[6];
    inv[6] = -a[0]*a[6]*a[15] + a[0]*a[7]*a[14] + a[4]*a[2]*a[15] - a[4]*a[3]*a[14] - a[12]*a[2]*a[7] + a[12]*a[3]*a[6];
    inv[10] = a[0]*a[5]*a[15] - a[0]*a[7]*a[13] - a[4]*a[1]*a[15] + a[4]*a[3]*a[13] + a[12]*a[1]*a[7] - a[12]*a[3]*a[5];
    inv[14] = -a[0]*a[5]*a[14] + a[0]*a[6]*a[13] + a[4]*a[1]*a[14] - a[4]*a[2]*a[13] - a[12]*a[1]*a[6] + a[12]*a[2]*a[5];
    inv[3] = -a[1]*a[6]*a[11] + a[1]*a[7]*a[10] + a[5]*a[2]*a[11] - a[5]*a[3]*a[10] - a[9]*a[2]*a[7] + a[9]*a[3]*a[6];
    inv[7] = a[0]*a[6]*a[11] - a[0]*a[7]*a[10] - a[4]*a[2]*a[11] + a[4]*a[3]*a[10] + a[8]*a[2]*a[7] - a[8]*a[3]*a[6];
    inv[11] = -a[0]*a[5]*a[11] + a[0]*a[7]*a[9] + a[4]*a[1]*a[11] - a[4]*a[3]*a[9] - a[8]*a[1]*a[7] + a[8]*a[3]*a[5];
    inv[15] = a[0]*a[5]*a[10] - a[0]*a[6]*a[9] - a[4]*a[1]*a[10] + a[4]*a[2]*a[9] + a[8]*a[1]*a[6] - a[8]*a[2]*a[5];
    float det = a[0] * inv[0] + a[1] * inv[4] + a[2] * inv[8] + a[3] * inv[12];
    bs_mat4 r;
    for (int i = 0; i < 16; i++) r.m[i] = inv[i] / (det != 0 ? det : 1);
    return r;
}

/* Render the scene with the given camera into the low-res composite target (r->fbo). */
static void render_view(bs_renderer *r, bs_scene *s, bs_mat4 view, bs_mat4 proj) {
    int high = s->tier == BS_TIER_HIGH;
    int with_cube = high && s->shadow_light >= 0 && s->shadow_light < s->nlights;
    if (!with_cube) s->shadow_light = -1;
    r->view = view;
    r->proj = proj;
    bs_mat4 vp = bs_m4_mul(r->proj, r->view), inv_vp = inverse(vp);
    r->sun_vp = bs_sun_matrix(s->light_dir, s->eye, s->sun_shadow_radius);
    glBindVertexArray(0);
    shadow_passes(r, s);

    /* depth pre-pass */
    glBindFramebuffer(GL_FRAMEBUFFER, r->scene.fbo);
    glViewport(0, 0, r->w, r->h);
    glEnable(GL_DEPTH_TEST);
    glDepthFunc(GL_LEQUAL);
    glDepthMask(GL_TRUE);
    glClearColor(s->clear.x, s->clear.y, s->clear.z, 1);
    glClear(GL_COLOR_BUFFER_BIT | GL_DEPTH_BUFFER_BIT);
    glColorMask(GL_FALSE, GL_FALSE, GL_FALSE, GL_FALSE);
    glUseProgram(r->prog_depth);
    glUniform1i(r->du.tex, 0);
    draw_items(r, s, &r->du, vp, 0);
    glColorMask(GL_TRUE, GL_TRUE, GL_TRUE, GL_TRUE);

    /* SSAO from the depth buffer */
    glDisable(GL_DEPTH_TEST);
    if (high) {
        glBindFramebuffer(GL_FRAMEBUFFER, r->ssao.fbo);
        glUseProgram(r->prog_ssao);
        glUniform1i(U(r->prog_ssao, "u_depth"), 0);
        glUniformMatrix4fv(U(r->prog_ssao, "u_inv_proj"), 1, GL_FALSE, inverse(r->proj).m);
        glUniform2f(U(r->prog_ssao, "u_screen"), (float)r->w, (float)r->h);
        bind_unit(0, GL_TEXTURE_2D, r->scene.depth);
        fullscreen(r);
    }

    /* opaque forward pass, depth already known */
    glBindFramebuffer(GL_FRAMEBUFFER, r->scene.fbo);
    glEnable(GL_DEPTH_TEST);
    glDepthMask(GL_FALSE);
    glUseProgram(r->prog_lit);
    setup_lit(r, s, &r->lu, with_cube);
    bind_unit(1, GL_TEXTURE_2D, r->sun.depth);
    bind_unit(2, GL_TEXTURE_CUBE_MAP, r->cube_tex);
    bind_unit(3, GL_TEXTURE_2D, high ? r->ssao.color : r->white_tex);
    draw_items(r, s, &r->lu, vp, 0);
    r->last_draws = s->count;

    /* sky where nothing was drawn */
    unsigned p = r->prog_sky;
    glUseProgram(p);
    glUniformMatrix4fv(U(p, "u_inv_vp"), 1, GL_FALSE, inv_vp.m);
    glUniform1f(U(p, "u_tod"), s->time_of_day);
    glUniform1f(U(p, "u_storm"), s->storm);
    glUniform1f(U(p, "u_time"), s->time);
    u3(p, "u_light_dir", s->light_dir);
    u3(p, "u_fog_color", s->fog_color);
    fullscreen(r);

    /* transparent: water (refracting a copy of the opaque image), then particles */
    glBindFramebuffer(GL_READ_FRAMEBUFFER, r->scene.fbo);
    glBindFramebuffer(GL_DRAW_FRAMEBUFFER, r->copy.fbo);
    glBlitFramebuffer(0, 0, r->w, r->h, 0, 0, r->w, r->h, GL_COLOR_BUFFER_BIT | GL_DEPTH_BUFFER_BIT, GL_NEAREST);
    glBindFramebuffer(GL_FRAMEBUFFER, r->scene.fbo);
    draw_water(r, s, vp, inv_vp);
    draw_particles(r, s, vp);
    glDepthMask(GL_TRUE);
    glDisable(GL_DEPTH_TEST);

    /* bloom (half resolution) and composite with light shafts, tone and dither */
    p = r->prog_post;
    glUseProgram(p);
    glUniform1i(U(p, "u_src"), 0);
    glUniform1i(U(p, "u_bloom"), 1);
    glUniform1i(U(p, "u_depth"), 2);
    glUniform1i(U(p, "u_sun_shadow"), 3);
    glUniformMatrix4fv(U(p, "u_inv_vp"), 1, GL_FALSE, inv_vp.m);
    glUniformMatrix4fv(U(p, "u_sun_vp"), 1, GL_FALSE, r->sun_vp.m);
    u3(p, "u_eye", s->eye);
    u3(p, "u_light_dir", s->light_dir);
    u3(p, "u_light_color", s->light_color);
    glUniform1f(U(p, "u_shafts"), high ? s->shafts : 0);
    glUniform1f(U(p, "u_bloom_strength"), s->bloom);
    glUniform1f(U(p, "u_exposure"), s->exposure);
    glUniform1i(U(p, "u_dither"), s->dither);
    glUniform1f(U(p, "u_storm"), s->storm);
    glUniform1f(U(p, "u_comfort"), s->comfort);
    /* every sampler needs a texture of its own kind, even in passes that skip it (WebGL checks) */
    bind_unit(1, GL_TEXTURE_2D, r->white_tex);
    bind_unit(2, GL_TEXTURE_2D, r->scene.depth);
    bind_unit(3, GL_TEXTURE_2D, r->sun.depth);
    post_pass(r, &r->bloom_a, 0, r->scene.color, 0, 0);
    post_pass(r, &r->bloom_b, 1, r->bloom_a.color, 1.0f / r->bloom_a.w, 0);
    post_pass(r, &r->bloom_a, 1, r->bloom_b.color, 0, 1.0f / r->bloom_a.h);
    bind_unit(1, GL_TEXTURE_2D, r->bloom_a.color);
    post_pass(r, NULL, 2, r->scene.color, 0, 0);
    glActiveTexture(GL_TEXTURE0);

    draw_2d(r, s);
}

void bs_render_frame(bs_renderer *r, bs_scene *s, int win_w, int win_h) {
    render_view(r, s, bs_scene_view(s), bs_scene_proj(s, (float)r->w / r->h));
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

bs_mat4 bs_xr_player_view(const bs_scene *s, const float *eye_view) {
    /* world -> player space: undo the player's yaw and position, then apply the head-relative eye view */
    bs_mat4 player = bs_m4_mul(bs_m4_rotate(bs_v3(0, 1, 0), s->xr_yaw), bs_m4_translate(bs_v3_scale(s->xr_origin, -1)));
    bs_mat4 eye;
    SDL_memcpy(eye.m, eye_view, sizeof eye.m);
    return bs_m4_mul(eye, player);
}

void bs_render_frame_xr(bs_renderer *r, bs_scene *s, unsigned fbo, const bs_xr_view *views, int n) {
    for (int i = 0; i < n; i++) {
        bs_mat4 proj;
        SDL_memcpy(proj.m, views[i].proj, sizeof proj.m);
        render_view(r, s, bs_xr_player_view(s, views[i].view), proj);
        const int *vp = views[i].viewport;
        glBindFramebuffer(GL_DRAW_FRAMEBUFFER, fbo);
        glBindFramebuffer(GL_READ_FRAMEBUFFER, r->fbo);
        glBlitFramebuffer(0, 0, r->w, r->h, vp[0], vp[1], vp[0] + vp[2], vp[1] + vp[3], GL_COLOR_BUFFER_BIT, GL_LINEAR);
        glBindFramebuffer(GL_FRAMEBUFFER, 0);
    }
    bs_scene_clear(s);
}
