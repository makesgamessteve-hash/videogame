#include "utest.h"
#include "helpers.h"
#include "kite/machine.h"
#include "kite/ray3.h"
#include "kite/vec3.h"
#include "render/canvas.h"
#include "core/vfs.h"
#include <math.h>
#include <string.h>

static bs_texture *font32(void) {
    bs_vfs_reset();
    bs_vfs_mount(BS_SOURCE_DIR "/data/core");
    return bs_texture_load("fonts/font8x8.png");
}

#define J(s) s, strlen(s)

static const char *run32(kite_machine *m, const char *src, int frames) {
    if (kite_machine_load(m, KL_PYTHON, src, 0) != 0) return m->error;
    for (int i = 0; i < frames; i++) kite_machine_frame(m);
    return m->mode == KM_ERROR ? m->error : NULL;
}

/* A 4-cell sprite sheet: cell 0 red, 1 green, 2 blue, 3 transparent with a white dot. */
static bs_texture *sheet(void) {
    bs_texture *t = bs_texture_create(64, 16, NULL);
    unsigned cols[3] = {0xFF0000FF, 0x00FF00FF, 0x0000FFFF};
    for (int c = 0; c < 3; c++) bs_canvas_fill(t, c * 16, 0, 16, 16, cols[c]);
    bs_canvas_fill(t, 48, 0, 16, 16, 0xFFFFFFFF);
    return t;
}

UTEST(canvas, stretch_and_resize) {
    bs_texture *src = sheet(), *dst = bs_texture_create(40, 20, NULL);
    bs_canvas_stretch(dst, src, 0, 0, 16, 16, 0, 0, 32, 8, 0);
    ASSERT_EQ(0xFF0000FFu, bs_texture_get(dst, 31, 7));
    ASSERT_EQ(0u, bs_texture_get(dst, 32, 7));
    bs_canvas_stretch(dst, src, 0, 0, 32, 16, 0, 10, 4, 4, 1); /* mirrored: green comes first */
    ASSERT_EQ(0x00FF00FFu, bs_texture_get(dst, 0, 10));
    bs_canvas_stretch(dst, src, 0, 0, 16, 16, 0, -5, 4, 40, 0);  /* rows off the texture are skipped */
    bs_canvas_stretch(dst, src, 0, 0, 0, 16, 0, 0, 4, 4, 0);     /* empty source: nothing */
    bs_texture_resize(dst, 8, 4);
    ASSERT_EQ(8, dst->w);
    ASSERT_EQ(0u, bs_texture_get(dst, 0, 0));
    bs_texture_free(src);
    bs_texture_free(dst);
}

