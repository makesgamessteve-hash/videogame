#include "render/canvas.h"
#include "core/utf8.h"
#include <stdlib.h>

/* pixels x0..x1-1 of row y, already clipped: a row at a time is much faster than pixel by pixel */
static void fill_row(bs_texture *t, int x0, int x1, int y, unsigned c) {
    unsigned char *p = &t->pixels[((size_t)y * (size_t)t->w + (size_t)x0) * 4];
    unsigned char r = (unsigned char)(c >> 24), g = (unsigned char)(c >> 16), b = (unsigned char)(c >> 8), a = (unsigned char)c;
    for (int i = x0; i < x1; i++, p += 4) { p[0] = r; p[1] = g; p[2] = b; p[3] = a; }
    t->dirty = 1;
}

void bs_canvas_clear(bs_texture *t, unsigned c) {
    for (int y = 0; y < t->h; y++) fill_row(t, 0, t->w, y, c);
}

void bs_canvas_pset(bs_texture *t, int x, int y, unsigned c) {
    if (c & 0xFF) bs_texture_set(t, x, y, c);
}

void bs_canvas_line(bs_texture *t, int x0, int y0, int x1, int y1, unsigned c) {
    int dx = abs(x1 - x0), dy = -abs(y1 - y0), sx = x0 < x1 ? 1 : -1, sy = y0 < y1 ? 1 : -1, err = dx + dy;
    for (int n = 0; n < 4096; n++) {
        bs_canvas_pset(t, x0, y0, c);
        if (x0 == x1 && y0 == y1) break;
        int e2 = 2 * err;
        if (e2 >= dy) { err += dy; x0 += sx; }
        if (e2 <= dx) { err += dx; y0 += sy; }
    }
}

void bs_canvas_fill(bs_texture *t, int x, int y, int w, int h, unsigned c) {
    if (!(c & 0xFF)) return;
    int x0 = x < 0 ? 0 : x, y0 = y < 0 ? 0 : y, x1 = x + w > t->w ? t->w : x + w, y1 = y + h > t->h ? t->h : y + h;
    if (x1 <= x0) return;
    for (int j = y0; j < y1; j++) fill_row(t, x0, x1, j, c);
}

void bs_canvas_rect(bs_texture *t, int x, int y, int w, int h, unsigned c) {
    if (w <= 0 || h <= 0) return;
    bs_canvas_fill(t, x, y, w, 1, c);
    bs_canvas_fill(t, x, y + h - 1, w, 1, c);
    bs_canvas_fill(t, x, y, 1, h, c);
    bs_canvas_fill(t, x + w - 1, y, 1, h, c);
}

void bs_canvas_circ(bs_texture *t, int cx, int cy, int r, unsigned c, int filled) {
    if (r < 0) return;
    for (int y = -r; y <= r; y++)
        for (int x = -r; x <= r; x++) {
            int d = x * x + y * y;
            if (d <= r * r + r && (filled || d >= r * r - r)) bs_canvas_pset(t, cx + x, cy + y, c);
        }
}

int bs_canvas_text(bs_texture *t, const bs_texture *font, const char *s, int x, int y, unsigned c) {
    int cx = x;
    while (*s) {
        unsigned cp = bs_utf8_next(&s);
        if (cp == '\n') { cx = x; y += 10; continue; }
        if (cp > 0xFF || (cp >= 0x7F && cp < 0xA0) || cp < 0x20) cp = '?';
        int gx = (int)(cp % 16) * 8, gy = (int)(cp / 16) * 8;
        for (int j = 0; j < 8; j++)
            for (int i = 0; i < 8; i++)
                if (bs_texture_get(font, gx + i, gy + j) & 0xFF) bs_canvas_pset(t, cx + i, y + j, c);
        cx += 8;
    }
    return cx - x;
}

void bs_canvas_blit(bs_texture *dst, const bs_texture *src, int sx, int sy, int sw, int sh, int dx, int dy,
                    int flip_x, int scale) {
    if (scale < 1) scale = 1;
    for (int j = 0; j < sh; j++)
        for (int i = 0; i < sw; i++) {
            unsigned c = bs_texture_get(src, sx + (flip_x ? sw - 1 - i : i), sy + j);
            if (!(c & 0xFF)) continue;
            for (int b = 0; b < scale; b++)
                for (int a = 0; a < scale; a++) bs_texture_set(dst, dx + i * scale + a, dy + j * scale + b, c);
        }
}

void bs_canvas_stretch(bs_texture *dst, const bs_texture *src, int sx, int sy, int sw, int sh,
                       int dx, int dy, int dw, int dh, int flip_x) {
    if (sw <= 0 || sh <= 0 || dw <= 0 || dh <= 0) return;
    for (int j = 0; j < dh; j++) {
        if (dy + j < 0 || dy + j >= dst->h) continue;
        int v = sy + j * sh / dh;
        for (int i = 0; i < dw; i++) {
            int u = i * sw / dw;
            unsigned c = bs_texture_get(src, sx + (flip_x ? sw - 1 - u : u), v);
            if (c & 0xFF) bs_texture_set(dst, dx + i, dy + j, c);
        }
    }
}
