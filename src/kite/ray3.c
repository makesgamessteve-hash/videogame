#include "kite/ray3.h"
#include <SDL3/SDL.h>
#include <math.h>

#define FOV_PLANE 0.66f

void r3_init(kite_r3 *r) {
    SDL_zerop(r);
    for (int i = 0; i < 256; i++) r->tile[i] = (r3_tile){-1, -1, -1, 0};
    r->z = 0.5f;
    r->sky = 0x1D2B53FF;
    r->ground = 0x5F574FFF;
    r->fog = 0x000000FF;
}

void r3_free(kite_r3 *r) {
    SDL_free(r->cells);
    SDL_free(r->open);
    r->cells = NULL;
    r->open = NULL;
}

void r3_set_tile(kite_r3 *r, int ch, int wall, int floor, int ceil, int door) {
    r->tile[ch & 255] = (r3_tile){(short)wall, (short)floor, (short)ceil, (unsigned char)(door != 0)};
}

int r3_set_map(kite_r3 *r, int w, int h, const char *const *rows) {
    if (w <= 0 || h <= 0 || w > 1024 || h > 1024) return -1;
    r3_free(r);
    r->w = w;
    r->h = h;
    r->cells = SDL_calloc((size_t)w * (size_t)h, 1);
    r->open = SDL_calloc((size_t)w * (size_t)h, sizeof(float));
    for (int y = 0; y < h; y++) {
        size_t n = SDL_strlen(rows[y]);
        for (int x = 0; x < w; x++) r->cells[y * w + x] = (unsigned char)(x < (int)n ? rows[y][x] : ' ');
    }
    return 0;
}

void r3_set_open(kite_r3 *r, int cx, int cy, float open) {
    if (cx < 0 || cy < 0 || cx >= r->w || cy >= r->h) return;
    r->open[cy * r->w + cx] = open < 0 ? 0 : open > 1 ? 1 : open;
}

int r3_solid(const kite_r3 *r, int cx, int cy) {
    if (cx < 0 || cy < 0 || cx >= r->w || cy >= r->h) return 1;
    const r3_tile *t = &r->tile[r->cells[cy * r->w + cx]];
    if (t->wall < 0) return 0;
    return !t->door || r->open[cy * r->w + cx] < 0.9f;
}

void r3_add_sprite(kite_r3 *r, float x, float y, int spr, float scale, float z, int cells) {
    if (r->nspr == R3_MAX_SPRITES) return;
    r->spr[r->nspr++] = (r3_sprite){x, y, scale, z, spr, cells < 1 ? 1 : cells > 8 ? 8 : cells};
}

typedef struct { float t, u; int tile, side; } hit;

/* March along the grid from (px,py) in direction (dx,dy); t is in units of the direction vector. */
static int cast(const kite_r3 *r, float px, float py, float dx, float dy, float maxd, hit *h) {
    int mx = (int)floorf(px), my = (int)floorf(py);
    float ddx = dx == 0 ? 1e30f : fabsf(1 / dx), ddy = dy == 0 ? 1e30f : fabsf(1 / dy);
    int sx = dx < 0 ? -1 : 1, sy = dy < 0 ? -1 : 1;
    float sdx = (dx < 0 ? px - (float)mx : (float)mx + 1 - px) * ddx;
    float sdy = (dy < 0 ? py - (float)my : (float)my + 1 - py) * ddy;
    for (int i = 0; i < 2048; i++) {
        float t;
        int side;
        if (sdx < sdy) { t = sdx; sdx += ddx; mx += sx; side = 0; }
        else { t = sdy; sdy += ddy; my += sy; side = 1; }
        if (t > maxd) return 0;
        if (mx < 0 || my < 0 || mx >= r->w || my >= r->h) {
            *h = (hit){t, 0, -1, side};
            return 1;
        }
        int ch = r->cells[my * r->w + mx];
        const r3_tile *tl = &r->tile[ch];
        if (tl->wall < 0) continue;
        if (tl->door) { /* the door is a plane through the middle of its cell; open doors slide aside */
            float tt = side == 0 ? ((float)mx + 0.5f - px) / dx : ((float)my + 0.5f - py) / dy;
            if (tt > (sdx < sdy ? sdx : sdy)) continue; /* the ray leaves the cell before reaching it */
            float w = side == 0 ? py + tt * dy : px + tt * dx;
            w -= floorf(w);
            float open = r->open[my * r->w + mx];
            if (w < open) continue;
            *h = (hit){tt, w - open, ch, side};
            return 1;
        }
        float w = side == 0 ? py + t * dy : px + t * dx;
        *h = (hit){t, w - floorf(w), ch, side};
        return 1;
    }
    return 0;
}