UTEST(kite32, model_palette_and_natives) {
    bs_texture *f = font32();
    kite_machine *m = SDL_malloc(sizeof *m);
    kite_machine_init(m, f, NULL);
    ASSERT_EQ(240, m->screen->w);
    ASSERT_EQ(kite_palette(m, 0), kite_palette(m, 32)); /* the KITE-16 wraps at 32 colours */
    kite_machine_set_model(m, 32);
    ASSERT_EQ(320, m->screen->w);
    ASSERT_EQ(180, m->screen->h);
    ASSERT_EQ((long)KITE32_BUDGET, m->budget);
    ASSERT_NE(kite_palette(m, 0), kite_palette(m, 32));
    size_t n;
    void *png = bs_vfs_read("carts/pixel_garden/sprites.png", &n);
    ASSERT_EQ(0, kite_machine_set_sprites(m, png, n));
    SDL_free(png);
    const char *src =
        "print(SCREEN_W, SCREEN_H, C, D, START, GORE, LANG)\n"
        "pal(63, 0x102030)\npset(0, 0, 63)\npset(300, 170, 40)\n"
        "spr(0, 10, 10, False, 2, 1)\nsspr(0, 0, 16, 16, 100, 100, 32, 32)\nsspr(0, 0, 16, 16, 140, 100, 8, 8, True)\n"
        "print(btn(C), btnp(START), mouse_x(), mouse_y(), mouse_btn(0), mouse_btnp(1), mouse_btn(5))\n"
        "save('gold', 12)\nprint(load('gold'), load('none', 'x'), load('none'))\nprint(tr('hello'), tr('nope'))\n"
        "frame()\nprint(btnp(START), mouse_btnp(0))\nframe()\nprint(btnp(START), mouse_btnp(0))\npal()\n";
    ASSERT_EQ(0, kite_machine_set_json(m, "_cart", J("{\"strings\": {\"en\": {\"hello\": \"Hello\"}, \"de\": {\"hello\": \"Hallo\"}}}")));
    ASSERT_TRUE(kite_machine_load(m, KL_PYTHON, src, 0) == 0);
    m->btn[6] = m->btn[8] = 1;
    m->mouse[0] = 1;
    m->mouse_x = 7;
    m->mouse_y = 9;
    kite_machine_frame(m);
    ASSERT_STREQ("320 180 6 7 8 True en", m->console[0]);
    ASSERT_EQ(0x102030FFu, bs_texture_get(m->screen, 0, 0));
    ASSERT_STREQ("True True 7 9 True False False", m->console[1]);
    ASSERT_STREQ("12 x None", m->console[2]);
    ASSERT_STREQ("Hello nope", m->console[3]);
    ASSERT_EQ(1, m->save_dirty);
    kite_machine_frame(m);
    ASSERT_STREQ("False False", m->console[4]); /* held, not newly pressed */
    m->btn[8] = 0;
    m->mouse[0] = 0;
    kite_machine_frame(m);
    m->btn[8] = 1;
    m->mouse[0] = 1;
    kite_machine_frame(m);
    ASSERT_EQ(KM_CALLBACKS, m->mode);          /* the program ran to its end... */
    ASSERT_EQ(0x0A0A0AFFu, kite_palette(m, 32)); /* ...where pal() brought the colours back */
    /* German texts, and English when a German one is missing */
    kite_machine_reset(m);
    ASSERT_EQ(240, m->screen->w); /* reset goes back to a KITE-16 */
    kite_machine_set_json(m, "_cart", J("{\"strings\": {\"en\": {\"a\": \"A\", \"b\": \"B\"}, \"de\": {\"a\": \"Ä\"}}}"));
    kite_machine_set_json(m, "LANG", "\"de\"", 4);
    ASSERT_TRUE(run32(m, "print(tr('a'), tr('b'))\n", 1) == NULL);
    ASSERT_STREQ("\xC3\x84 B", m->console[m->ncon - 1]); /* the console keeps older lines */
    kite_machine_reset(m);
    ASSERT_TRUE(run32(m, "print(tr('a'))\nsspr(0,0,16,16,0,0)\n", 1) == NULL); /* no strings, no sheet */
    /* argument errors */
    const char *errs[] = {"pal(1)", "save(1, 2)", "load(5)", "tr(5)", "r3_tile(5, 1)", "r3_map(5)", "r3_map([5])",
                          "r3_map([])", "v3_vert(9, 0, 0, 0)", "v3_face(0, 0, 0, 0, 1)", "mouse_x(1)"};
    for (size_t i = 0; i < sizeof errs / sizeof *errs; i++) {
        kite_machine_reset(m);
        ASSERT_TRUE(run32(m, errs[i], 1) != NULL);
    }
    kite_machine_reset(m);
    ASSERT_TRUE(run32(m, "for i in range(70):\n    v3_mesh()\n", 1) != NULL);
    kite_machine_free(m);
    SDL_free(m);
    bs_texture_free(f);
    bs_vfs_reset();
}

