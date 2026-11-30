#include "utest.h"
#include "helpers.h"
#include "core/vfs.h"
#include "core/save.h"
#include "script/host.h"
#include "render/render.h"
#include "lua.h"
#include "lauxlib.h"
#include <string.h>

static bs_scene sc;
static bs_script s;

static void open_state(void) {
    bs_vfs_reset();
    bs_vfs_mount(BS_SOURCE_DIR "/data/core");
    bs_vfs_mount(FIX("a/core"));
    bs_scene_init(&sc);
    bs_input_init(&g_in);
    bs_mixer_init(&g_mx, 8000);
    bs_script_init(&s, &sc, &g_in, &g_mx);
}

static void close_state(void) {
    bs_script_free(&s);
    bs_scene_free(&sc);
    bs_vfs_reset();
}

static int run(const char *code) {
    if (luaL_dostring(s.L, code) != LUA_OK) {
        SDL_Log("%s", lua_tostring(s.L, -1));
        lua_pop(s.L, 1);
        return -1;
    }
    return 0;
}

UTEST(api, general) {
    open_state();
    ASSERT_EQ(0, run("local w, h = bs.screen_size(); assert(w == 480 and h == 270)"));
    ASSERT_EQ(0, run("assert(bs.read('file.txt'):find('only in a')); assert(bs.read('nope') == nil)"));
    ASSERT_EQ(0, run("assert(type(bs.locale()) == 'string')"));
    ASSERT_EQ(0, run("assert(bs.point_light(1,2,3, 1,1,1, 4))"));
    ASSERT_EQ(1, sc.nlights);
    ASSERT_EQ(0, run("for i = 1, 8 do bs.point_light() end; assert(not bs.point_light())"));
    ASSERT_EQ(0, run("assert(not bs.screenshot('x.png'))")); /* no renderer */
    close_state();
}

UTEST(api, textures_and_2d) {
    open_state();
    ASSERT_EQ(0, run("t = bs.texture('fonts/font8x8.png'); local w, h = bs.texture_size(t); assert(w == 128 and h == 128)"));
    ASSERT_EQ(0, run("assert(bs.texture('missing.png') == nil and bs.texture('bad.png') == nil)"));
    ASSERT_EQ(0, run("n = bs.texture_new(4, 2); bs.texture_set(n, 1, 1, 0x11223344); assert(bs.texture_get(n, 1, 1) == 0x11223344)"));
    ASSERT_EQ(0, run("assert(bs.texture_get(n, 9, 9) == 0); bs.texture_set(n, -1, 0, 1)"));
    ASSERT_EQ(-1, run("bs.texture_new(0, 5)"));
    ASSERT_EQ(0, run("bs.rect(1, 2, 3, 4, 0xff0000ff); bs.image(n, 5, 5); bs.image(n, 0, 0, 8, 8, 0, 0, 1, 1, 0xffffffff)"));
    ASSERT_EQ(0, run("assert(bs.text('Größe!', 0, 0) == 48 and bs.text_width('ab\\nabc', 2) == 48)"));
    ASSERT_EQ(0, run("assert(bs.quad_count() == 3 + 6)"));
    ASSERT_EQ(0, run("t = nil; n = nil; collectgarbage()"));
    close_state();
}

UTEST(api, font_missing) {
    bs_vfs_reset();
    bs_scene_init(&sc);
    bs_script_init(&s, &sc, &g_in, &g_mx);
    ASSERT_EQ(-1, run("bs.text('x')"));
    close_state();
}

UTEST(api, input) {
    open_state();
    ASSERT_EQ(0, run("bs.inject_key('W', true); assert(bs.key_down('W') and bs.key_pressed('W'))"));
    ASSERT_EQ(-1, run("bs.key_down('NoSuchKey')"));
    bs_input_end_step(&g_in);
    ASSERT_EQ(0, run("bs.inject_key('W', false); assert(bs.key_released('W'))"));
    ASSERT_EQ(0, run("bs.inject_mouse_button(1, true); assert(bs.mouse_down(1) and bs.mouse_pressed(1))"));
    ASSERT_EQ(0, run("bs.inject_mouse_move(3, 4); local x, y, dx, dy, w = bs.mouse(); assert(dx == 3 and dy == 4 and w == 0)"));
    ASSERT_EQ(0, run("bs.inject_pad_button('a', true); assert(bs.pad_down('a') and bs.pad_pressed('a'))"));
    ASSERT_EQ(-1, run("bs.pad_down('zzz')"));
    ASSERT_EQ(0, run("bs.inject_pad_axis('leftx', 0.9); assert(bs.pad_axis('leftx') > 0.8)"));
    ASSERT_EQ(-1, run("bs.pad_axis('zzz')"));
    ASSERT_EQ(0, run("assert(bs.last_device() == 'gamepad')"));
    ASSERT_EQ(0, run("bs.inject_touch(5, 10, 20, true); local t = bs.touches(); assert(#t == 1 and t[1].began and t[1].x == 10)"));
    bs_input_end_step(&g_in);
    ASSERT_EQ(0, run("bs.inject_touch(5, 10, 20, false); local t = bs.touches(); assert(#t == 1 and t[1].ended)"));
    bs_input_end_step(&g_in);
    ASSERT_EQ(0, run("assert(#bs.touches() == 0)"));
    ASSERT_EQ(0, run("bs.inject_text('hi'); assert(bs.text_input() == 'hi')"));
    ASSERT_EQ(0, run("bs.capture_mouse(true)"));
    ASSERT_EQ(1, s.want_capture);
    close_state();
}

