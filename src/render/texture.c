#include "render/texture.h"
#include "render/render.h"
#include "core/image.h"
#include "core/vfs.h"
#include <SDL3/SDL.h>

bs_texture *bs_texture_create(int w, int h, const unsigned char *rgba) {
    bs_texture *t = SDL_calloc(1, sizeof *t);
    t->w = w;
    t->h = h;
    t->pixels = SDL_calloc((size_t)w * (size_t)h, 4);
    if (rgba) SDL_memcpy(t->pixels, rgba, (size_t)w * (size_t)h * 4);
    t->dirty = 1;
    return t;
}

bs_texture *bs_texture_load(const char *path) {
    size_t size;
    void *file = bs_vfs_read(path, &size);
    if (!file) return NULL;
    int w, h;
    unsigned char *px = bs_image_decode(file, size, &w, &h);
    SDL_free(file);
    if (!px) return NULL;
    bs_texture *t = bs_texture_create(w, h, px);
    bs_image_free(px);
    return t;
}

void bs_texture_set(bs_texture *t, int x, int y, unsigned c) {
    if (x < 0 || y < 0 || x >= t->w || y >= t->h) return;
    unsigned char *p = &t->pixels[((size_t)y * (size_t)t->w + (size_t)x) * 4];
    p[0] = (unsigned char)(c >> 24); p[1] = (unsigned char)(c >> 16); p[2] = (unsigned char)(c >> 8); p[3] = (unsigned char)c;
    t->dirty = 1;
}

unsigned bs_texture_get(const bs_texture *t, int x, int y) {
    if (x < 0 || y < 0 || x >= t->w || y >= t->h) return 0;
    const unsigned char *p = &t->pixels[((size_t)y * (size_t)t->w + (size_t)x) * 4];
    return (unsigned)p[0] << 24 | (unsigned)p[1] << 16 | (unsigned)p[2] << 8 | p[3];
}

void bs_texture_touch(bs_texture *t) { t->dirty = 1; }

void bs_texture_resize(bs_texture *t, int w, int h) {
    bs_render_release_texture(t); /* the GPU copy has the old size; it is made again on next use */
    SDL_free(t->pixels);
    t->w = w;
    t->h = h;
    t->pixels = SDL_calloc((size_t)w * (size_t)h, 4);
    t->dirty = 1;
}

void bs_texture_free(bs_texture *t) {
    if (!t) return;
    bs_render_release_texture(t);
    SDL_free(t->pixels);
    SDL_free(t);
}
