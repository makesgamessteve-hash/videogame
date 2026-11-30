#include "render/scene.h"
#include "core/utf8.h"
#include <SDL3/SDL.h>
#include <math.h>

void bs_scene_init(bs_scene *s) {
    SDL_zerop(s);
    s->eye = bs_v3(0, 1.5f, 4);
    s->target = bs_v3(0, 0, 0);
    s->fov_deg = 60;
    s->light_dir = bs_v3_norm(bs_v3(-0.4f, -1, -0.3f));
    s->light_color = bs_v3(1, 0.95f, 0.85f);
    s->ambient = bs_v3(0.15f, 0.17f, 0.22f);
    s->time_of_day = 12;
    s->fog_color = bs_v3(0.5f, 0.55f, 0.65f);
    s->fog_height = 3;
    s->exposure = 1;
    s->bloom = 0.6f;
    s->shafts = 0.5f;
    s->sun_shadow_radius = 8;
    s->shadow_light = -1;
}

void bs_scene_free(bs_scene *s) {
    SDL_free(s->items);
    SDL_free(s->verts);
    SDL_free(s->cmds);
    SDL_zerop(s);
}

void bs_scene_clear(bs_scene *s) { s->count = s->nverts = s->ncmds = s->nlights = s->nwater = 0; s->shadow_light = -1; }

#define GROW(arr, n, cap, first) \
    if ((n) == (cap)) { (cap) = (cap) ? (cap) * 2 : (first); (arr) = SDL_realloc((arr), sizeof *(arr) * (size_t)(cap)); }

bs_material bs_material_default(void) {
    bs_material m = {NULL, {1, 1, 1, 1}, {0, 0, 1, 1}, 0.7f, 0, 0, 0};
    return m;
}

void bs_scene_add(bs_scene *s, bs_mesh *m, bs_mat4 model, const bs_material *mat) {
    GROW(s->items, s->count, s->cap, 64);
    bs_draw_item *it = &s->items[s->count++];
    it->mesh = m;
    it->model = model;
    it->mat = *mat;
}

int bs_scene_water(bs_scene *s, const bs_water *w) {
    if (s->nwater == BS_MAX_WATER) return -1;
    s->water[s->nwater] = *w;
    return s->nwater++;
}

static bs_vec3 mix3(bs_vec3 a, bs_vec3 b, float t) { return bs_v3_add(a, bs_v3_scale(bs_v3_sub(b, a), t)); }

void bs_scene_sky(bs_scene *s, float hours, float storm) {
    s->time_of_day = hours;
    s->storm = storm;
    float ang = (hours - 6.0f) / 12.0f * 3.14159265f; /* 0 at sunrise, pi at sunset */
    float day = SDL_clamp(sinf(ang) * 1.5f + 0.3f, 0.0f, 1.0f);
    bs_vec3 to_sun = bs_v3_norm(bs_v3(cosf(ang), sinf(ang), 0.35f));
    /* by night the moon (opposite side of the sky) lights the world */
    bs_vec3 to_light = day > 0.2f ? to_sun : bs_v3_scale(to_sun, -1);
    s->light_dir = bs_v3_scale(to_light, -1);
    bs_vec3 sun_col = mix3(bs_v3(1.0f, 0.55f, 0.3f), bs_v3(1.0f, 0.95f, 0.88f), SDL_clamp(day * 1.4f - 0.3f, 0.0f, 1.0f));
    bs_vec3 moon_col = bs_v3(0.16f, 0.2f, 0.32f);
    s->light_color = bs_v3_scale(day > 0.2f ? bs_v3_scale(sun_col, 3.0f * day) : moon_col, 1.0f - storm * 0.75f);
    s->ambient = bs_v3_scale(mix3(bs_v3(0.04f, 0.05f, 0.09f), bs_v3(0.35f, 0.42f, 0.55f), day), 1.0f - storm * 0.4f);
    s->fog_color = bs_v3_scale(mix3(bs_v3(0.03f, 0.035f, 0.06f), bs_v3(0.62f, 0.7f, 0.82f), day), 1.0f - storm * 0.5f);
}

bs_mat4 bs_billboard_model(const bs_mat4 *placed, bs_vec3 eye) {
    bs_vec3 pos = bs_v3(placed->m[12], placed->m[13], placed->m[14]);
    float yaw = atan2f(eye.x - pos.x, eye.z - pos.z);
    bs_mat4 rot = bs_m4_rotate(bs_v3(0, 1, 0), yaw);
    bs_mat4 r = bs_m4_mul(bs_m4_translate(pos), rot);
    return bs_m4_mul(r, bs_m4_scale(bs_v3(placed->m[0], placed->m[5], placed->m[10])));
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
