#include "kite/vec3.h"
#include "render/canvas.h"
#include <SDL3/SDL.h>
#include <math.h>

#define NEAR 0.05f

void v3_init(kite_v3 *v) {
    SDL_zerop(v);
    v3_rotation(0, 0, 0, v->rot);
    v->fov = 70;
    v->light[0] = 0.3f;
    v->light[1] = -0.8f;
    v->light[2] = 0.5f;
}

void v3_free(kite_v3 *v) {
    for (int i = 0; i < v->nmesh; i++) {
        SDL_free(v->mesh[i].v);
        SDL_free(v->mesh[i].f);
    }
    SDL_free(v->zbuf);
    v->nmesh = 0;
    v->zbuf = NULL;
}

static void mul3(const float a[9], const float b[9], float out[9]) {
    for (int r = 0; r < 3; r++)
        for (int c = 0; c < 3; c++) out[r * 3 + c] = a[r * 3] * b[c] + a[r * 3 + 1] * b[3 + c] + a[r * 3 + 2] * b[6 + c];
}

void v3_rotation(float yaw, float pitch, float roll, float out[9]) {
    float cy = cosf(yaw), sy = sinf(yaw), cp = cosf(pitch), sp = sinf(pitch), cr = cosf(roll), sr = sinf(roll);
    float ry[9] = {cy, 0, sy, 0, 1, 0, -sy, 0, cy}, rx[9] = {1, 0, 0, 0, cp, sp, 0, -sp, cp};
    float rz[9] = {cr, -sr, 0, sr, cr, 0, 0, 0, 1}, t[9];
    mul3(ry, rx, t);
    mul3(t, rz, out);
}

int v3_new_mesh(kite_v3 *v) {
    if (v->nmesh == V3_MAX_MESHES) return -1;
    SDL_zerop(&v->mesh[v->nmesh]);
    return v->nmesh++;
}

int v3_vert(kite_v3 *v, int mesh, float x, float y, float z) {
    if (mesh < 0 || mesh >= v->nmesh) return -1;
    v3_mesh *m = &v->mesh[mesh];
    if (m->nv == m->cv) {
        m->cv = m->cv ? m->cv * 2 : 16;
        m->v = SDL_realloc(m->v, sizeof(float) * 3 * (size_t)m->cv);
    }
    m->v[m->nv * 3] = x;
    m->v[m->nv * 3 + 1] = y;
    m->v[m->nv * 3 + 2] = z;
    return m->nv++;
}

int v3_face(kite_v3 *v, int mesh, int a, int b, int c, int colour) {
    if (mesh < 0 || mesh >= v->nmesh) return -1;
    v3_mesh *m = &v->mesh[mesh];
    if (a < 0 || b < 0 || c < 0 || a >= m->nv || b >= m->nv || c >= m->nv) return -1;
    if (m->nf == m->cf) {
        m->cf = m->cf ? m->cf * 2 : 16;
        m->f = SDL_realloc(m->f, sizeof(int) * 4 * (size_t)m->cf);
    }
    int *f = &m->f[m->nf * 4];
    f[0] = a; f[1] = b; f[2] = c; f[3] = colour;
    return m->nf++;
}

void v3_camera(kite_v3 *v, float x, float y, float z, float yaw, float pitch, float roll) {
    v->cam[0] = x; v->cam[1] = y; v->cam[2] = z;
    v3_rotation(yaw, pitch, roll, v->rot);
}

void v3_draw(kite_v3 *v, int mesh, float x, float y, float z, float yaw, float pitch, float roll, float scale) {
    if (mesh < 0 || mesh >= v->nmesh || v->ninst == V3_MAX_INST) return;
    v3_inst *in = &v->inst[v->ninst++];
    in->mesh = mesh;
    v3_rotation(yaw, pitch, roll, in->m);
    in->p[0] = x; in->p[1] = y; in->p[2] = z;
    in->s = scale;
}

void v3_line(kite_v3 *v, const float a[3], const float b[3], unsigned c) {
    if (v->nprim == V3_MAX_PRIMS) return;
    v3_prim *p = &v->prim[v->nprim++];
    SDL_memcpy(p->a, a, sizeof p->a);
    SDL_memcpy(p->b, b, sizeof p->b);
    p->c = c;
    p->line = 1;
}

void v3_point(kite_v3 *v, const float a[3], unsigned c) {
    if (v->nprim == V3_MAX_PRIMS) return;
    v3_prim *p = &v->prim[v->nprim++];
    SDL_memcpy(p->a, a, sizeof p->a);
    p->c = c;
    p->line = 0;
}

/* ---- projection ---- */
typedef struct { int x, y, w, h; float f; } view;

static view view_of(const kite_v3 *v, const bs_texture *s) {
    view w = {v->vw ? v->vx : 0, v->vw ? v->vy : 0, v->vw ? v->vw : s->w, v->vw ? v->vh : s->h, 0};
    w.f = (float)w.w * 0.5f / tanf(v->fov * 0.5f * 3.14159265f / 180.0f);
    return w;
}

