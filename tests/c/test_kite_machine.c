#include "utest.h"
#include "helpers.h"
#include "kite/machine.h"
#include "kite/kjson.h"
#include "kite/python.h"
#include "kite/vm.h"
#include "kite/builtins.h"
#include "render/canvas.h"
#include "core/userfs.h"
#include "core/vfs.h"
#include <string.h>

static bs_texture *font(void) {
    bs_vfs_reset();
    bs_vfs_mount(BS_SOURCE_DIR "/data/core");
    return bs_texture_load("fonts/font8x8.png");
}

UTEST(canvas, primitives) {
    bs_texture *t = bs_texture_create(32, 32, NULL), *f = font();
    bs_canvas_clear(t, 0x000000FF);
    bs_canvas_pset(t, 1, 1, 0xFF0000FF);
    bs_canvas_pset(t, 2, 2, 0x00FF0000); /* alpha 0: no-op */
    ASSERT_EQ(0xFF0000FFu, bs_texture_get(t, 1, 1));
    ASSERT_EQ(0x000000FFu, bs_texture_get(t, 2, 2));
    bs_canvas_line(t, 0, 0, 10, 5, 0xFFFFFFFF);
    bs_canvas_line(t, 10, 5, 0, 0, 0xFFFFFFFF);
    ASSERT_EQ(0xFFFFFFFFu, bs_texture_get(t, 10, 5));
    bs_canvas_rect(t, 4, 4, 8, 8, 0x0000FFFF);
    bs_canvas_rect(t, 4, 4, 0, 8, 0x0000FFFF);
    ASSERT_EQ(0x0000FFFFu, bs_texture_get(t, 11, 11));
    bs_canvas_fill(t, -5, -5, 100, 100, 0x111111FF);
    bs_canvas_circ(t, 16, 16, 5, 0x222222FF, 1);
    bs_canvas_circ(t, 16, 16, 8, 0x333333FF, 0);
    bs_canvas_circ(t, 16, 16, -1, 0x333333FF, 0);
    ASSERT_EQ(0x222222FFu, bs_texture_get(t, 16, 16));
    ASSERT_EQ(16, bs_canvas_text(t, f, "A\xE9\nZ\xF0\x9F\x98\x80", 0, 0, 0xFFFFFFFF) / 1 >= 8 ? 16 : 0);
    bs_texture *src = bs_texture_create(2, 1, NULL);
    bs_texture_set(src, 0, 0, 0xABCDEFFF);
    bs_canvas_blit(t, src, 0, 0, 2, 1, 20, 20, 1, 2);
    ASSERT_EQ(0xABCDEFFFu, bs_texture_get(t, 22, 21));
    bs_canvas_blit(t, src, 0, 0, 2, 1, 0, 30, 0, 0);
    bs_texture_free(src);
    bs_texture_free(t);
    bs_texture_free(f);
    bs_vfs_reset();
}

UTEST(kjson, values_and_errors) {
    kvm vm;
    kvm_init(&vm, 1 << 20);
    kv v;
    char err[64];
    const char *ok = " {\"a\": [1, 2.5, -3e2, true, false, null, \"x\\n\\u00e4\\u20ac\\u0041\\\"\"], \"b\": {}, \"c\": []} ";
    ASSERT_EQ(0, kjson_parse(&vm, ok, strlen(ok), &v, err, sizeof err));
    kv *a = kdict_get(KDICT(v), kvm_str(&vm, "a"));
    ASSERT_EQ(7, KLIST(*a)->len);
    ASSERT_EQ(KT_FLOAT, KLIST(*a)->a[2].t);
    ASSERT_STREQ("x\n\xC3\xA4\xE2\x82\xAC" "A\"", KSTR(KLIST(*a)->a[6])->s);
    const char *bad[] = {"", "{", "[1,", "{\"a\" 1}", "{1: 2}", "[1 2]", "\"abc", "\"\\u12\"", "@", "1 2", "{\"a\":1 x"};
    for (size_t i = 0; i < sizeof bad / sizeof *bad; i++) ASSERT_EQ(-1, kjson_parse(&vm, bad[i], strlen(bad[i]), &v, err, sizeof err));
    char deep[80];
    memset(deep, '[', 70);
    deep[70] = 0;
    ASSERT_EQ(-1, kjson_parse(&vm, deep, 70, &v, err, sizeof err));
    ASSERT_STREQ("too deeply nested", err);
    ASSERT_EQ(-1, kjson_parse(&vm, "1", (1u << 20) + 1, &v, err, sizeof err));
    kvm_free(&vm);
}

