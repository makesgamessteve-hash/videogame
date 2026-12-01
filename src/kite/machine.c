#include "kite/machine.h"
#include "kite/builtins.h"
#include "kite/python.h"
#include "kite/cc.h"
#include "kite/scheme.h"
#include "kite/haskell.h"
#include "kite/asm.h"
#include "kite/kjson.h"
#include "render/canvas.h"
#include "core/image.h"
#include <SDL3/SDL.h>
#include <math.h>

/* Palette: 16 base colours + 16 extras (KITE-16), then 32 more for the KITE-32: greys, skin,
   greens, blues, reds and browns, golds, purples and teals. */
static const unsigned default_palette[64] = {
    0x000000FF, 0x1D2B53FF, 0x7E2553FF, 0x008751FF, 0xAB5236FF, 0x5F574FFF, 0xC2C3C7FF, 0xFFF1E8FF,
    0xFF004DFF, 0xFFA300FF, 0xFFEC27FF, 0x00E436FF, 0x29ADFFFF, 0x83769CFF, 0xFF77A8FF, 0xFFCCAAFF,
    0x291814FF, 0x111D35FF, 0x422136FF, 0x125359FF, 0x742F29FF, 0x49333BFF, 0xA28879FF, 0xF3EF7DFF,
    0xBE1250FF, 0xFF6C24FF, 0xA8E72EFF, 0x00B543FF, 0x065AB5FF, 0x754665FF, 0xFF6E59FF, 0xFF9D81FF,
    0x0A0A0AFF, 0x202020FF, 0x383838FF, 0x505050FF, 0x6E6E6EFF, 0x8C8C8CFF, 0xB4B4B4FF, 0xDCDCDCFF,
    0x3B2219FF, 0x6B3E2EFF, 0xA86F4CFF, 0xE0AC7EFF, 0x0F2A12FF, 0x1E4D2BFF, 0x3E7A3AFF, 0x76B041FF,
    0x0B1633FF, 0x1B3A6BFF, 0x2F6DB5FF, 0x7EC8F2FF, 0x3A0B0BFF, 0x7A1414FF, 0xB52A1EFF, 0x6B4A2BFF,
    0x8A5A12FF, 0xC98A1BFF, 0xF2C14EFF, 0xFFE79AFF, 0x2A1640FF, 0x5B2C83FF, 0x1E6B6BFF, 0x48C9B0FF};

#define M(vm) ((kite_machine *)(ud))

unsigned kite_palette(const kite_machine *m, int i) {
    int n = m->model == 32 ? 64 : 32;
    return m->palette[((i % n) + n) % n];
}

void kite_print(kite_machine *m, const char *text) {
    const char *s = text;
    do {
        if (m->ncon == KITE_CON_LINES) {
            SDL_memmove(m->console[0], m->console[1], sizeof m->console[0] * (KITE_CON_LINES - 1));
            m->ncon--;
        }
        int n = 0;
        while (s[n] && s[n] != '\n' && n < 60) n++;
        SDL_memcpy(m->console[m->ncon], s, (size_t)n);
        m->console[m->ncon++][n] = 0;
        s += n;
        if (*s == '\n') s++;
    } while (*s);
}

static void on_print(kvm *vm, const char *t, void *ud) { kite_print(M(vm), t); }

static void on_poke(kvm *vm, int addr, int64_t v, void *ud) {
    kite_machine *m = M(vm);
    if (addr >= KITE_VRAM && addr < KITE_VRAM + m->w * m->h) {
        int i = addr - KITE_VRAM;
        bs_texture_set(m->screen, i % m->w, i / m->w, kite_palette(m, (int)v));
    }
}

static int num(kvm *vm, kv *a, int n, int i, double def, double *out) {
    if (i >= n) { *out = def; return 0; }
    if (!kv_is_num(a[i])) return kvm_error(vm, "Expected a number for argument %d, got %s", i + 1, kv_type_name(a[i]));
    *out = kv_num(a[i]);
    return 0;
}

#define ARGS(lo, hi, name) if (n < (lo) || n > (hi)) return kvm_error(vm, "%s() needs %d to %d values, got %d", name, lo, hi, n)
#define N(i, def, var) double var; if (num(vm, a, n, i, def, &var)) return -1

static int k_cls(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    ARGS(0, 1, "cls"); N(0, 0, c);
    bs_canvas_clear(M(vm)->screen, kite_palette(M(vm), (int)c));
    return 0;
}

