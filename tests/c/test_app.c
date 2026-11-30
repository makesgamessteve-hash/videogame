#include "utest.h"
#include "helpers.h"
#include "app.h"
#include "core/vfs.h"

UTEST(app, args) {
    bs_args a;
    char *ok[] = {"bs", "--headless", "--frames", "10", "--data", "d", "--test", "t", "--lua-coverage", "c", "--mods", "m", "-psn_0_1"};
    ASSERT_EQ(0, bs_args_parse(13, ok, &a));
    ASSERT_STREQ("m", a.mods_dir);
    ASSERT_EQ(1, a.headless);
    ASSERT_EQ(10L, a.frames);
    ASSERT_STREQ("d", a.data_dir);
    ASSERT_STREQ("t", a.test_dir);
    ASSERT_STREQ("c", a.lua_cov);
    char *bad[] = {"bs", "--wat"};
    ASSERT_EQ(-1, bs_args_parse(2, bad, &a));
    char *incomplete[] = {"bs", "--frames"};
    ASSERT_EQ(-1, bs_args_parse(2, incomplete, &a));
}

UTEST(app, headless_without_gl) {
    bs_args a = {0};
    a.headless = 1;
    a.frames = 3;
    a.data_dir = FIX("a");
    bs_app app;
    ASSERT_EQ(0, bs_app_init(&app, &a, 0, 0));
    ASSERT_EQ(0, bs_app_tick(&app, 99.0, 1, 1));
    ASSERT_EQ(0, bs_app_tick(&app, 99.0, 1, 1));
    ASSERT_EQ(1, bs_app_tick(&app, 99.0, 1, 1));
    ASSERT_EQ(3L, app.script.frames);
    bs_app_shutdown(&app);
    ASSERT_EQ(0, app.exit_code);
}

UTEST(app, realtime_steps) {
    bs_args a = {0};
    a.data_dir = FIX("a");
    bs_app app;
    ASSERT_EQ(0, bs_app_init(&app, &a, 0, 0));
    ASSERT_EQ(0, bs_app_tick(&app, 0.5, 1, 1));
    ASSERT_EQ(5L, app.script.frames); /* clamped by the spiral-of-death guard */
    bs_app_shutdown(&app);
}

UTEST(app, script_failures) {
    bs_args a = {0};
    a.data_dir = FIX("bad");
    bs_app app;
    ASSERT_EQ(0, bs_app_init(&app, &a, 0, 0));
    ASSERT_EQ(-1, bs_app_tick(&app, 1.0 / 60, 1, 1));
    bs_app_shutdown(&app);
    ASSERT_EQ(1, app.exit_code);

    a.data_dir = FIX("notable");
    ASSERT_EQ(-1, bs_app_init(&app, &a, 0, 0));
    bs_app_shutdown(&app);

    /* draw errors are fatal too */
    a.data_dir = FIX("bad");
    ASSERT_EQ(0, bs_app_init(&app, &a, 0, 0));
    ASSERT_EQ(-1, bs_app_tick(&app, 0, 1, 1));
    bs_app_shutdown(&app);
}

UTEST(app, test_mode_and_coverage_file) {
    bs_args a = {0};
    a.data_dir = FIX("a");
    a.test_dir = FIX("ltests");
    a.lua_cov = BS_SOURCE_DIR "/build/app_cov.info";
    bs_app app;
    ASSERT_EQ(1, bs_app_init(&app, &a, 0, 0));
    ASSERT_EQ(1, app.exit_code);
    bs_app_shutdown(&app);
    a.lua_cov = BS_SOURCE_DIR "/README.md/x.info";
    a.test_dir = NULL;
    ASSERT_EQ(0, bs_app_init(&app, &a, 0, 0));
    bs_app_shutdown(&app);
    ASSERT_EQ(1, app.exit_code);
}

UTEST(app, default_data_dir) {
    bs_args a = {0};
    bs_app app;
    ASSERT_EQ(0, bs_app_init(&app, &a, 0, 0)); /* data/ is copied beside the binaries */
    bs_app_shutdown(&app);
}

