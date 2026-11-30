#include "utest.h"
#include "helpers.h"
#include "core/vfs.h"
#include "script/host.h"
#include "script/lcov.h"
#include "lua.h"
#include "lauxlib.h"
#include <string.h>

static void mount(const char *dir) { bs_vfs_reset(); bs_vfs_mount(dir); }

UTEST(script, runs_main_update_draw) {
    bs_scene sc;
    bs_scene_init(&sc);
    bs_script s;
    mount(FIX("a/core"));
    bs_script_init(&s, &sc, &g_in, &g_mx);
    ASSERT_EQ(0, bs_script_run_main(&s));
    ASSERT_EQ(0, bs_script_update(&s, 0.5));
    ASSERT_EQ(0, bs_script_draw(&s));
    ASSERT_EQ(1, sc.count);
    ASSERT_EQ(1L, s.frames);
    ASSERT_EQ(0.5, s.time);
    bs_script_free(&s);
    bs_scene_free(&sc);
}

UTEST(script, missing_methods_are_fine) {
    bs_scene sc;
    bs_scene_init(&sc);
    bs_script s;
    mount(FIX("b/core"));
    bs_script_init(&s, &sc, &g_in, &g_mx);
    ASSERT_EQ(0, bs_script_update(&s, 0.1)); /* before main: no game table */
    ASSERT_EQ(0, bs_script_run_main(&s));
    ASSERT_EQ(0, bs_script_update(&s, 0.1));
    ASSERT_EQ(0, bs_script_draw(&s));
    bs_script_free(&s);
    bs_scene_free(&sc);
}

UTEST(script, errors_are_reported) {
    bs_scene sc;
    bs_scene_init(&sc);
    bs_script s;
    mount(FIX("bad/core"));
    bs_script_init(&s, &sc, &g_in, &g_mx);
    ASSERT_EQ(0, bs_script_run_main(&s));
    ASSERT_EQ(-1, bs_script_update(&s, 0.1));
    ASSERT_EQ(-1, bs_script_draw(&s));
    ASSERT_EQ(1, s.failed);
    bs_script_free(&s);

    mount(FIX("notable/core"));
    bs_script_init(&s, &sc, &g_in, &g_mx);
    ASSERT_EQ(-1, bs_script_run_main(&s));
    bs_script_free(&s);

    mount(FIX("does-not-exist"));
    bs_script_init(&s, &sc, &g_in, &g_mx);
    ASSERT_EQ(-1, bs_script_run_main(&s));
    bs_script_free(&s);
    bs_scene_free(&sc);
}

static int run(bs_script *s, const char *code) {
    if (luaL_dostring(s->L, code) != LUA_OK) {
        SDL_Log("%s", lua_tostring(s->L, -1));
        lua_pop(s->L, 1);
        return -1;
    }
    return 0;
}

UTEST(script, bs_api) {
    bs_scene sc;
    bs_scene_init(&sc);
    bs_script s;
    mount(FIX("a/core"));
    bs_script_init(&s, &sc, &g_in, &g_mx);
    s.time = 2; s.frames = 3;
    ASSERT_EQ(0, run(&s, "bs.log('hi'); assert(bs.time() == 2 and bs.frames() == 3)"));
    ASSERT_EQ(0, run(&s, "bs.camera(1,2,3, 4,5,6, 70); bs.light(0,-2,0, .5,.5,.5, .1,.2,.3); bs.clear(.1,.2,.3)"));
    ASSERT_EQ(70.0f, sc.fov_deg);
    ASSERT_EQ(3.0f, sc.eye.z);
    ASSERT_NEAR(-1.0f, sc.light_dir.y, 1e-6f);
    ASSERT_NEAR(0.2f, sc.clear.y, 1e-6f);
    ASSERT_EQ(0, run(&s, "local c = bs.mesh_cube(); bs.draw(c, {x=1, y=2, z=3, yaw=0.5, pitch=0.2, roll=0.1, sx=2, color={1,0,0,1}}); assert(bs.draw_count() == 1)"));
    ASSERT_EQ(0, run(&s, "assert(require('sub.mod').value == 42)"));
    ASSERT_EQ(-1, run(&s, "require('nope.missing')"));
    ASSERT_EQ(-1, run(&s, "bs.draw(42)"));
    bs_script_free(&s);
    bs_scene_free(&sc);
}

UTEST(script, loadfile_syntax_error) {
    bs_scene sc;
    bs_scene_init(&sc);
    bs_script s;
    mount(FIX("ltests"));
    bs_script_init(&s, &sc, &g_in, &g_mx);
    ASSERT_EQ(-1, bs_script_loadfile(&s, "test_two.lua"));
    bs_script_free(&s);
    bs_scene_free(&sc);
}

UTEST(script, test_runner) {
    bs_scene sc;
    bs_scene_init(&sc);
    bs_script s;
    mount(FIX("a/core"));
    bs_script_init(&s, &sc, &g_in, &g_mx);
    ASSERT_EQ(2, bs_script_run_tests(&s, FIX("ltests"))); /* one failing test + one broken file */
    bs_script_free(&s);
    bs_script_init(&s, &sc, &g_in, &g_mx);
    ASSERT_EQ(1, bs_script_run_tests(&s, FIX("a/core"))); /* no test files */
    bs_script_free(&s);
    bs_script_init(&s, &sc, &g_in, &g_mx);
    ASSERT_EQ(1, bs_script_run_tests(&s, FIX("mods")));   /* no runner module either */
    bs_script_free(&s);
    bs_scene_free(&sc);
}

UTEST(lcov, exact_lines) {
    bs_lcov_reset();
    bs_lcov_enable(1);
    bs_scene sc;
    bs_scene_init(&sc);
    bs_script s;
    mount(FIX("a/core"));
    bs_script_init(&s, &sc, &g_in, &g_mx);
    ASSERT_EQ(0, run(&s, "covme = require('covme')"));
    int lines, hit;
    bs_lcov_totals(&lines, &hit);
    /* lines 1,2,7,8 run on load; 3,4,6 belong to f; line 5 ('end') is not executable */
    ASSERT_EQ(7, lines);
    ASSERT_EQ(4, hit);
    ASSERT_EQ(0, run(&s, "covme.f(true)"));
    bs_lcov_totals(&lines, &hit);
    ASSERT_EQ(6, hit);
    ASSERT_EQ(0, run(&s, "covme.f(false)"));
    bs_lcov_totals(&lines, &hit);
    ASSERT_EQ(7, hit);
    /* loading the same file again in a new state merges into the same record */
    bs_script_free(&s);
    bs_script_init(&s, &sc, &g_in, &g_mx);
    ASSERT_EQ(0, run(&s, "require('covme'); require('sub.mod')"));
    bs_lcov_totals(&lines, &hit);
    ASSERT_EQ(8, lines);
    ASSERT_EQ(0, bs_lcov_write(BS_SOURCE_DIR "/build/lcov_test.info"));
    ASSERT_EQ(-1, bs_lcov_write(BS_SOURCE_DIR "/README.md/x.info"));
    size_t n;
    char *txt = SDL_LoadFile(BS_SOURCE_DIR "/build/lcov_test.info", &n);
    ASSERT_TRUE(strstr(txt, "covme.lua\nDA:1,") != NULL);
    ASSERT_TRUE(strstr(txt, "LF:7") != NULL);
    SDL_free(txt);
    bs_script_free(&s);
    bs_scene_free(&sc);
    bs_lcov_enable(0);
    ASSERT_EQ(0, bs_lcov_enabled());
    bs_lcov_reset();
    bs_lcov_register(NULL, "ignored when disabled");
}