static int k_pset(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    ARGS(3, 3, "pset"); N(0, 0, x); N(1, 0, y); N(2, 7, c);
    bs_canvas_pset(M(vm)->screen, (int)floor(x), (int)floor(y), kite_palette(M(vm), (int)c));
    return 0;
}

static int k_pget(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    ARGS(2, 2, "pget"); N(0, 0, x); N(1, 0, y);
    unsigned c = bs_texture_get(M(vm)->screen, (int)x, (int)y);
    *ret = kv_int(0);
    for (int i = 0; i < 32; i++) if (M(vm)->palette[i] == c) { *ret = kv_int(i); break; }
    return 0;
}

static int k_line(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    ARGS(5, 5, "line"); N(0, 0, x0); N(1, 0, y0); N(2, 0, x1); N(3, 0, y1); N(4, 7, c);
    bs_canvas_line(M(vm)->screen, (int)x0, (int)y0, (int)x1, (int)y1, kite_palette(M(vm), (int)c));
    return 0;
}

static int rectish(kvm *vm, kv *a, int n, void *ud, int fill) {
    ARGS(5, 5, fill ? "rectfill" : "rect"); N(0, 0, x); N(1, 0, y); N(2, 0, w); N(3, 0, h); N(4, 7, c);
    (fill ? bs_canvas_fill : bs_canvas_rect)(M(vm)->screen, (int)floor(x), (int)floor(y), (int)w, (int)h, kite_palette(M(vm), (int)c));
    return 0;
}
static int k_rect(kvm *vm, kv *a, int n, kv *ret, void *ud) { return rectish(vm, a, n, ud, 0); }
static int k_rectfill(kvm *vm, kv *a, int n, kv *ret, void *ud) { return rectish(vm, a, n, ud, 1); }

static int circish(kvm *vm, kv *a, int n, void *ud, int fill) {
    ARGS(4, 4, fill ? "circfill" : "circ"); N(0, 0, x); N(1, 0, y); N(2, 0, r); N(3, 7, c);
    bs_canvas_circ(M(vm)->screen, (int)x, (int)y, (int)r, kite_palette(M(vm), (int)c), fill);
    return 0;
}
static int k_circ(kvm *vm, kv *a, int n, kv *ret, void *ud) { return circish(vm, a, n, ud, 0); }
static int k_circfill(kvm *vm, kv *a, int n, kv *ret, void *ud) { return circish(vm, a, n, ud, 1); }

static int k_text(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    ARGS(3, 4, "text"); N(1, 0, x); N(2, 0, y); N(3, 7, c);
    kv s = kvm_tostr(vm, a[0]);
    *ret = kv_int(bs_canvas_text(M(vm)->screen, M(vm)->font, KSTR(s)->s, (int)floor(x), (int)floor(y), kite_palette(M(vm), (int)c)));
    return 0;
}

/* spr(n, x, y[, flip[, w, h]]): sprite cell n (w x h cells big) at x, y. */
static int k_spr(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    ARGS(3, 6, "spr"); N(0, 0, id); N(1, 0, x); N(2, 0, y); N(4, 1, cw); N(5, 1, ch);
    kite_machine *m = M(vm);
    if (!m->sprites) return 0;
    int cols = m->sprites->w / 16, i = (int)id;
    if (i < 0 || cols == 0) return 0;
    bs_canvas_blit(m->screen, m->sprites, i % cols * 16, i / cols * 16, 16 * (int)cw, 16 * (int)ch, (int)floor(x), (int)floor(y),
                   n > 3 && kv_truthy(a[3]), 1);
    return 0;
}

/* sspr(sx, sy, sw, sh, dx, dy[, dw, dh[, flip]]): any part of the sprite sheet, stretched. */
static int k_sspr(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    ARGS(6, 9, "sspr"); N(0, 0, sx); N(1, 0, sy); N(2, 16, sw); N(3, 16, sh); N(4, 0, dx); N(5, 0, dy);
    N(6, sw, dw); N(7, sh, dh);
    kite_machine *m = M(vm);
    if (m->sprites)
        bs_canvas_stretch(m->screen, m->sprites, (int)sx, (int)sy, (int)sw, (int)sh, (int)floor(dx), (int)floor(dy),
                          (int)dw, (int)dh, n > 8 && kv_truthy(a[8]));
    return 0;
}