UTEST(app, with_gl) {
    int es;
    if (!test_gl(&es)) { UTEST_SKIP("no GL"); }
    bs_args a = {0};
    a.data_dir = BS_SOURCE_DIR "/data";
    a.headless = 1;
    a.frames = 2;
    bs_app app;
    ASSERT_EQ(0, bs_app_init(&app, &a, 1, es));
    ASSERT_EQ(0, bs_app_tick(&app, 0, 64, 64));
    ASSERT_GT(app.renderer.last_draws, 10); /* the bedroom boxes */
    ASSERT_EQ(1, bs_app_tick(&app, 0, 64, 64));
    bs_app_shutdown(&app);

    a.data_dir = FIX("a"); /* no shaders there */
    ASSERT_EQ(-1, bs_app_init(&app, &a, 1, es));
    bs_app_shutdown(&app);
}

UTEST(app, scenario_and_reload) {
    bs_args a = {0};
    a.data_dir = FIX("a");
    a.headless = 1;
    a.scenario = FIX("scen/ok.lua");
    bs_app app;
    ASSERT_EQ(0, bs_app_init(&app, &a, 0, 0));
    int rc = 0, ticks = 0;
    while (rc == 0 && ticks < 20) { rc = bs_app_tick(&app, 0, 1, 1); ticks++; }
    ASSERT_EQ(1, rc);
    ASSERT_EQ(0, bs_app_reload(&app));
    bs_app_shutdown(&app);

    a.scenario = FIX("scen/fail.lua");
    ASSERT_EQ(0, bs_app_init(&app, &a, 0, 0));
    ASSERT_EQ(-1, bs_app_tick(&app, 0, 1, 1));
    bs_app_shutdown(&app);

    a.scenario = FIX("scen/forever.lua");
    a.frames = 3;
    ASSERT_EQ(0, bs_app_init(&app, &a, 0, 0));
    rc = 0;
    while (rc == 0) rc = bs_app_tick(&app, 0, 1, 1);
    ASSERT_EQ(-1, rc); /* timed out */
    bs_app_shutdown(&app);

    a.scenario = FIX("scen/notfn.lua");
    ASSERT_EQ(-1, bs_app_init(&app, &a, 0, 0));
    bs_app_shutdown(&app);

    a.scenario = NULL;
    a.data_dir = FIX("notable");
    ASSERT_EQ(-1, bs_app_init(&app, &a, 0, 0));
    ASSERT_EQ(-1, bs_app_reload(&app));
    bs_app_shutdown(&app);
}

UTEST(app, to_internal_and_save_dir) {
    float x, y;
    bs_app_to_internal(960, 540, 480, 270, &x, &y);
    ASSERT_NEAR(240.0f, x, 1e-4f);
    ASSERT_NEAR(135.0f, y, 1e-4f);
    bs_app_to_internal(960, 740, 0, 50, &x, &y); /* letterbox bar above the image */
    ASSERT_LT(y, 0.0f);
    bs_app_to_internal(0, 0, 0, 0, &x, &y);
    bs_args a = {0};
    a.data_dir = FIX("a");
    a.save_dir = BS_SOURCE_DIR "/build/test_saves2";
    bs_app app;
    ASSERT_EQ(0, bs_app_init(&app, &a, 0, 0));
    bs_app_shutdown(&app);
}

UTEST(app, tool_mode) {
    bs_args a = {0};
    char *argv[] = {"bs", "--tool", "ok", "--out", BS_SOURCE_DIR "/build"};
    ASSERT_EQ(0, bs_args_parse(5, argv, &a));
    a.data_dir = FIX("a");
    bs_app app;
    ASSERT_EQ(1, bs_app_init(&app, &a, 0, 0));
    ASSERT_EQ(0, app.exit_code);
    bs_app_shutdown(&app);
    a.tool = "runerr";
    a.out_dir = NULL;
    ASSERT_EQ(1, bs_app_init(&app, &a, 0, 0));
    ASSERT_EQ(1, app.exit_code);
    bs_app_shutdown(&app);
}