UTEST(kite32, raycaster) {
    kite_r3 r;
    r3_init(&r);
    bs_texture *s = bs_texture_create(64, 32, NULL), *sh = sheet();
    r3_render(&r, s, sh); /* no map yet: nothing happens */
    const char *rows[] = {"#####", "#...#", "#.D.#", "#...", "#####"};
    ASSERT_EQ(-1, r3_set_map(&r, 0, 5, rows));
    ASSERT_EQ(0, r3_set_map(&r, 5, 5, rows));
    r3_set_tile(&r, '#', 0, -1, -1, 0);
    r3_set_tile(&r, '.', -1, 1, 2, 0);
    r3_set_tile(&r, 'D', 2, 1, 2, 1);
    ASSERT_TRUE(r3_solid(&r, 0, 0));
    ASSERT_FALSE(r3_solid(&r, 1, 1));
    ASSERT_TRUE(r3_solid(&r, -1, 2));
    ASSERT_TRUE(r3_solid(&r, 2, 2));          /* closed door */
    r3_set_open(&r, 2, 2, 5);                 /* clamped to fully open */
    ASSERT_FALSE(r3_solid(&r, 2, 2));
    r3_set_open(&r, 9, 9, 1);                 /* outside: ignored */
    /* looking east from (1.5, 2.5): the open door lets the ray through to the far wall */
    ASSERT_NEAR(2.5f, r3_ray(&r, 1.5f, 2.5f, 0, 64), 1e-3f);
    r3_set_open(&r, 2, 2, 0);
    ASSERT_NEAR(1.0f, r3_ray(&r, 1.5f, 2.5f, 0, 64), 1e-3f); /* door plane in the middle of its cell */
    r3_set_open(&r, 2, 2, 0.5f);
    ASSERT_NEAR(2.5f, r3_ray(&r, 1.5f, 2.2f, 0, 64), 1e-3f); /* half open: the first half slid away */
    ASSERT_NEAR(1.0f, r3_ray(&r, 1.5f, 2.7f, 0, 64), 1e-3f);
    ASSERT_NEAR(2.0f, r3_ray(&r, 2.5f, 1.5f, 0, 1.5f) + 0.5f, 1e-3f); /* max distance */
    ASSERT_NEAR(2.5f, r3_ray(&r, 2.5f, 3.5f, 0, 64), 1e-3f);          /* row 3 is open to the east: map edge */
    ASSERT_NEAR(1.3f, r3_ray(&r, 2.5f, 1.2f, 1.5707964f, 64), 1e-3f); /* walking south into the door */
    /* render: east-facing view, wall straight ahead (red), floor (green) below, ceiling (blue) above */
    r.x = 1.5f; r.y = 1.5f; r.ang = 0;
    r3_add_sprite(&r, 2.5f, 1.5f, 3, 1, 0, 1);   /* white sprite in front of the wall */
    r3_add_sprite(&r, 3.2f, 1.5f, 0, 0.5f, 0, 2); /* a 2x2-cell sprite */
    r3_add_sprite(&r, 0.5f, 1.5f, 3, 1, 0, 1);   /* behind the camera */
    r3_render(&r, s, sh);
    ASSERT_EQ(0xFFFFFFFFu, bs_texture_get(s, 32, 16));
    ASSERT_EQ(0, r.nspr);
    for (int i = 0; i < R3_MAX_SPRITES + 3; i++) r3_add_sprite(&r, 3, 3, 0, 1, 0, i % 12); /* 0 and 9+ cells are clamped */
    ASSERT_EQ(R3_MAX_SPRITES, r.nspr);
    r.nspr = 0;
    r3_render(&r, s, sh);
    ASSERT_EQ(0xFF0000FFu, bs_texture_get(s, 32, 16));
    ASSERT_EQ(0x00FF00FFu, bs_texture_get(s, 32, 31)); /* floor */
    ASSERT_EQ(0x0000FFFFu, bs_texture_get(s, 32, 0));  /* ceiling */
    ASSERT_EQ(0xC60000FFu, bs_texture_get(s, 2, 31));  /* the corridor's side wall is a little darker */
    /* fog, flat colours, view rectangle, side walls, open sky */
    r3_set_tile(&r, '.', -1, -1, -1, 0);
    r.fog = 0x000000FF;
    r.fog_dist = 1;
    r.vx = -2; r.vy = -2; r.vw = 900; r.vh = 900;
    r.ang = 0.7f;
    r3_render(&r, s, sh);
    ASSERT_EQ(r.sky, bs_texture_get(s, 0, 0));
    ASSERT_EQ(0x000000FFu, bs_texture_get(s, 32, 16)); /* far away = all fog */
    r.vx = 70; r.vw = 10; r.vh = 10;
    r3_render(&r, s, sh);                      /* view outside the screen: nothing */
    r3_render(&r, s, NULL);
    r.vx = 0; r.vy = 0; r.vw = 64; r.vh = 32; r.fog_dist = 0;
    r.x = 3.5f; r.y = 3.5f; r.ang = 0;         /* looking out of the open edge */
    r3_render(&r, s, NULL);
    ASSERT_EQ(r.ground, bs_texture_get(s, 32, 16));
    r3_free(&r);
    bs_texture_free(s);
    bs_texture_free(sh);
}

