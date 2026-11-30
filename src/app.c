#include "app.h"
#include "core/log.h"
#include "core/vfs.h"
#include "script/lcov.h"
#include <SDL3/SDL.h>
#include <stdlib.h>

int bs_args_parse(int argc, char **argv, bs_args *a) {
    SDL_zerop(a);
    for (int i = 1; i < argc; i++) {
        const char *o = argv[i];
        int has_val = i + 1 < argc;
        if (SDL_strcmp(o, "--headless") == 0) a->headless = 1;
        else if (SDL_strcmp(o, "--frames") == 0 && has_val) a->frames = atol(argv[++i]);
        else if (SDL_strcmp(o, "--data") == 0 && has_val) a->data_dir = argv[++i];
        else if (SDL_strcmp(o, "--test") == 0 && has_val) a->test_dir = argv[++i];
        else if (SDL_strcmp(o, "--lua-coverage") == 0 && has_val) a->lua_cov = argv[++i];
        else if (SDL_strncmp(o, "-psn_", 5) == 0) continue; /* macOS Finder launch argument */
        else {
            BS_ERROR("unknown or incomplete option: %s", o);
            return -1;
        }
    }
    return 0;
}

static void mount_data(const char *data_dir) {
    char buf[1024];
    const char *dir = data_dir;
    if (!dir) {
        SDL_snprintf(buf, sizeof buf, "%sdata", SDL_GetBasePath());
        dir = buf;
    }
    char core[1100], mods[1100];
    SDL_snprintf(core, sizeof core, "%s/core", dir);
    SDL_snprintf(mods, sizeof mods, "%s/../mods", dir);
    bs_vfs_reset();
    bs_vfs_mount(core);
    int n = bs_vfs_mount_mods(mods);
    BS_INFO("data: %s (%d mods)", dir, n);
}

int bs_app_init(bs_app *app, const bs_args *args, int has_gl, int is_es) {
    SDL_zerop(app);
    app->args = *args;
    bs_loop_init(&app->loop, 60);
    bs_scene_init(&app->scene);
    bs_lcov_enable(args->lua_cov != NULL);
    mount_data(args->data_dir);
    bs_script_init(&app->script, &app->scene);
    if (args->test_dir) {
        int failures = bs_script_run_tests(&app->script, args->test_dir);
        app->exit_code = failures ? 1 : 0;
        return 1;
    }
    if (has_gl) {
        if (bs_render_init(&app->renderer, BS_INTERNAL_W, BS_INTERNAL_H, is_es) != 0) {
            app->exit_code = 1;
            return -1;
        }
        app->has_gl = 1;
    }
    if (bs_script_run_main(&app->script) != 0) {
        app->exit_code = 1;
        return -1;
    }
    return 0;
}

int bs_app_tick(bs_app *app, double real_dt, int win_w, int win_h) {
    /* headless runs are deterministic: exactly one fixed step per tick */
    int steps = app->args.headless ? 1 : bs_loop_advance(&app->loop, real_dt);
    for (int i = 0; i < steps; i++)
        if (bs_script_update(&app->script, app->loop.step) != 0) {
            app->exit_code = 1;
            return -1;
        }
    if (bs_script_draw(&app->script) != 0) {
        app->exit_code = 1;
        return -1;
    }
    if (app->has_gl) bs_render_frame(&app->renderer, &app->scene, win_w, win_h);
    else bs_scene_clear(&app->scene);
    if (app->args.headless && app->args.frames && app->script.frames >= app->args.frames) return 1;
    return 0;
}

void bs_app_shutdown(bs_app *app) {
    bs_script_free(&app->script);
    if (app->has_gl) bs_render_shutdown(&app->renderer);
    bs_scene_free(&app->scene);
    if (app->args.lua_cov) {
        if (bs_lcov_write(app->args.lua_cov) != 0) {
            BS_ERROR("cannot write %s", app->args.lua_cov);
            app->exit_code = 1;
        }
        bs_lcov_reset();
    }
    bs_vfs_reset();
}
