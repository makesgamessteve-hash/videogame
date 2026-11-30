#include "render/scene.h"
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

void bs_scene_free(bs_scene *s) { SDL_free(s->items); SDL_zerop(s); }
void bs_scene_clear(bs_scene *s) { s->count = 0; }

void bs_scene_add(bs_scene *s, bs_mesh *m, bs_mat4 model, float r, float g, float b) {
    if (s->count == s->cap) {
        s->cap = s->cap ? s->cap * 2 : 64;
        s->items = SDL_realloc(s->items, sizeof *s->items * (size_t)s->cap);
    }
    bs_draw_item *it = &s->items[s->count++];
    it->mesh = m;
    it->model = model;
    it->color[0] = r; it->color[1] = g; it->color[2] = b;
}

bs_mat4 bs_scene_view(const bs_scene *s) { return bs_m4_look_at(s->eye, s->target, bs_v3(0, 1, 0)); }

bs_mat4 bs_scene_proj(const bs_scene *s, float aspect) {
    return bs_m4_perspective(s->fov_deg * 3.14159265f / 180.0f, aspect, 0.05f, 200.0f);
}