static void to_cam(const kite_v3 *v, const float p[3], float out[3]) {
    float d[3] = {p[0] - v->cam[0], p[1] - v->cam[1], p[2] - v->cam[2]};
    for (int k = 0; k < 3; k++) out[k] = d[0] * v->rot[k] + d[1] * v->rot[3 + k] + d[2] * v->rot[6 + k];
}

static void screen_of(const view *w, const float c[3], float out[3]) {
    out[0] = (float)w->x + (float)w->w * 0.5f + c[0] * w->f / c[2];
    out[1] = (float)w->y + (float)w->h * 0.5f - c[1] * w->f / c[2];
    out[2] = 1 / c[2];
}

int v3_project(const kite_v3 *v, const bs_texture *s, const float p[3], float *sx, float *sy) {
    view w = view_of(v, s);
    float c[3], o[3];
    to_cam(v, p, c);
    if (c[2] < NEAR) return 0;
    screen_of(&w, c, o);
    *sx = o[0];
    *sy = o[1];
    return o[0] >= (float)w.x && o[0] < (float)(w.x + w.w) && o[1] >= (float)w.y && o[1] < (float)(w.y + w.h);
}

/* ---- rasterizing ---- */
static void plot(kite_v3 *v, bs_texture *s, const view *w, int x, int y, float iz, unsigned c) {
    if (x < w->x || y < w->y || x >= w->x + w->w || y >= w->y + w->h) return;
    float *z = &v->zbuf[y * s->w + x];
    if (iz <= *z) return;
    *z = iz;
    unsigned char *p = &s->pixels[((size_t)y * (size_t)s->w + (size_t)x) * 4];
    p[0] = (unsigned char)(c >> 24); p[1] = (unsigned char)(c >> 16); p[2] = (unsigned char)(c >> 8); p[3] = 255;
}

static float edge(const float *a, const float *b, float x, float y) { return (b[0] - a[0]) * (y - a[1]) - (b[1] - a[1]) * (x - a[0]); }

static void tri(kite_v3 *v, bs_texture *s, const view *w, const float *a, const float *b, const float *c, unsigned col) {
    float area = edge(a, b, c[0], c[1]);
    if (fabsf(area) < 1e-6f) return;
    int x0 = (int)floorf(fminf(a[0], fminf(b[0], c[0]))), x1 = (int)ceilf(fmaxf(a[0], fmaxf(b[0], c[0])));
    int y0 = (int)floorf(fminf(a[1], fminf(b[1], c[1]))), y1 = (int)ceilf(fmaxf(a[1], fmaxf(b[1], c[1])));
    if (x0 < w->x) x0 = w->x;
    if (y0 < w->y) y0 = w->y;
    if (x1 > w->x + w->w) x1 = w->x + w->w;
    if (y1 > w->y + w->h) y1 = w->y + w->h;
    for (int y = y0; y < y1; y++)
        for (int x = x0; x < x1; x++) {
            float px = (float)x + 0.5f, py = (float)y + 0.5f;
            float e0 = edge(b, c, px, py) / area, e1 = edge(c, a, px, py) / area, e2 = edge(a, b, px, py) / area;
            if (e0 < 0 || e1 < 0 || e2 < 0) continue;
            plot(v, s, w, x, y, e0 * a[2] + e1 * b[2] + e2 * c[2], col);
        }
}

static unsigned shaded(unsigned c, float k) {
    unsigned out = 0xFF;
    for (int sft = 24; sft >= 8; sft -= 8) out |= (unsigned)((float)((c >> sft) & 255) * k) << sft;
    return out;
}

/* Clip a camera-space polygon against the near plane; returns the new vertex count (max 4). */
static int clip_near(const float in[3][3], float out[4][3]) {
    int n = 0;
    for (int i = 0; i < 3; i++) {
        const float *p = in[i], *q = in[(i + 1) % 3];
        int pin = p[2] >= NEAR, qin = q[2] >= NEAR;
        if (pin) { SDL_memcpy(out[n++], p, sizeof out[0]); }
        if (pin != qin) {
            float t = (NEAR - p[2]) / (q[2] - p[2]);
            for (int k = 0; k < 3; k++) out[n][k] = p[k] + (q[k] - p[k]) * t;
            n++;
        }
    }
    return n;
}