/* pal(i, rgb) changes colour i to 0xRRGGBB; pal() brings every colour back. */
static int k_pal(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    ARGS(0, 2, "pal");
    kite_machine *m = M(vm);
    if (n == 0) { SDL_memcpy(m->palette, default_palette, sizeof default_palette); return 0; }
    ARGS(2, 2, "pal"); N(0, 0, i); N(1, 0, rgb);
    m->palette[((int)i % 64 + 64) % 64] = ((unsigned)rgb & 0xFFFFFF) << 8 | 0xFF;
    return 0;
}

static int k_btn(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    ARGS(1, 1, "btn"); N(0, 0, b);
    int i = (int)b;
    *ret = kv_bool(i >= 0 && i < KITE_BUTTONS && M(vm)->btn[i]);
    return 0;
}

static int k_btnp(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    ARGS(1, 1, "btnp"); N(0, 0, b);
    int i = (int)b;
    *ret = kv_bool(i >= 0 && i < KITE_BUTTONS && M(vm)->btn[i] && !M(vm)->btn_prev[i]);
    return 0;
}

static const char *waves[] = {"sine", "square", "saw", "triangle", "noise"};

static double field(kvm *vm, kv dict, const char *key, double def) {
    kv *v = kdict_get(KDICT(dict), kvm_str(vm, key));
    return v && kv_is_num(*v) ? kv_num(*v) : def;
}

/* sfx(freq[, seconds[, wave]]) or sfx("name") for a sound from the cart's "sounds". */
static int k_sfx(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    ARGS(1, 3, "sfx");
    bs_tone t = bs_tone_default();
    t.volume = 0.3f;
    if (a[0].t == KT_STR) {
        kv cart = kvm_get_global(vm, "_cart"), *sounds = cart.t == KT_DICT ? kdict_get(KDICT(cart), kvm_str(vm, "sounds")) : NULL;
        kv *s = sounds && sounds->t == KT_DICT ? kdict_get(KDICT(*sounds), a[0]) : NULL;
        if (!s || s->t != KT_DICT) return kvm_error(vm, "There is no sound called '%s' in this cart", KSTR(a[0])->s);
        kv *w = kdict_get(KDICT(*s), kvm_str(vm, "wave"));
        for (int i = 0; i < 5; i++) if (w && w->t == KT_STR && !SDL_strcmp(KSTR(*w)->s, waves[i])) t.wave = (bs_wave)i;
        t.freq = (float)field(vm, *s, "freq", 440);
        t.duration = (float)field(vm, *s, "dur", 0.1);
        t.volume = (float)field(vm, *s, "vol", 0.3);
        t.slide = (float)field(vm, *s, "slide", 0);
        t.duty = (float)field(vm, *s, "duty", 0.5);
        t.env.attack = (float)field(vm, *s, "a", t.env.attack);
        t.env.decay = (float)field(vm, *s, "d", t.env.decay);
        t.env.sustain = (float)field(vm, *s, "s", t.env.sustain);
        t.env.release = (float)field(vm, *s, "r", t.env.release);
    } else {
        N(0, 440, freq); N(1, 0.1, dur);
        t.freq = (float)freq;
        t.duration = (float)dur;
        if (n > 2 && a[2].t == KT_STR)
            for (int i = 0; i < 5; i++) if (!SDL_strcmp(KSTR(a[2])->s, waves[i])) t.wave = (bs_wave)i;
    }
    if (M(vm)->mixer) bs_mixer_play(M(vm)->mixer, &t);
    return 0;
}

/* music("name") starts a song from the cart's "songs"; music() stops. The OS plays it. */
static int k_music(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    ARGS(0, 1, "music");
    if (n && a[0].t != KT_STR) return kvm_error(vm, "music() needs a song name in quotes");
    SDL_strlcpy(M(vm)->music, n ? KSTR(a[0])->s : "-", sizeof M(vm)->music);
    M(vm)->music_dirty = 1;
    return 0;
}

static int k_frame(kvm *vm, kv *a, int n, kv *ret, void *ud) { return KITE_YIELD; }
static int k_time(kvm *vm, kv *a, int n, kv *ret, void *ud) { *ret = kv_float((double)M(vm)->frame / 60.0); return 0; }

static int k_peek(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    ARGS(1, 1, "peek"); N(0, 0, addr);
    if (addr < 0 || addr >= KITE_RAM) return kvm_error(vm, "Memory address must be 0..%d", KITE_RAM - 1);
    *ret = kv_int(vm->ram[(int)addr]);
    return 0;
}