static int cube(kite_v3 *v, int colour) {
    int m = v3_new_mesh(v);
    for (int i = 0; i < 8; i++) v3_vert(v, m, i & 1 ? 1.f : -1.f, i & 2 ? 1.f : -1.f, i & 4 ? 1.f : -1.f);
    int q[6][4] = {{0, 2, 3, 1}, {4, 5, 7, 6}, {0, 1, 5, 4}, {2, 6, 7, 3}, {0, 4, 6, 2}, {1, 3, 7, 5}};
    for (int k = 0; k < 6; k++) {
        v3_face(v, m, q[k][0], q[k][1], q[k][2], colour);
        v3_face(v, m, q[k][0], q[k][2], q[k][3], colour);
    }
    return m;
}

UTEST(kite32, vector_chip) {
    kite_v3 v;
    v3_init(&v);
    bs_texture *s = bs_texture_create(64, 48, NULL);
    unsigned pal[2] = {0x000000FF, 0xFFFFFFFF};
    int m = cube(&v, 1);
    ASSERT_EQ(-1, v3_vert(&v, 99, 0, 0, 0));
    ASSERT_EQ(-1, v3_face(&v, m, 0, 1, 99, 1));
    ASSERT_EQ(-1, v3_face(&v, 99, 0, 1, 2, 1));
    v3_camera(&v, 0, 0, -5, 0, 0, 0);
    v3_draw(&v, m, 0, 0, 0, 0.3f, 0.2f, 0.1f, 1);
    v3_draw(&v, 99, 0, 0, 0, 0, 0, 0, 1);      /* no such mesh: ignored */
    bs_canvas_clear(s, 0x112233FF);
    v3_render(&v, s, pal, 2, 0);
    unsigned c = bs_texture_get(s, 32, 24);
    ASSERT_NE(0x112233FFu, c);                 /* the cube covers the centre */
    ASSERT_EQ(0x112233FFu, bs_texture_get(s, 0, 0));
    float sx, sy, p[3] = {0, 0, 0}, behind[3] = {0, 0, -9}, off[3] = {50, 0, 0};
    ASSERT_TRUE(v3_project(&v, s, p, &sx, &sy));
    ASSERT_NEAR(32.f, sx, 0.01f);
    ASSERT_FALSE(v3_project(&v, s, behind, &sx, &sy));
    ASSERT_FALSE(v3_project(&v, s, off, &sx, &sy));
    /* the camera inside the cube: near-plane clipping; then wireframe, lines and points */
    v3_camera(&v, 0, 0, 0, 0, 0, 0);
    v3_draw(&v, m, 0.5f, 0, 0, 0, 0, 0, 1);
    v3_render(&v, s, pal, 2, 0);
    v3_camera(&v, 0, 0, -5, 0, 0, 0);
    v3_draw(&v, m, 0, 0, 0, 0, 0, 0, 1);
    float a[3] = {-3, 1, 0}, b[3] = {3, 1, -9}, d[3] = {0, -1.5f, -2};
    v3_line(&v, a, b, 0);
    v3_line(&v, b, b, 0);                      /* fully behind */
    v3_point(&v, d, 1);
    v3_point(&v, behind, 1);
    bs_canvas_clear(s, 0x112233FF);
    v3_render(&v, s, pal, 2, 1);
    ASSERT_EQ(0x112233FFu, bs_texture_get(s, 32, 24)); /* wireframe leaves the inside empty */
    for (int i = 0; i < V3_MAX_INST + 2; i++) v3_draw(&v, m, 0, 0, 0, 0, 0, 0, 1);
    for (int i = 0; i < V3_MAX_PRIMS + 2; i++) { v3_point(&v, d, 1); v3_line(&v, a, b, 1); }
    ASSERT_EQ(V3_MAX_INST, v.ninst);
    ASSERT_EQ(V3_MAX_PRIMS, v.nprim);
    v.vx = -4; v.vy = -4; v.vw = 100; v.vh = 100;
    v.light[0] = v.light[1] = v.light[2] = 0;
    v3_render(&v, s, pal, 2, 0);
    bs_texture *big = bs_texture_create(80, 60, NULL);
    v3_render(&v, big, pal, 2, 0);             /* a bigger screen gets a new z-buffer */
    /* only faces that run counter-clockwise as the viewer sees them are drawn */
    kite_v3 w;
    v3_init(&w);
    int tri = v3_new_mesh(&w);
    v3_vert(&w, tri, 0, 1, 0);
    v3_vert(&w, tri, -1, -1, 0);
    v3_vert(&w, tri, 1, -1, 0);
    v3_face(&w, tri, 0, 1, 2, 1);
    v3_camera(&w, 0, 0, -4, 0, 0, 0);
    v3_draw(&w, tri, 0, 0, 0, 0, 0, 0, 1);
    bs_canvas_clear(s, 0x000000FF);
    v3_render(&w, s, pal, 2, 0);
    ASSERT_NE(0x000000FFu, bs_texture_get(s, 32, 24));
    v3_draw(&w, tri, 0, 0, 0, 3.14159265f, 0, 0, 1);  /* turned around: its back faces us */
    bs_canvas_clear(s, 0x000000FF);
    v3_render(&w, s, pal, 2, 0);
    ASSERT_EQ(0x000000FFu, bs_texture_get(s, 32, 24));
    v3_free(&w);
    while (v3_new_mesh(&v) >= 0) {}
    ASSERT_EQ(V3_MAX_MESHES, v.nmesh);
    v3_free(&v);
    bs_texture_free(s);
    bs_texture_free(big);
}

