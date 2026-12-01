#ifndef BS_CANVAS_H
#define BS_CANVAS_H
#include "render/texture.h"
/* Software drawing into a texture (KITE screens, editors). Colours are 0xRRGGBBAA; drawing
   with alpha 0 is a no-op; everything clips to the texture. */
void bs_canvas_clear(bs_texture *t, unsigned c);
void bs_canvas_pset(bs_texture *t, int x, int y, unsigned c);
void bs_canvas_line(bs_texture *t, int x0, int y0, int x1, int y1, unsigned c);
void bs_canvas_rect(bs_texture *t, int x, int y, int w, int h, unsigned c);
void bs_canvas_fill(bs_texture *t, int x, int y, int w, int h, unsigned c);
void bs_canvas_circ(bs_texture *t, int cx, int cy, int r, unsigned c, int filled);
/* Text with the 8x8 font atlas (Latin-1). Returns the width drawn. */
int  bs_canvas_text(bs_texture *t, const bs_texture *font, const char *utf8, int x, int y, unsigned c);
/* Copy src rect to dst (transparent pixels skipped), optionally mirrored and scaled by an integer. */
void bs_canvas_blit(bs_texture *dst, const bs_texture *src, int sx, int sy, int sw, int sh, int dx, int dy,
                    int flip_x, int scale);
/* Copy src rect into a dst rect of any size (nearest pixel, transparent skipped), optionally mirrored. */
void bs_canvas_stretch(bs_texture *dst, const bs_texture *src, int sx, int sy, int sw, int sh,
                       int dx, int dy, int dw, int dh, int flip_x);
#endif