static int k_poke(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    ARGS(2, 2, "poke"); N(0, 0, addr); N(1, 0, v);
    if (addr < 0 || addr >= KITE_RAM) return kvm_error(vm, "Memory address must be 0..%d", KITE_RAM - 1);
    vm->ram[(int)addr] = (int64_t)v;
    on_poke(vm, (int)addr, (int64_t)v, ud);
    return 0;
}

static int k_defined(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    ARGS(1, 1, "defined");
    if (a[0].t != KT_STR) return kvm_error(vm, "defined() needs a name in quotes");
    *ret = kv_bool(kdict_get(KDICT(vm->globals), a[0]) != NULL);
    return 0;
}

/* ---- mouse ---- */
static int k_mouse_x(kvm *vm, kv *a, int n, kv *ret, void *ud) { ARGS(0, 0, "mouse_x"); *ret = kv_int(M(vm)->mouse_x); return 0; }
static int k_mouse_y(kvm *vm, kv *a, int n, kv *ret, void *ud) { ARGS(0, 0, "mouse_y"); *ret = kv_int(M(vm)->mouse_y); return 0; }

static int mouse_button(kvm *vm, kv *a, int n, kv *ret, void *ud, int pressed) {
    ARGS(0, 1, pressed ? "mouse_btnp" : "mouse_btn"); N(0, 0, b);
    int i = (int)b;
    kite_machine *m = M(vm);
    *ret = kv_bool(i >= 0 && i < 2 && m->mouse[i] && (!pressed || !m->mouse_prev[i]));
    return 0;
}
static int k_mouse_btn(kvm *vm, kv *a, int n, kv *ret, void *ud) { return mouse_button(vm, a, n, ret, ud, 0); }
static int k_mouse_btnp(kvm *vm, kv *a, int n, kv *ret, void *ud) { return mouse_button(vm, a, n, ret, ud, 1); }

/* ---- saves: save(key, value) / load(key[, default]); the host keeps _save in the player's files ---- */
static kv save_dict(kvm *vm) {
    kv s = kvm_get_global(vm, "_save");
    if (s.t != KT_DICT) {
        s = kdict_new(&vm->heap, KT_DICT);
        kvm_set_global(vm, "_save", s);
    }
    return s;
}

static int k_save(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    ARGS(2, 2, "save");
    if (a[0].t != KT_STR) return kvm_error(vm, "save() needs a name in quotes first");
    kdict_set(&vm->heap, KDICT(save_dict(vm)), a[0], a[1]);
    M(vm)->save_dirty = 1;
    return 0;
}

static int k_load(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    ARGS(1, 2, "load");
    if (a[0].t != KT_STR) return kvm_error(vm, "load() needs a name in quotes");
    kv *v = kdict_get(KDICT(save_dict(vm)), a[0]);
    *ret = v ? *v : n > 1 ? a[1] : KNIL;
    return 0;
}

/* tr(key): the cart's text for the player's language (cart.json "strings": {"en": {...}, "de": {...}}). */
static kv *lookup2(kvm *vm, kv dict, kv k1, kv k2) {
    kv *x = dict.t == KT_DICT ? kdict_get(KDICT(dict), k1) : NULL;
    return x && x->t == KT_DICT ? kdict_get(KDICT(*x), k2) : NULL;
}

static int k_tr(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    ARGS(1, 1, "tr");
    if (a[0].t != KT_STR) return kvm_error(vm, "tr() needs a text name in quotes");
    kv cart = kvm_get_global(vm, "_cart"), *strings = cart.t == KT_DICT ? kdict_get(KDICT(cart), kvm_str(vm, "strings")) : NULL;
    kv lang = kvm_get_global(vm, "LANG");
    kv *s = strings && lang.t == KT_STR ? lookup2(vm, *strings, lang, a[0]) : NULL;
    if (!s && strings) s = lookup2(vm, *strings, kvm_str(vm, "en"), a[0]);
    *ret = s && s->t == KT_STR ? *s : a[0];
    return 0;
}

/* ---- the 3D chips share one view rectangle ---- */
static int k_view3d(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    ARGS(0, 4, "view3d"); N(0, 0, x); N(1, 0, y); N(2, 0, w); N(3, 0, h);
    kite_machine *m = M(vm);
    m->r3.vx = m->v3.vx = (int)x; m->r3.vy = m->v3.vy = (int)y;
    m->r3.vw = m->v3.vw = (int)w; m->r3.vh = m->v3.vh = (int)h;
    return 0;
}

