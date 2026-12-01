#ifndef BS_TEXTURE_H
#define BS_TEXTURE_H
/* CPU-side RGBA texture; uploaded to the GPU lazily (and again after bs_texture_touch). */
typedef struct bs_texture {
    int w, h;
    unsigned char *pixels;
    unsigned gl;
    int dirty;
} bs_texture;

bs_texture *bs_texture_create(int w, int h, const unsigned char *rgba); /* rgba may be NULL (transparent) */
bs_texture *bs_texture_load(const char *vfs_path);                     /* NULL if missing/invalid */
void bs_texture_set(bs_texture *t, int x, int y, unsigned rgba);       /* 0xRRGGBBAA */
unsigned bs_texture_get(const bs_texture *t, int x, int y);
void bs_texture_touch(bs_texture *t);
void bs_texture_resize(bs_texture *t, int w, int h);                   /* cleared; same handle */
void bs_texture_free(bs_texture *t);
#endif
