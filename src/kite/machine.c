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

/* KITE-16 palette: 16 base colours + 16 extras (bright/dark variants). */
static const unsigned default_palette[32] = {
    0x000000FF, 0x1D2B53FF, 0x7E2553FF, 0x008751FF, 0xAB5236FF, 0x5F574FFF, 0xC2C3C7FF, 0xFFF1E8FF,
    0xFF004DFF, 0xFFA300FF, 0xFFEC27FF, 0x00E436FF, 0x29ADFFFF, 0x83769CFF, 0xFF77A8FF, 0xFFCCAAFF,
    0x291814FF, 0x111D35FF, 0x422136FF, 0x125359FF, 0x742F29FF, 0x49333BFF, 0xA28879FF, 0xF3EF7DFF,
    0xBE1250FF, 0xFF6C24FF, 0xA8E72EFF, 0x00B543FF, 0x065AB5FF, 0x754665FF, 0xFF6E59FF, 0xFF9D81FF};

#define M(vm) ((kite_machine *)(ud))

unsigned kite_palette(const kite_machine *m, int i) { return m->palette[((i % 32) + 32) % 32]; }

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
    if (addr >= KITE_VRAM && addr < KITE_VRAM + KITE_W * KITE_H) {
        int i = addr - KITE_VRAM;
        bs_texture_set(m->screen, i % KITE_W, i / KITE_W, kite_palette(m, (int)v));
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

static int k_spr(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    ARGS(3, 4, "spr"); N(0, 0, id); N(1, 0, x); N(2, 0, y);
    kite_machine *m = M(vm);
    if (!m->sprites) return 0;
    int cols = m->sprites->w / 16, i = (int)id;
    if (i < 0 || cols == 0) return 0;
    bs_canvas_blit(m->screen, m->sprites, i % cols * 16, i / cols * 16, 16, 16, (int)floor(x), (int)floor(y),
                   n > 3 && kv_truthy(a[3]), 1);
    return 0;
}

static int k_btn(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    ARGS(1, 1, "btn"); N(0, 0, b);
    int i = (int)b;
    *ret = kv_bool(i >= 0 && i < 8 && M(vm)->btn[i]);
    return 0;
}

static int k_btnp(kvm *vm, kv *a, int n, kv *ret, void *ud) {
    ARGS(1, 1, "btnp"); N(0, 0, b);
    int i = (int)b;
    *ret = kv_bool(i >= 0 && i < 8 && M(vm)->btn[i] && !M(vm)->btn_prev[i]);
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

static void register_natives(kite_machine *m) {
    static const struct { const char *n; knative_fn f; } list[] = {
        {"cls", k_cls}, {"pset", k_pset}, {"pget", k_pget}, {"line", k_line}, {"rect", k_rect},
        {"rectfill", k_rectfill}, {"circ", k_circ}, {"circfill", k_circfill}, {"text", k_text}, {"spr", k_spr},
        {"btn", k_btn}, {"btnp", k_btnp}, {"sfx", k_sfx}, {"music", k_music}, {"frame", k_frame}, {"time", k_time},
        {"peek", k_peek}, {"poke", k_poke}, {"defined", k_defined}};
    for (size_t i = 0; i < SDL_arraysize(list); i++) kvm_native(&m->vm, list[i].n, list[i].f, m);
    static const char *names[] = {"LEFT", "RIGHT", "UP", "DOWN", "A", "B"};
    for (int i = 0; i < 6; i++) kvm_set_global(&m->vm, names[i], kv_int(i));
    kvm_set_global(&m->vm, "SCREEN_W", kv_int(KITE_W));
    kvm_set_global(&m->vm, "SCREEN_H", kv_int(KITE_H));
}

void kite_machine_init(kite_machine *m, const bs_texture *font, bs_mixer *mixer) {
    SDL_zerop(m);
    m->font = font;
    m->mixer = mixer;
    m->screen = bs_texture_create(KITE_W, KITE_H, NULL);
    SDL_memcpy(m->palette, default_palette, sizeof default_palette);
    m->budget = KITE_BUDGET;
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
    m->frame++;
    if (m->vm.heap.bytes > m->vm.heap.next_gc) kvm_gc(&m->vm);
}