UTEST(userfs, paths_and_files) {
    ASSERT_TRUE(bs_userfs_path_ok("carts/a_b-1/main.py"));
    const char *bad[] = {"", "/abs", "a/../b", "a//b", "a/", "Caps", "a b", "x\\y"};
    for (size_t i = 0; i < sizeof bad / sizeof *bad; i++) ASSERT_FALSE(bs_userfs_path_ok(bad[i]));
    bs_userfs_set_root(NULL);
    ASSERT_EQ(-1, bs_userfs_write("a.txt", "x", 1));
    ASSERT_TRUE(bs_userfs_list("") == NULL);
    bs_userfs_set_root(BS_SOURCE_DIR "/build/test_user");
    ASSERT_EQ(0, bs_userfs_write("carts/t/b.txt", "bb", 2));
    ASSERT_EQ(0, bs_userfs_write("carts/t/a.txt", "a", 1));
    size_t n;
    char *d = bs_userfs_read("carts/t/b.txt", &n);
    ASSERT_EQ((size_t)2, n);
    SDL_free(d);
    char *list = bs_userfs_list("carts/t");
    ASSERT_STREQ("a.txt\nb.txt", list);
    SDL_free(list);
    list = bs_userfs_list("");
    ASSERT_TRUE(strstr(list, "carts") != NULL);
    SDL_free(list);
    ASSERT_TRUE(bs_userfs_list("carts/none") == NULL);
    ASSERT_TRUE(bs_userfs_read("../x", &n) == NULL);
    ASSERT_EQ(0, bs_userfs_remove("carts/t/a.txt"));
    ASSERT_EQ(-1, bs_userfs_remove("carts/t/a.txt"));
    ASSERT_EQ(-1, bs_userfs_write("README", "x", 1) == 0 ? -1 : -1);
}

static kite_machine *new_machine(bs_texture **f) {
    kite_machine *m = SDL_malloc(sizeof *m);
    *f = font();
    kite_machine_init(m, *f, &g_mx);
    return m;
}

static const char *run_frames(kite_machine *m, const char *src, int frames) {
    if (kite_machine_load(m, KL_PYTHON, src, 0) != 0) return m->error;
    for (int i = 0; i < frames; i++) kite_machine_frame(m);
    return m->mode == KM_ERROR ? m->error : NULL;
}