/* ---- raycaster chip ---- */
static int k_r3_tile(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    ARGS(2, 5, "r3_tile"); N(1, -1, wall); N(2, -1, fl); N(3, -1, ce);
    int ch = a[0].t == KT_STR && KSTR(a[0])->len ? (unsigned char)KSTR(a[0])->s[0] : -1;
    if (ch < 0) return kvm_error(vm, "r3_tile() needs the map letter in quotes first");
    r3_set_tile(&M(vm)->r3, ch, (int)wall, (int)fl, (int)ce, n > 4 && kv_truthy(a[4]));
    return 0;
}

/* r3_map(rows): a list of strings, one per row of the map. */
static int k_r3_map(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    ARGS(1, 1, "r3_map");
    const char *rows[1024];
    int h = 0, w = 0;
    for (kv l = a[0]; h < 1024;) {
        kv row;
        if (l.t == KT_LIST) { if (h >= KLIST(l)->len) break; row = KLIST(l)->a[h]; }
        else if (l.t == KT_PAIR) { row = KPAIR(l)->car; }
        else break;
        if (row.t != KT_STR) return kvm_error(vm, "r3_map() needs a list of texts, one per row");
        rows[h++] = KSTR(row)->s;
        if (KSTR(row)->len > w) w = KSTR(row)->len;
        if (l.t == KT_PAIR) { l = KPAIR(l)->cdr; if (l.t == KT_PAIR) continue; break; }
    }
    if (r3_set_map(&M(vm)->r3, w, h, rows)) return kvm_error(vm, "r3_map() needs 1 to 1024 rows of 1 to 1024 letters");
    return 0;
}

static int k_r3_cam(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    ARGS(3, 5, "r3_cam"); N(0, 0, x); N(1, 0, y); N(2, 0, ang); N(3, 0.5, z); N(4, 0, pitch);
    kite_r3 *r = &M(vm)->r3;
    r->x = (float)x; r->y = (float)y; r->ang = (float)ang; r->z = (float)z; r->pitch = (float)pitch;
    return 0;
}

static int k_r3_sky(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    ARGS(2, 2, "r3_sky"); N(0, 1, sky); N(1, 5, ground);
    M(vm)->r3.sky = kite_palette(M(vm), (int)sky);
    M(vm)->r3.ground = kite_palette(M(vm), (int)ground);
    return 0;
}

static int k_r3_fog(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    ARGS(2, 2, "r3_fog"); N(0, 0, c); N(1, 0, dist);
    M(vm)->r3.fog = kite_palette(M(vm), (int)c);
    M(vm)->r3.fog_dist = (float)dist;
    return 0;
}

static int k_r3_door(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    ARGS(3, 3, "r3_door"); N(0, 0, x); N(1, 0, y); N(2, 0, open);
    r3_set_open(&M(vm)->r3, (int)x, (int)y, (float)open);
    return 0;
}

static int k_r3_sprite(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    ARGS(3, 6, "r3_sprite"); N(0, 0, x); N(1, 0, y); N(2, 0, s); N(3, 1, scale); N(4, 0, z); N(5, 1, cells);
    r3_add_sprite(&M(vm)->r3, (float)x, (float)y, (int)s, (float)scale, (float)z, (int)cells);
    return 0;
}

static int k_r3_draw(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    ARGS(0, 0, "r3_draw");
    r3_render(&M(vm)->r3, M(vm)->screen, M(vm)->sprites);
    return 0;
}

static int k_r3_ray(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    ARGS(3, 4, "r3_ray"); N(0, 0, x); N(1, 0, y); N(2, 0, ang); N(3, 64, maxd);
    *ret = kv_float(r3_ray(&M(vm)->r3, (float)x, (float)y, (float)ang, (float)maxd));
    return 0;
}

static int k_r3_solid(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    ARGS(2, 2, "r3_solid"); N(0, 0, x); N(1, 0, y);
    *ret = kv_bool(r3_solid(&M(vm)->r3, (int)floor(x), (int)floor(y)));
    return 0;
}

/* ---- vector chip ---- */
static int k_v3_mesh(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    ARGS(0, 0, "v3_mesh");
    int id = v3_new_mesh(&M(vm)->v3);
    if (id < 0) return kvm_error(vm, "The vector chip holds at most %d meshes", V3_MAX_MESHES);
    *ret = kv_int(id);
    return 0;
}