static void line3(kite_v3 *v, bs_texture *s, const view *w, const float a[3], const float b[3], unsigned c) {
    float ca[3], cb[3], sa[3], sb[3];
    to_cam(v, a, ca);
    to_cam(v, b, cb);
    if (ca[2] < NEAR && cb[2] < NEAR) return;
    if (ca[2] < NEAR || cb[2] < NEAR) { /* cut the part behind the camera */
        float *p = ca[2] < NEAR ? ca : cb, *q = ca[2] < NEAR ? cb : ca, t = (NEAR - p[2]) / (q[2] - p[2]);
        for (int k = 0; k < 3; k++) p[k] += (q[k] - p[k]) * t;
    }
    screen_of(w, ca, sa);
    screen_of(w, cb, sb);
    int n = (int)fmaxf(fabsf(sb[0] - sa[0]), fabsf(sb[1] - sa[1])) + 1;
    if (n > 2000) n = 2000;
    for (int i = 0; i <= n; i++) {
        float t = (float)i / (float)n;
        plot(v, s, w, (int)floorf(sa[0] + (sb[0] - sa[0]) * t), (int)floorf(sa[1] + (sb[1] - sa[1]) * t),
             sa[2] + (sb[2] - sa[2]) * t + 1e-4f, c);
    }
}

void v3_render(kite_v3 *v, bs_texture *s, const unsigned *pal, int npal, int wire) {
    view w = view_of(v, s);
    if (v->zw != s->w || v->zh != s->h) {
        SDL_free(v->zbuf);
        v->zbuf = SDL_malloc(sizeof(float) * (size_t)s->w * (size_t)s->h);
        v->zw = s->w;
        v->zh = s->h;
    }
    if (w.x < 0) { w.w += w.x; w.x = 0; }
    if (w.y < 0) { w.h += w.y; w.y = 0; }
    if (w.x + w.w > s->w) w.w = s->w - w.x;
    if (w.y + w.h > s->h) w.h = s->h - w.y;
    for (int y = w.y; y < w.y + w.h; y++)
        for (int x = w.x; x < w.x + w.w; x++) v->zbuf[y * s->w + x] = 0;
    float ll = sqrtf(v->light[0] * v->light[0] + v->light[1] * v->light[1] + v->light[2] * v->light[2]);
    if (ll == 0) ll = 1;
    for (int i = 0; i < v->ninst; i++) {
        const v3_inst *in = &v->inst[i];
        const v3_mesh *m = &v->mesh[in->mesh];
        for (int f = 0; f < m->nf; f++) {
            const int *fc = &m->f[f * 4];
            float wv[3][3], cv[3][3];
            for (int k = 0; k < 3; k++) {
                const float *lv = &m->v[fc[k] * 3];
                for (int r = 0; r < 3; r++)
                    wv[k][r] = in->p[r] + (in->m[r * 3] * lv[0] + in->m[r * 3 + 1] * lv[1] + in->m[r * 3 + 2] * lv[2]) * in->s;
            }
            float e1[3], e2[3], n[3];
            for (int r = 0; r < 3; r++) { e1[r] = wv[1][r] - wv[0][r]; e2[r] = wv[2][r] - wv[0][r]; }
            n[0] = e2[1] * e1[2] - e2[2] * e1[1]; /* outward normal of a counter-clockwise face */
            n[1] = e2[2] * e1[0] - e2[0] * e1[2];
            n[2] = e2[0] * e1[1] - e2[1] * e1[0];
            float nl = sqrtf(n[0] * n[0] + n[1] * n[1] + n[2] * n[2]);
            if (nl == 0) continue;
            float view_dot = n[0] * (v->cam[0] - wv[0][0]) + n[1] * (v->cam[1] - wv[0][1]) + n[2] * (v->cam[2] - wv[0][2]);
            if (view_dot <= 0) continue; /* facing away */
            float lit = -(n[0] * v->light[0] + n[1] * v->light[1] + n[2] * v->light[2]) / (nl * ll);
            unsigned col = shaded(pal[((fc[3] % npal) + npal) % npal], 0.35f + 0.65f * (lit > 0 ? lit : 0));
            for (int k = 0; k < 3; k++) to_cam(v, wv[k], cv[k]);
            float poly[4][3], sp[4][3];
            int np = clip_near((const float(*)[3])cv, poly);
            for (int k = 0; k < np; k++) screen_of(&w, poly[k], sp[k]);
            if (wire) {
                for (int k = 0; k < np; k++)
                    bs_canvas_line(s, (int)sp[k][0], (int)sp[k][1], (int)sp[(k + 1) % np][0], (int)sp[(k + 1) % np][1], col);
                continue;
            }
            for (int k = 1; k + 1 < np; k++) tri(v, s, &w, sp[0], sp[k], sp[k + 1], col);
        }
    }
    for (int i = 0; i < v->nprim; i++) {
        const v3_prim *p = &v->prim[i];
        unsigned col = pal[((int)(p->c % (unsigned)npal))];
        if (p->line) { line3(v, s, &w, p->a, p->b, col); continue; }
        float c[3], o[3];
        to_cam(v, p->a, c);
        if (c[2] < NEAR) continue;
        screen_of(&w, c, o);
        plot(v, s, &w, (int)floorf(o[0]), (int)floorf(o[1]), o[2], col);
    }
    v->ninst = v->nprim = 0;
    bs_texture_touch(s);
}