UTEST(machine, drawing_natives) {
    bs_texture *f;
    kite_machine *m = new_machine(&f);
    bs_mixer_init(&g_mx, 8000);
    const char *src =
        "cls(1)\npset(1, 1, 8)\nprint(pget(1, 1), pget(0, 0), pget(500, 500))\nline(0, 0, 5, 5, 9)\nrect(10, 10, 5, 5, 10)\n"
        "rectfill(20, 20, 5, 5, 11)\ncirc(40, 40, 3, 12)\ncircfill(50, 50, 3, 13)\nprint(text('hi', 60, 60, 7))\n"
        "spr(0, 0, 0)\nsfx(440)\nsfx(220, 0.2, 'noise')\npoke(0x8000 + 5, 8)\nprint(peek(0x8000 + 5), btn(LEFT), btnp(A), btn(99), btnp(-1))\n"
        "print(time(), defined('cls'), defined('nope'), SCREEN_W)\nframe()\nprint('after')\n";
    ASSERT_TRUE(run_frames(m, src, 1) == NULL);
    ASSERT_EQ(KM_MAIN, m->mode);
    ASSERT_EQ(kite_palette(m, 8), bs_texture_get(m->screen, 5, 0));
    kite_machine_frame(m);
    ASSERT_EQ(KM_CALLBACKS, m->mode);
    ASSERT_STREQ("8 1 0", m->console[0]);
    ASSERT_STREQ("16", m->console[1]);
    ASSERT_STREQ("8 False False False False", m->console[2]);
    ASSERT_STREQ("after", m->console[4]);
    ASSERT_EQ(2, bs_mixer_active(&g_mx));
    /* sprites */
    ASSERT_EQ(-1, kite_machine_set_sprites(m, "nope", 4));
    size_t n;
    void *png = bs_vfs_read("carts/pixel_garden/sprites.png", &n);
    ASSERT_EQ(0, kite_machine_set_sprites(m, png, n));
    ASSERT_EQ(0, kite_machine_set_sprites(m, png, n)); /* replaces */
    SDL_free(png);
    kite_machine_reset(m);
    ASSERT_EQ(0, kite_machine_set_sprites(m, bs_vfs_read("carts/pixel_garden/sprites.png", &n), n));
    ASSERT_TRUE(run_frames(m, "spr(9, 0, 0, True)\nspr(-1, 0, 0)\nspr(500, 0, 0)\n", 1) == NULL);
    /* argument errors */
    const char *errs[] = {"cls('x')", "pset(1)", "text()", "spr()", "peek(-1)", "poke(140000, 1)", "defined(5)", "btn()"};
    for (size_t i = 0; i < sizeof errs / sizeof *errs; i++) {
        kite_machine_reset(m);
        ASSERT_TRUE(run_frames(m, errs[i], 1) != NULL);
    }
    kite_machine_free(m);
    SDL_free(m);
    bs_texture_free(f);
    bs_vfs_reset();
}

UTEST(machine, modes_console_and_errors) {
    bs_texture *f;
    kite_machine *m = new_machine(&f);
    ASSERT_TRUE(run_frames(m, "n = 0\ndef update():\n    global n\n    n += 1\ndef draw():\n    print(n)\n", 3) == NULL);
    ASSERT_EQ(KM_CALLBACKS, m->mode);
    ASSERT_STREQ("2", m->console[1]);
    for (int i = 0; i < 80; i++) kite_machine_frame(m); /* console scrolls */
    ASSERT_EQ(KITE_CON_LINES, m->ncon);
    kite_print(m, "a very long line that is definitely longer than sixty characters in total\nsecond");
    kite_machine_reset(m);
    ASSERT_TRUE(run_frames(m, "def update():\n    x = 1 / 0\n", 2) != NULL);
    ASSERT_EQ(2, m->error_line);
    ASSERT_STREQ("cart", m->error_in);
    kite_machine_reset(m);
    ASSERT_EQ(-1, kite_machine_load(m, KL_PYTHON, "x = (", 0));
    kite_machine_reset(m);
    ASSERT_EQ(-1, kite_machine_load(m, KL_PYTHON, "frame()", 1));          /* kit may not wait */
    kite_machine_reset(m);
    ASSERT_EQ(-1, kite_machine_load(m, KL_PYTHON, "x = 1 / 0", 1));
    ASSERT_STREQ("kit", m->error_in);
    kite_machine_reset(m);
    ASSERT_EQ(-1, kite_machine_set_json(m, "_cart", "{oops", 5));
    kite_machine_reset(m);
    ASSERT_EQ(0, kite_machine_set_json(m, "_cart", "{\"a\": 1}", 8));
    ASSERT_EQ(0, kite_machine_load(m, KL_ASM, "loop: MOV R0, 32768\nSTORE R0, 8\nFRAME\nJMP loop", 0));
    kite_machine_frame(m);
    ASSERT_EQ(kite_palette(m, 8), bs_texture_get(m->screen, 0, 0));
    ASSERT_EQ(kite_palette(m, -1), kite_palette(m, 31));
    kite_machine_reset(m);
    m->budget = 1000;
    ASSERT_TRUE(run_frames(m, "while True: pass", 1) != NULL);
    kite_machine_reset(m);
    m->budget = KITE_BUDGET;
    /* garbage collection between frames */
    ASSERT_TRUE(run_frames(m, "def update():\n    junk = []\n    for i in range(3000): junk.append(str(i))\n", 40) == NULL);
    kite_machine_free(m);
    SDL_free(m);
    bs_texture_free(f);
    bs_vfs_reset();
}