float r3_ray(const kite_r3 *r, float x, float y, float ang, float maxd) {
    hit h;
    return cast(r, x, y, cosf(ang), sinf(ang), maxd, &h) ? h.t : maxd;
}

/* Sample a square of `size` cells starting at sprite cell `cell` (u, v in 0..1). */
static unsigned texel_n(const bs_texture *sheet, int cell, int size, float u, float v) {
    if (!sheet || cell < 0) return 0;
    int cols = sheet->w / 16, px = 16 * size;
    if (cols == 0) return 0;
    int tx = (int)(u * (float)px), ty = (int)(v * (float)px);
    tx = tx < 0 ? 0 : tx > px - 1 ? px - 1 : tx;
    ty = ty < 0 ? 0 : ty > px - 1 ? px - 1 : ty;
    return bs_texture_get(sheet, cell % cols * 16 + tx, cell / cols * 16 + ty);
}

static unsigned texel(const bs_texture *sheet, int cell, float u, float v) { return texel_n(sheet, cell, 1, u, v); }

static unsigned shade(unsigned c, float k, unsigned fog, float f) {
    unsigned out = 0xFF;
    for (int s = 24; s >= 8; s -= 8) {
        float a = (float)((c >> s) & 255) * k, b = (float)((fog >> s) & 255);
        out |= (unsigned)(a + (b - a) * f) << s;
    }
    return out;
}

static float fog_of(const kite_r3 *r, float d) {
    if (r->fog_dist <= 0) return 0;
    float f = d / r->fog_dist;
    return f > 1 ? 1 : f;
}

static void put(bs_texture *s, int x, int y, unsigned c) {
    unsigned char *p = &s->pixels[((size_t)y * (size_t)s->w + (size_t)x) * 4];
    p[0] = (unsigned char)(c >> 24); p[1] = (unsigned char)(c >> 16); p[2] = (unsigned char)(c >> 8); p[3] = 255;
}

static const r3_tile *tile_at(const kite_r3 *r, float wx, float wy) {
    int cx = (int)floorf(wx), cy = (int)floorf(wy);
    if (cx < 0 || cy < 0 || cx >= r->w || cy >= r->h) return NULL;
    return &r->tile[r->cells[cy * r->w + cx]];
}

