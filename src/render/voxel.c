#include "render/voxel.h"
#include <SDL3/SDL.h>

#define MAX_DIM 256

bs_vox *bs_vox_new(int sx, int sy, int sz, int nframes) {
    bs_vox *v = SDL_calloc(1, sizeof *v);
    v->nframes = nframes;
    v->frames = SDL_calloc((size_t)nframes, sizeof *v->frames);
    for (int i = 0; i < nframes; i++) {
        v->frames[i] = (bs_vox_frame){sx, sy, sz, SDL_calloc((size_t)sx * sy * sz, 1)};
    }
    for (int i = 0; i < 256; i++) { /* shortcut: grey ramp instead of MagicaVoxel's default palette; files normally carry RGBA */
        unsigned g = (unsigned)(255 - i);
        v->palette[i] = g << 24 | g << 16 | g << 8 | 0xFF;
    }
    return v;
}

void bs_vox_free(bs_vox *v) {
    if (!v) return;
    for (int i = 0; i < v->nframes; i++) SDL_free(v->frames[i].v);
    SDL_free(v->frames);
    SDL_free(v);
}

int bs_vox_get(const bs_vox_frame *f, int x, int y, int z) {
    if (x < 0 || y < 0 || z < 0 || x >= f->sx || y >= f->sy || z >= f->sz) return 0;
    return f->v[x + f->sx * (y + f->sy * z)];
}

void bs_vox_set(bs_vox_frame *f, int x, int y, int z, int c) {
    if (x < 0 || y < 0 || z < 0 || x >= f->sx || y >= f->sy || z >= f->sz) return;
    f->v[x + f->sx * (y + f->sy * z)] = (unsigned char)c;
}

/* ---- .vox parsing ---- */
typedef struct { const unsigned char *p; size_t n, pos; } rd;

static int u32(rd *r, unsigned *out) {
    if (r->pos + 4 > r->n) return 0;
    const unsigned char *p = r->p + r->pos;
    *out = (unsigned)p[0] | (unsigned)p[1] << 8 | (unsigned)p[2] << 16 | (unsigned)p[3] << 24;
    r->pos += 4;
    return 1;
}

static void set_err(char *err, int errsz, const char *msg) { if (err) SDL_strlcpy(err, msg, (size_t)errsz); }

bs_vox *bs_vox_parse(const void *data, size_t size, char *err, int errsz) {
    rd r = {data, size, 0};
    unsigned version, csize, chsize, sx = 0, sy = 0, sz = 0, rgba[256];
    int have_size = 0, have_rgba = 0, nframes = 0, cap = 0;
    bs_vox_frame *frames = NULL;
    if (size < 8 || SDL_memcmp(data, "VOX ", 4) != 0) { set_err(err, errsz, "not a .vox file"); return NULL; }
    r.pos = 4;
    u32(&r, &version);
    while (r.pos + 12 <= r.n) {
        char id[5] = {0};
        SDL_memcpy(id, r.p + r.pos, 4);
        r.pos += 4;
        u32(&r, &csize);
        u32(&r, &chsize);
        if (csize > r.n - r.pos) { set_err(err, errsz, "chunk exceeds file"); goto fail; }
        rd c = {r.p + r.pos, csize, 0};
        if (SDL_strcmp(id, "MAIN") == 0) continue; /* its children follow directly */
        if (SDL_strcmp(id, "SIZE") == 0) {
            if (!u32(&c, &sx) || !u32(&c, &sy) || !u32(&c, &sz) || !sx || !sy || !sz ||
                sx > MAX_DIM || sy > MAX_DIM || sz > MAX_DIM) { set_err(err, errsz, "bad SIZE"); goto fail; }
            have_size = 1;
        } else if (SDL_strcmp(id, "XYZI") == 0) {
            unsigned count;
            if (!have_size || !u32(&c, &count) || count > (csize - 4) / 4) { set_err(err, errsz, "bad XYZI"); goto fail; }
            if (nframes == cap) {
                cap = cap ? cap * 2 : 4;
                frames = SDL_realloc(frames, sizeof *frames * (size_t)cap);
            }
            bs_vox_frame *f = &frames[nframes++];
            *f = (bs_vox_frame){(int)sx, (int)sy, (int)sz, SDL_calloc((size_t)sx * sy * sz, 1)};
            for (unsigned i = 0; i < count; i++) {
                const unsigned char *q = c.p + 4 + i * 4;
                bs_vox_set(f, q[0], q[1], q[2], q[3]); /* out-of-range voxels are ignored */
            }
            have_size = 0;
        } else if (SDL_strcmp(id, "RGBA") == 0) {
            for (int i = 0; i < 256; i++) {
                unsigned v;
                if (!u32(&c, &v)) { set_err(err, errsz, "bad RGBA"); goto fail; }
                /* stored as r,g,b,a bytes; entry i is colour index i+1 */
                rgba[i] = (v & 0xFF) << 24 | (v >> 8 & 0xFF) << 16 | (v >> 16 & 0xFF) << 8 | v >> 24;
            }
            have_rgba = 1;
        }
        r.pos += csize; /* skip unknown chunks (scene graph, materials, ...) */
    }
    if (!nframes) { set_err(err, errsz, "no voxel data"); goto fail; }
    bs_vox *v = bs_vox_new(1, 1, 1, 1);
    SDL_free(v->frames[0].v);
    SDL_free(v->frames);
    v->frames = frames;
    v->nframes = nframes;
    if (have_rgba) SDL_memcpy(v->palette, rgba, sizeof rgba);
    return v;
fail:
    for (int i = 0; i < nframes; i++) SDL_free(frames[i].v);
    SDL_free(frames);
    return NULL;
}