static int k_v3_vert(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    ARGS(4, 4, "v3_vert"); N(0, 0, id); N(1, 0, x); N(2, 0, y); N(3, 0, z);
    int i = v3_vert(&M(vm)->v3, (int)id, (float)x, (float)y, (float)z);
    if (i < 0) return kvm_error(vm, "There is no mesh number %d (make one with v3_mesh())", (int)id);
    *ret = kv_int(i);
    return 0;
}

static int k_v3_face(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    ARGS(5, 5, "v3_face"); N(0, 0, id); N(1, 0, x); N(2, 0, y); N(3, 0, z); N(4, 7, c);
    if (v3_face(&M(vm)->v3, (int)id, (int)x, (int)y, (int)z, (int)c) < 0)
        return kvm_error(vm, "v3_face() needs a mesh and three of its corner numbers");
    return 0;
}

static int k_v3_cam(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    ARGS(3, 6, "v3_cam"); N(0, 0, x); N(1, 0, y); N(2, 0, z); N(3, 0, yaw); N(4, 0, pitch); N(5, 0, roll);
    v3_camera(&M(vm)->v3, (float)x, (float)y, (float)z, (float)yaw, (float)pitch, (float)roll);
    return 0;
}

static int k_v3_fov(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    ARGS(1, 1, "v3_fov"); N(0, 70, deg);
    M(vm)->v3.fov = (float)(deg < 10 ? 10 : deg > 150 ? 150 : deg);
    return 0;
}

static int k_v3_light(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    ARGS(3, 3, "v3_light"); N(0, 0, x); N(1, -1, y); N(2, 0, z);
    kite_v3 *v = &M(vm)->v3;
    v->light[0] = (float)x; v->light[1] = (float)y; v->light[2] = (float)z;
    return 0;
}

static int k_v3_draw(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    ARGS(4, 8, "v3_draw"); N(0, 0, id); N(1, 0, x); N(2, 0, y); N(3, 0, z); N(4, 0, yaw); N(5, 0, pitch); N(6, 0, roll); N(7, 1, s);
    v3_draw(&M(vm)->v3, (int)id, (float)x, (float)y, (float)z, (float)yaw, (float)pitch, (float)roll, (float)s);
    return 0;
}

static int k_v3_line(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    ARGS(7, 7, "v3_line"); N(0, 0, x1); N(1, 0, y1); N(2, 0, z1); N(3, 0, x2); N(4, 0, y2); N(5, 0, z2); N(6, 7, c);
    float p[3] = {(float)x1, (float)y1, (float)z1}, q[3] = {(float)x2, (float)y2, (float)z2};
    v3_line(&M(vm)->v3, p, q, (unsigned)((int)c & 63));
    return 0;
}

static int k_v3_point(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    ARGS(4, 4, "v3_point"); N(0, 0, x); N(1, 0, y); N(2, 0, z); N(3, 7, c);
    float p[3] = {(float)x, (float)y, (float)z};
    v3_point(&M(vm)->v3, p, (unsigned)((int)c & 63));
    return 0;
}

static int k_v3_render(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    ARGS(0, 1, "v3_render");
    kite_machine *m = M(vm);
    v3_render(&m->v3, m->screen, m->palette, m->model == 32 ? 64 : 32, n > 0 && kv_truthy(a[0]));
    return 0;
}

static int project(kvm *vm, kv *a, int n, kv *ret, void *ud, int axis) {
    ARGS(3, 3, axis ? "v3_sy" : "v3_sx"); N(0, 0, x); N(1, 0, y); N(2, 0, z);
    float p[3] = {(float)x, (float)y, (float)z}, sx, sy;
    int vis = v3_project(&M(vm)->v3, M(vm)->screen, p, &sx, &sy);
    *ret = kv_int(vis ? (int)floorf(axis ? sy : sx) : -1);
    return 0;
}
static int k_v3_sx(kvm *vm, kv *a, int n, kv *ret, void *ud) { return project(vm, a, n, ret, ud, 0); }
static int k_v3_sy(kvm *vm, kv *a, int n, kv *ret, void *ud) { return project(vm, a, n, ret, ud, 1); }