UTEST(kite32, chips_from_a_cart) {
    bs_texture *f = font32();
    kite_machine *m = SDL_malloc(sizeof *m);
    kite_machine_init(m, f, NULL);
    kite_machine_set_model(m, 32);
    size_t n;
    void *png = bs_vfs_read("carts/pixel_garden/sprites.png", &n);
    kite_machine_set_sprites(m, png, n);
    SDL_free(png);
    const char *src =
        "r3_tile('#', 2, -1, -1)\nr3_tile('.', -1, 0, 1)\nr3_tile('D', 3, 0, 1, True)\n"
        "r3_map(['#####', '#.D.#', '#####'])\nr3_door(2, 1, 0.5)\nr3_sky(1, 5)\nr3_fog(0, 8)\n"
        "r3_cam(1.5, 1.5, 0, 0.5, 10)\nr3_sprite(3, 1.5, 4, 1, 0, 2)\nview3d(0, 0, 320, 120)\nr3_draw()\n"
        "print(round(r3_ray(1.5, 1.5, 0), 2), r3_solid(0, 0), r3_solid(1, 1))\n"
        "ship = v3_mesh()\na = v3_vert(ship, 0, 1, 0)\nb = v3_vert(ship, -1, -1, 0)\nc = v3_vert(ship, 1, -1, 0)\n"
        "v3_face(ship, a, c, b, 8)\nv3_cam(0, 0, -4, 0, 0, 0)\nv3_fov(60)\nv3_light(0, -1, 1)\nview3d(0, 120, 320, 60)\n"
        "v3_draw(ship, 0, 0, 0)\nv3_line(-1, 0, 0, 1, 0, 3, 10)\nv3_point(0, 0, 2, 7)\nv3_render()\nv3_render(True)\n"
        "print(v3_sx(0, 0, 0), v3_sy(0, 0, 0), v3_sx(0, 0, -9))\n";
    ASSERT_TRUE(run32(m, src, 1) == NULL);
    ASSERT_STREQ("1.0 True False", m->console[0]);
    ASSERT_STREQ("160 150 -1", m->console[1]);
    kite_machine_reset(m);
    ASSERT_TRUE(run32(m, "r3_draw()\nv3_render()\nr3_map(5)\n", 1) != NULL);
    ASSERT_EQ(240, m->screen->w);
    kite_machine_free(m);
    SDL_free(m);
    bs_texture_free(f);
    bs_vfs_reset();
}