/* ---- greedy meshing ---- */
typedef struct { float *v; unsigned *idx; int nv, ni, vcap, icap; } builder;

static void push_vert(builder *b, const float *f) {
    if (b->nv == b->vcap) {
        b->vcap = b->vcap ? b->vcap * 2 : 256;
        b->v = SDL_realloc(b->v, sizeof(float) * BS_VERTEX_FLOATS * (size_t)b->vcap);
    }
    SDL_memcpy(&b->v[b->nv++ * BS_VERTEX_FLOATS], f, sizeof(float) * BS_VERTEX_FLOATS);
}

static void push_idx(builder *b, unsigned i) {
    if (b->ni == b->icap) {
        b->icap = b->icap ? b->icap * 2 : 384;
        b->idx = SDL_realloc(b->idx, sizeof(unsigned) * (size_t)b->icap);
    }
    b->idx[b->ni++] = i;
}

static int solid(const bs_vox_frame *f, const int *p) { return bs_vox_get(f, p[0], p[1], p[2]) != 0; }

/* vox (x,y,z; z up) -> engine (x, z, -y), pivot at bottom centre */
static void to_engine(const bs_vox_frame *f, const float *p, float *out) {
    out[0] = p[0] - f->sx * 0.5f;
    out[1] = p[2];
    out[2] = -(p[1] - f->sy * 0.5f);
}