static void register_natives(kite_machine *m) {
    static const struct { const char *n; knative_fn f; } list[] = {
        {"cls", k_cls}, {"pset", k_pset}, {"pget", k_pget}, {"line", k_line}, {"rect", k_rect},
        {"rectfill", k_rectfill}, {"circ", k_circ}, {"circfill", k_circfill}, {"text", k_text}, {"spr", k_spr},
        {"btn", k_btn}, {"btnp", k_btnp}, {"sfx", k_sfx}, {"music", k_music}, {"frame", k_frame}, {"time", k_time},
        {"peek", k_peek}, {"poke", k_poke}, {"defined", k_defined}, {"sspr", k_sspr}, {"pal", k_pal},
        {"mouse_x", k_mouse_x}, {"mouse_y", k_mouse_y}, {"mouse_btn", k_mouse_btn}, {"mouse_btnp", k_mouse_btnp},
        {"save", k_save}, {"load", k_load}, {"tr", k_tr}, {"view3d", k_view3d},
        {"r3_tile", k_r3_tile}, {"r3_map", k_r3_map}, {"r3_cam", k_r3_cam}, {"r3_sky", k_r3_sky}, {"r3_fog", k_r3_fog},
        {"r3_door", k_r3_door}, {"r3_sprite", k_r3_sprite}, {"r3_draw", k_r3_draw}, {"r3_ray", k_r3_ray},
        {"r3_solid", k_r3_solid}, {"v3_mesh", k_v3_mesh}, {"v3_vert", k_v3_vert}, {"v3_face", k_v3_face},
        {"v3_cam", k_v3_cam}, {"v3_fov", k_v3_fov}, {"v3_light", k_v3_light}, {"v3_draw", k_v3_draw},
        {"v3_line", k_v3_line}, {"v3_point", k_v3_point}, {"v3_render", k_v3_render}, {"v3_sx", k_v3_sx},
        {"v3_sy", k_v3_sy}};
    for (size_t i = 0; i < SDL_arraysize(list); i++) kvm_native(&m->vm, list[i].n, list[i].f, m);
    static const char *names[] = {"LEFT", "RIGHT", "UP", "DOWN", "A", "B", "C", "D", "START"};
    for (int i = 0; i < KITE_BUTTONS; i++) kvm_set_global(&m->vm, names[i], kv_int(i));
    kvm_set_global(&m->vm, "SCREEN_W", kv_int(m->w));
    kvm_set_global(&m->vm, "SCREEN_H", kv_int(m->h));
    kvm_set_global(&m->vm, "GORE", kv_bool(1));
    kvm_set_global(&m->vm, "LANG", kvm_str(&m->vm, "en"));
}

void kite_machine_set_model(kite_machine *m, int model) {
    m->model = model == 32 ? 32 : 16;
    int w = m->model == 32 ? KITE32_W : KITE_W, h = m->model == 32 ? KITE32_H : KITE_H;
    if (w != m->w || h != m->h) bs_texture_resize(m->screen, w, h);
    m->w = w;
    m->h = h;
    m->budget = m->model == 32 ? KITE32_BUDGET : KITE_BUDGET;
    kvm_set_global(&m->vm, "SCREEN_W", kv_int(w));
    kvm_set_global(&m->vm, "SCREEN_H", kv_int(h));
    bs_canvas_clear(m->screen, m->palette[0]);
}

void kite_machine_init(kite_machine *m, const bs_texture *font, bs_mixer *mixer) {
    SDL_zerop(m);
    m->font = font;
    m->mixer = mixer;
    m->screen = bs_texture_create(KITE_W, KITE_H, NULL);
    m->w = KITE_W;
    m->h = KITE_H;
    r3_init(&m->r3);
    v3_init(&m->v3);
    kite_machine_reset(m);
}

void kite_machine_reset(kite_machine *m) {
    if (m->vm.ram) kvm_free(&m->vm);
    kvm_init(&m->vm, 8 << 20);
    kbuiltins_register(&m->vm, 1234);
    m->vm.on_print = on_print;
    m->vm.print_ud = m;
    m->vm.on_poke = on_poke;
    m->vm.poke_ud = m;
    register_natives(m);
    bs_texture_free(m->sprites);
    m->sprites = NULL;
    SDL_memcpy(m->palette, default_palette, sizeof default_palette);
    r3_free(&m->r3);
    r3_init(&m->r3);
    v3_free(&m->v3);
    v3_init(&m->v3);
    m->save_dirty = 0;
    m->mouse_x = m->mouse_y = 0;
    SDL_memset(m->mouse, 0, sizeof m->mouse);
    SDL_memset(m->mouse_prev, 0, sizeof m->mouse_prev);
    kite_machine_set_model(m, 16);
    m->mode = KM_STOPPED;
    m->music[0] = 0;
    m->music_dirty = 0;
    m->error[0] = 0;
    m->error_line = 0;
    m->frame = 0;
    SDL_memset(m->btn, 0, sizeof m->btn);
    SDL_memset(m->btn_prev, 0, sizeof m->btn_prev);
    bs_canvas_clear(m->screen, m->palette[0]);
}