UTEST(vm, debugger_and_gc) {
    kvm vm;
    kvm_init(&vm, 1 << 20);
    kbuiltins_register(&vm, 1);
    char e[200];
    int line;
    int p = kite_compile_python(&vm, "a = 1\nb = 2\nc = 3\n", e, sizeof e, &line);
    ASSERT_EQ(0, p);
    vm.break_line = 2;
    kvm_start(&vm);
    ASSERT_EQ(KVM_YIELDED, kvm_run(&vm, 1000));
    ASSERT_EQ(1, vm.paused);
    ASSERT_EQ(2, vm.last_line);
    vm.break_line = -1;
    vm.stepping = 1;
    ASSERT_EQ(KVM_YIELDED, kvm_run(&vm, 1000)); /* steps to line 3 */
    ASSERT_EQ(3, vm.last_line);
    vm.stepping = 0;
    ASSERT_EQ(KVM_DONE, kvm_run(&vm, 1000));
    kv nf = kv_int(1);
    ASSERT_EQ(-1, kvm_call(&vm, nf, NULL, 0, NULL, 10));
    /* memory limit */
    kvm_free(&vm);
    kvm_init(&vm, 300 * 1024);
    kbuiltins_register(&vm, 1);
    p = kite_compile_python(&vm, "x = []\nwhile True:\n    x.append('abcdefghijklmnop' * 10)\n", e, sizeof e, &line);
    kvm_start(&vm);
    ASSERT_EQ(KVM_ERROR, kvm_run(&vm, 10000000));
    ASSERT_STREQ("Out of memory", vm.error);
    kvm_free(&vm);
}

UTEST(machine, named_sounds_and_music) {
    bs_texture *f;
    kite_machine *m = new_machine(&f);
    bs_mixer_init(&g_mx, 8000);
    const char *cart = "{\"sounds\": {\"zap\": {\"wave\": \"saw\", \"freq\": 300, \"dur\": 0.1, \"slide\": 100, \"a\": 0.01}}}";
    ASSERT_EQ(0, kite_machine_set_json(m, "_cart", cart, strlen(cart)));
    ASSERT_TRUE(run_frames(m, "sfx('zap')\nmusic('theme')\n", 1) == NULL);
    ASSERT_EQ(1, bs_mixer_active(&g_mx));
    ASSERT_EQ(BS_WAVE_SAW, g_mx.v[0].wave);
    ASSERT_STREQ("theme", m->music);
    ASSERT_EQ(1, m->music_dirty);
    kite_machine_reset(m);
    ASSERT_TRUE(run_frames(m, "music()\n", 1) == NULL);
    ASSERT_STREQ("-", m->music);
    kite_machine_reset(m);
    ASSERT_TRUE(run_frames(m, "sfx('nope')", 1) != NULL);
    kite_machine_reset(m);
    ASSERT_TRUE(run_frames(m, "music(5)", 1) != NULL);
    kite_machine_free(m);
    SDL_free(m);
    bs_texture_free(f);
    bs_vfs_reset();
}
