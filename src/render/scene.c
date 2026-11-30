#include "render/scene.h"
#include "core/utf8.h"
#include <SDL3/SDL.h>

void bs_scene_init(bs_scene *s) {
    SDL_zerop(s);
    s->eye = bs_v3(0, 1.5f, 4);
    s->target = bs_v3(0, 0, 0);
    s->fov_deg = 60;
    s->light_dir = bs_v3_norm(bs_v3(-0.4f, -1, -0.3f));
    s->light_color = bs_v3(1, 0.95f, 0.85f);
    s->ambient = bs_v3(0.15f, 0.17f, 0.22f);
}

void bs_scene_free(bs_scene *s) {
    SDL_free(s->items);
    SDL_free(s->verts);
    SDL_free(s->cmds);
    SDL_zerop(s);
}

void bs_scene_clear(bs_scene *s) { s->count = s->nverts = s->ncmds = s->nlights = 0; }

#define GROW(arr, n, cap, first) \
    if ((n) == (cap)) { (cap) = (cap) ? (cap) * 2 : (first); (arr) = SDL_realloc((arr), sizeof *(arr) * (size_t)(cap)); }

void bs_scene_add(bs_scene *s, bs_mesh *m, bs_mat4 model, float r, float g, float b) {
    GROW(s->items, s->count, s->cap, 64);
    bs_draw_item *it = &s->items[s->count++];
    it->mesh = m;
    it->model = model;
    it->color[0] = r; it->color[1] = g; it->color[2] = b;
}

int bs_scene_light(bs_scene *s, bs_vec3 pos, bs_vec3 color, float range) {
    if (s->nlights == BS_MAX_POINT_LIGHTS) return -1;
    s->lights[s->nlights] = (bs_point_light){pos, color, range};
    return s->nlights++;
}

bs_mat4 bs_scene_view(const bs_scene *s) { return bs_m4_look_at(s->eye, s->target, bs_v3(0, 1, 0)); }

bs_mat4 bs_scene_proj(const bs_scene *s, float aspect) {
    return bs_m4_perspective(s->fov_deg * 3.14159265f / 180.0f, aspect, 0.05f, 200.0f);
}

static void vert(bs_scene *s, float x, float y, float u, float v, unsigned c) {
    GROW(s->verts, s->nverts, s->vcap, 1024);
    s->verts[s->nverts++] = (bs_vert2d){x, y, u, v, (unsigned char)(c >> 24), (unsigned char)(c >> 16),
                                        (unsigned char)(c >> 8), (unsigned char)c};
}

void bs_scene_quad(bs_scene *s, bs_texture *tex, float x, float y, float w, float h,
                   float u0, float v0, float u1, float v1, unsigned c) {
    if (s->ncmds == 0 || s->cmds[s->ncmds - 1].tex != tex) {
        GROW(s->cmds, s->ncmds, s->ccap, 64);
        s->cmds[s->ncmds++] = (bs_cmd2d){tex, s->nverts, 0};
    }
    vert(s, x, y, u0, v0, c);
    vert(s, x + w, y, u1, v0, c);
    vert(s, x + w, y + h, u1, v1, c);
    vert(s, x, y, u0, v0, c);
    vert(s, x + w, y + h, u1, v1, c);
    vert(s, x, y + h, u0, v1, c);
    s->cmds[s->ncmds - 1].count += 6;
}

int bs_text_width(const char *t, int scale) {
    int n = 0, line = 0;
    while (*t) {
        unsigned cp = bs_utf8_next(&t);
        if (cp == '\n') { line = 0; continue; }
        if (++line > n) n = line;
    }
    return n * 8 * scale;
}

int bs_scene_text(bs_scene *s, bs_texture *font, const char *text, float x, float y, int scale, unsigned c) {
    const char *t = text;
    float cx = x, sz = 8.0f * (float)scale;
    while (*t) {
        unsigned cp = bs_utf8_next(&t);
        if (cp == '\n') { cx = x; y += sz + (float)scale * 2; continue; }
        if (cp > 0xFF || (cp >= 0x7F && cp < 0xA0) || cp < 0x20) cp = '?';
        float u = (float)(cp % 16) / 16.0f, v = (float)(cp / 16) / 16.0f;
        if (cp != ' ') bs_scene_quad(s, font, cx, y, sz, sz, u, v, u + 1.0f / 16, v + 1.0f / 16, c);
        cx += sz;
    }
    return bs_text_width(text, scale);
}