void r3_render(kite_r3 *r, bs_texture *s, const bs_texture *sheet) {
    int vx = r->vw ? r->vx : 0, vy = r->vw ? r->vy : 0, vw = r->vw ? r->vw : s->w, vh = r->vw ? r->vh : s->h;
    if (vx < 0) { vw += vx; vx = 0; }
    if (vy < 0) { vh += vy; vy = 0; }
    if (vx + vw > s->w) vw = s->w - vx;
    if (vy + vh > s->h) vh = s->h - vy;
    if (vw > R3_MAX_COLS) vw = R3_MAX_COLS;
    if (vw <= 0 || vh <= 0 || !r->cells) { r->nspr = 0; return; }
    float focal = (float)vw * 0.5f / FOV_PLANE, horizon = (float)vh * 0.5f + r->pitch;
    float ca = cosf(r->ang), sa = sinf(r->ang), plx = -sa * FOV_PLANE, ply = ca * FOV_PLANE;
    for (int c = 0; c < vw; c++) {
        float cam = 2 * ((float)c + 0.5f) / (float)vw - 1, rdx = ca + plx * cam, rdy = sa + ply * cam;
        hit h;
        int got = cast(r, r->x, r->y, rdx, rdy, 256, &h);
        float d = got ? h.t : 1e30f, top = 0, bot = 0;
        r->zbuf[c] = d;
        if (got) {
            top = horizon - (1 - r->z) * focal / d;
            bot = horizon + r->z * focal / d;
        }
        for (int y = 0; y < vh; y++) {
            float fy = (float)y + 0.5f;
            unsigned col;
            if (got && fy >= top && fy < bot) {
                unsigned t = h.tile < 0 ? 0 : texel(sheet, r->tile[h.tile].wall, h.u, (fy - top) / (bot - top));
                col = shade(t ? t : r->ground, h.side ? 0.78f : 1.0f, r->fog, fog_of(r, d));
            } else if (fy > horizon) {
                float dist = r->z * focal / (fy - horizon), wx = r->x + rdx * dist, wy = r->y + rdy * dist;
                const r3_tile *t = tile_at(r, wx, wy);
                unsigned tx = t ? texel(sheet, t->floor, wx - floorf(wx), wy - floorf(wy)) : 0;
                col = shade(tx ? tx : r->ground, 1, r->fog, fog_of(r, dist));
            } else {
                float dist = (1 - r->z) * focal / (horizon - fy), wx = r->x + rdx * dist, wy = r->y + rdy * dist;
                const r3_tile *t = tile_at(r, wx, wy);
                unsigned tx = t ? texel(sheet, t->ceil, wx - floorf(wx), wy - floorf(wy)) : 0;
                col = tx ? shade(tx, 1, r->fog, fog_of(r, dist)) : r->sky; /* open sky is never fogged */
            }
            put(s, vx + c, vy + y, col);
        }
    }
    /* sprites, far to near, hidden behind walls column by column */
    for (int i = 1; i < r->nspr; i++)
        for (int j = i; j > 0; j--) {
            float dj = (r->spr[j].x - r->x) * (r->spr[j].x - r->x) + (r->spr[j].y - r->y) * (r->spr[j].y - r->y);
            float dk = (r->spr[j - 1].x - r->x) * (r->spr[j - 1].x - r->x) + (r->spr[j - 1].y - r->y) * (r->spr[j - 1].y - r->y);
            if (dj <= dk) break;
            r3_sprite tmp = r->spr[j];
            r->spr[j] = r->spr[j - 1];
            r->spr[j - 1] = tmp;
        }
    float inv = 1 / (plx * sa - ca * ply);
    for (int i = 0; i < r->nspr; i++) {
        float rx = r->spr[i].x - r->x, ry = r->spr[i].y - r->y;
        float tx = inv * (sa * rx - ca * ry), ty = inv * (-ply * rx + plx * ry);
        if (ty <= 0.05f) continue;
        float size = r->spr[i].scale * focal / ty, cx = (float)vw * 0.5f * (1 + tx / ty);
        float bottom = horizon + (r->z - r->spr[i].z) * focal / ty, top = bottom - size, left = cx - size / 2;
        int c0 = (int)floorf(left), c1 = (int)ceilf(left + size), y0 = (int)floorf(top), y1 = (int)ceilf(bottom);
        for (int c = c0 < 0 ? 0 : c0; c < c1 && c < vw; c++) {
            if (ty >= r->zbuf[c]) continue;
            float u = ((float)c + 0.5f - left) / size;
            for (int y = y0 < 0 ? 0 : y0; y < y1 && y < vh; y++) {
                unsigned t = texel_n(sheet, r->spr[i].spr, r->spr[i].cells, u, ((float)y + 0.5f - top) / size);
                if (t & 0xFF) put(s, vx + c, vy + y, shade(t, 1, r->fog, fog_of(r, ty)));
            }
        }
    }
    r->nspr = 0;
    bs_texture_touch(s);
}