void kite_machine_free(kite_machine *m) {
    kvm_free(&m->vm);
    r3_free(&m->r3);
    v3_free(&m->v3);
    bs_texture_free(m->screen);
    bs_texture_free(m->sprites);
    SDL_zerop(m);
}

int kite_machine_set_sprites(kite_machine *m, const void *png, size_t len) {
    int w, h;
    unsigned char *px = bs_image_decode(png, len, &w, &h);
    if (!px) return -1;
    bs_texture_free(m->sprites);
    m->sprites = bs_texture_create(w, h, px);
    bs_image_free(px);
    return 0;
}

static void fail(kite_machine *m, const char *msg, int line, int kit) {
    SDL_strlcpy(m->error, msg, sizeof m->error);
    m->error_line = line;
    SDL_strlcpy(m->error_in, kit ? "kit" : "cart", sizeof m->error_in);
    m->mode = KM_ERROR;
}

int kite_machine_set_json(kite_machine *m, const char *global, const char *json, size_t len) {
    kv v;
    char err[128];
    if (kjson_parse(&m->vm, json, len, &v, err, sizeof err)) {
        char msg[256];
        SDL_snprintf(msg, sizeof msg, "%s: %s", global, err);
        fail(m, msg, 0, 0);
        return -1;
    }
    kvm_set_global(&m->vm, global, v);
    return 0;
}

static void runtime_error(kite_machine *m, int kit) {
    fail(m, m->vm.error, m->vm.error_line, kit);
}

int kite_machine_load(kite_machine *m, kite_lang lang, const char *src, int kit) {
    char err[200];
    int line;
    int proto = lang == KL_ASM ? kite_assemble(&m->vm, src, err, sizeof err, &line)
              : lang == KL_C   ? kite_compile_c(&m->vm, m->c_header, src, err, sizeof err, &line)
              : lang == KL_SCHEME ? kite_compile_scheme(&m->vm, src, err, sizeof err, &line)
              : lang == KL_HASKELL ? kite_compile_haskell(&m->vm, m->c_header, src, err, sizeof err, &line)
                               : kite_compile_python(&m->vm, src, err, sizeof err, &line);
    if (proto < 0) {
        fail(m, err, line, kit);
        return -1;
    }
    kvm_start_proto(&m->vm, proto);
    if (kit) {
        if (kvm_run(&m->vm, m->budget) != KVM_DONE) {
            if (m->vm.state != KVM_ERROR) kvm_error(&m->vm, "The kit must not wait for frames");
            runtime_error(m, 1);
            return -1;
        }
        return 0;
    }
    m->main_proto = proto;
    m->mode = KM_MAIN;
    return 0;
}

static int call_global(kite_machine *m, const char *name) {
    kv fn = kvm_get_global(&m->vm, name);
    if (fn.t != KT_FUNC && fn.t != KT_CLOS) return 0;
    if (kvm_call(&m->vm, fn, NULL, 0, NULL, m->budget) != 0) {
        runtime_error(m, name[0] == '_');
        return -1;
    }
    return 0;
}

void kite_machine_frame(kite_machine *m) {
    if (m->mode == KM_MAIN) {
        kvm_state st = kvm_run(&m->vm, m->budget);
        if (st == KVM_ERROR) runtime_error(m, 0);
        else if (st == KVM_DONE) m->mode = KM_CALLBACKS;
    } else if (m->mode == KM_CALLBACKS) {
        static const char *hooks[] = {"_kit_update", "update", "_kit_draw", "draw"};
        for (int i = 0; i < 4 && m->mode == KM_CALLBACKS; i++) call_global(m, hooks[i]);
    }
    SDL_memcpy(m->btn_prev, m->btn, sizeof m->btn);
    SDL_memcpy(m->mouse_prev, m->mouse, sizeof m->mouse);
    m->frame++;
    if (m->vm.heap.bytes > m->vm.heap.next_gc) kvm_gc(&m->vm);
}