bs_mesh *bs_vox_mesh(const bs_vox_frame *f) {
    builder b = {0};
    int dims[3] = {f->sx, f->sy, f->sz};
    int *mask = SDL_malloc(sizeof(int) * MAX_DIM * MAX_DIM);
    for (int d = 0; d < 3; d++) {
        int u = (d + 1) % 3, v = (d + 2) % 3;
        for (int side = -1; side <= 1; side += 2) {
            for (int s = 0; s < dims[d]; s++) {
                /* build the face mask of this slice */
                for (int j = 0; j < dims[v]; j++)
                    for (int i = 0; i < dims[u]; i++) {
                        int q[3], n[3];
                        q[d] = s; q[u] = i; q[v] = j;
                        n[d] = s + side; n[u] = i; n[v] = j;
                        int c = bs_vox_get(f, q[0], q[1], q[2]), key = 0;
                        if (c && !solid(f, n)) {
                            static const int cu[4] = {-1, 1, 1, -1}, cv[4] = {-1, -1, 1, 1};
                            key = c;
                            for (int k = 0; k < 4; k++) {
                                int a[3] = {n[0], n[1], n[2]}, bb[3] = {n[0], n[1], n[2]}, cc[3] = {n[0], n[1], n[2]};
                                a[u] += cu[k]; bb[v] += cv[k]; cc[u] += cu[k]; cc[v] += cv[k];
                                int s1 = solid(f, a), s2 = solid(f, bb), co = solid(f, cc);
                                int ao = s1 && s2 ? 0 : 3 - (s1 + s2 + co);
                                key |= ao << (8 + 2 * k);
                            }
                        }
                        mask[i + j * dims[u]] = key;
                    }
                /* greedy merge of equal faces into rectangles */
                for (int j = 0; j < dims[v]; j++)
                    for (int i = 0; i < dims[u];) {
                        int key = mask[i + j * dims[u]];
                        if (!key) { i++; continue; }
                        int w = 1, h = 1;
                        while (i + w < dims[u] && mask[i + w + j * dims[u]] == key) w++;
                        for (; j + h < dims[v]; h++) {
                            int k;
                            for (k = 0; k < w && mask[i + k + (j + h) * dims[u]] == key; k++) {}
                            if (k < w) break;
                        }
                        for (int y = 0; y < h; y++)
                            for (int x = 0; x < w; x++) mask[i + x + (j + y) * dims[u]] = 0;
                        int c = key & 0xFF, ao[4];
                        for (int k = 0; k < 4; k++) ao[k] = key >> (8 + 2 * k) & 3;
                        static const int ou[4] = {0, 1, 1, 0}, ov[4] = {0, 0, 1, 1};
                        unsigned base = (unsigned)b.nv;
                        for (int k = 0; k < 4; k++) {
                            float p[3], vert[BS_VERTEX_FLOATS], nrm[3] = {0, 0, 0}, en[3], zero[3] = {0, 0, 0};
                            p[d] = (float)(s + (side > 0)); p[u] = (float)(i + ou[k] * w); p[v] = (float)(j + ov[k] * h);
                            nrm[d] = (float)side;
                            to_engine(f, p, vert);
                            to_engine(f, nrm, en);
                            to_engine(f, zero, nrm); /* subtract the pivot offset from the normal */
                            for (int a = 0; a < 3; a++) vert[3 + a] = en[a] - nrm[a];
                            vert[6] = ((float)(c - 1) + 0.5f) / 256.0f;
                            vert[7] = ((float)ao[k] + 0.5f) / 4.0f;
                            push_vert(&b, vert);
                        }
                        /* split along the diagonal that keeps AO interpolation symmetric */
                        int flip = ao[0] + ao[2] < ao[1] + ao[3];
                        static const unsigned tri[2][6] = {{0, 1, 2, 0, 2, 3}, {1, 2, 3, 1, 3, 0}};
                        for (int k = 0; k < 6; k++) {
                            int t = side > 0 ? k : 5 - k;
                            push_idx(&b, base + tri[flip][t]);
                        }
                        i += w;
                    }
            }
        }
    }
    SDL_free(mask);
    bs_mesh *m = b.nv ? bs_mesh_create(b.v, b.nv, b.idx, b.ni) : NULL;
    SDL_free(b.v);
    SDL_free(b.idx);
    return m;
}

bs_texture *bs_vox_palette_texture(const bs_vox *v) {
    bs_texture *t = bs_texture_create(256, 4, NULL);
    for (int r = 0; r < 4; r++) {
        float k = 0.45f + 0.55f * (float)r / 3.0f;
        for (int i = 0; i < 256; i++) {
            unsigned c = v->palette[i];
            unsigned rr = (unsigned)((float)(c >> 24) * k), gg = (unsigned)((float)(c >> 16 & 0xFF) * k),
                     bb = (unsigned)((float)(c >> 8 & 0xFF) * k);
            bs_texture_set(t, i, r, rr << 24 | gg << 16 | bb << 8 | (c & 0xFF));
        }
    }
    return t;
}