UTEST(api, sound) {
    open_state();
    ASSERT_EQ(0, run("assert(bs.tone{wave='sine', freq=220, dur=0.2, vol=0.4, pan=0.5, slide=10, duty=0.3, a=0.01, d=0.02, s=0.5, r=0.1} == 0)"));
    ASSERT_EQ(0, run("bs.tone{}; assert(bs.sound_active() == 2); bs.sound_stop_all(); assert(bs.sound_active() == 0)"));
    ASSERT_EQ(-1, run("bs.tone{wave='kazoo'}"));
    ASSERT_EQ(-1, run("bs.tone(5)"));
    close_state();
}

UTEST(api, saves) {
    open_state();
    bs_save_set_dir(BS_SOURCE_DIR "/build/test_saves");
    ASSERT_EQ(0, run("assert(bs.save_write('api', 'data')); assert(bs.save_read('api') == 'data')"));
    ASSERT_EQ(0, run("assert(not bs.save_write('../x', 'd')); assert(bs.save_read('none') == nil)"));
    ASSERT_EQ(0, run("assert(bs.save_remove('api')); assert(not bs.save_remove('api'))"));
    close_state();
}

UTEST(api, scenarios) {
    open_state();
    bs_script_free(&s);
    bs_script_init(&s, &sc, &g_in, &g_mx);
    bs_vfs_reset();
    bs_vfs_mount(FIX("a/core"));
    ASSERT_EQ(0, bs_script_run_main(&s));
    ASSERT_EQ(0, bs_script_scenario_load(&s, FIX("scen/ok.lua")));
    ASSERT_EQ(0, bs_script_scenario_step(&s)); /* yields 2 */
    ASSERT_EQ(0, bs_script_scenario_step(&s));
    ASSERT_EQ(0, bs_script_scenario_step(&s));
    ASSERT_EQ(0, bs_script_scenario_step(&s)); /* yields nothing */
    ASSERT_EQ(1, bs_script_scenario_step(&s));
    ASSERT_EQ(0, bs_script_scenario_step(&s)); /* no scenario any more */
    ASSERT_EQ(0, bs_script_scenario_load(&s, FIX("scen/fail.lua")));
    ASSERT_EQ(-1, bs_script_scenario_step(&s));
    ASSERT_EQ(-1, bs_script_scenario_load(&s, FIX("scen/notfn.lua")));
    ASSERT_EQ(-1, bs_script_scenario_load(&s, FIX("scen/syntax.lua")));
    ASSERT_EQ(-1, bs_script_scenario_load(&s, FIX("scen/loaderr.lua")));
    ASSERT_EQ(-1, bs_script_scenario_load(&s, "no_slash_missing.lua"));
    close_state();
}

UTEST(api, gl_text_and_screenshot) {
    int es;
    if (!test_gl(&es)) { UTEST_SKIP("no GL"); }
    open_state();
    bs_renderer r;
    ASSERT_EQ(0, bs_render_init(&r, 64, 32, es));
    s.renderer = &r;
    ASSERT_EQ(0, run("bs.clear(0,0,0); bs.rect(0, 0, 8, 8, 0x00ff00ff); bs.text('A', 8, 0, 0xffffffff)"));
    ASSERT_EQ(0, run("img = bs.texture_new(2, 2); bs.texture_set(img, 0, 0, 0xff0000ff); bs.image(img, 16, 0, 8, 8)"));
    bs_render_frame(&r, &sc, 64, 32);
    ASSERT_EQ(3, r.last_quads);
    unsigned char px[4];
    bs_render_read_pixel(&r, 2, 29, px); /* top-left rect (GL rows start at the bottom) */
    ASSERT_EQ(255, px[1]);
    bs_render_read_pixel(&r, 17, 31, px); /* red texel of the 2x2 image */
    ASSERT_EQ(255, px[0]);
    /* change a texel after upload -> re-uploaded */
    ASSERT_EQ(0, run("bs.texture_set(img, 0, 0, 0x0000ffff); bs.image(img, 16, 0, 8, 8)"));
    bs_render_frame(&r, &sc, 64, 32);
    bs_render_read_pixel(&r, 17, 31, px);
    ASSERT_EQ(255, px[2]);
    ASSERT_EQ(0, run("assert(bs.screenshot('" BS_SOURCE_DIR "/build/shot_test.png'))"));
    ASSERT_EQ(0, run("assert(not bs.screenshot('/no/such/dir/x.png'))"));
    ASSERT_EQ(0, run("img = nil; collectgarbage()"));
    bs_render_frame(&r, &sc, 64, 32); /* empty 2D list */
    ASSERT_EQ(0, r.last_quads);
    bs_script_free(&s); /* frees the font texture while GL is alive */
    bs_render_shutdown(&r);
    bs_scene_free(&sc);
    bs_vfs_reset();
}
