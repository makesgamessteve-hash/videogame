#include "app.h"
#include "core/log.h"
#include "core/save.h"
#include "core/vfs.h"
#include "core/userfs.h"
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
        else if (SDL_strcmp(o, "--scenario") == 0 && has_val) a->scenario = argv[++i];
        else if (SDL_strcmp(o, "--save-dir") == 0 && has_val) a->save_dir = argv[++i];
        else if (SDL_strcmp(o, "--tool") == 0 && has_val) a->tool = argv[++i];
        else if (SDL_strcmp(o, "--out") == 0 && has_val) a->out_dir = argv[++i];
        else if (SDL_strcmp(o, "--mods") == 0 && has_val) a->mods_dir = argv[++i];
        else if (SDL_strncmp(o, "-psn_", 5) == 0) continue; /* macOS Finder launch argument */
        else {
            BS_ERROR("unknown or incomplete option: %s", o);
            return -1;
        }
    }
    return 0;
}

static void mount_data(const char *data_dir, const char *mods_dir) {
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
    int n = bs_vfs_mount_mods(mods_dir ? mods_dir : mods);
    BS_INFO("data: %s (%d mods)", dir, n);
}

static void set_save_dir(const char *override) {
    char dir[1100], user[1100];
    if (override) {
        bs_save_set_dir(override);
        SDL_snprintf(user, sizeof user, "%s/user", override);
    } else {
        char *pref = SDL_GetPrefPath("bytestorm", "bytestorm");
        SDL_snprintf(dir, sizeof dir, "%ssaves", pref ? pref : "./");
        SDL_snprintf(user, sizeof user, "%suser", pref ? pref : "./");
        bs_save_set_dir(dir);
        SDL_free(pref);
    }
    bs_userfs_set_root(user);
}

static int start_scripts(bs_app *app) {
    bs_script_init(&app->script, &app->scene, &app->input, &app->mixer);
    app->script.renderer = app->has_gl ? &app->renderer : NULL;
    if (bs_script_run_main(&app->script) != 0) return -1;
    if (app->args.scenario && bs_script_scenario_load(&app->script, app->args.scenario) != 0) return -1;
    return 0;
}

int bs_app_init(bs_app *app, const bs_args *args, int has_gl, int is_es) {
    SDL_zerop(app);
    app->args = *args;
    bs_loop_init(&app->loop, 60);
    bs_scene_init(&app->scene);
    bs_input_init(&app->input);
    bs_mixer_init(&app->mixer, 48000);
    bs_particles_init(&app->particles, 12345);
    app->scene.particles = &app->particles;
    bs_lcov_enable(args->lua_cov != NULL);
    mount_data(args->data_dir, args->mods_dir);
    set_save_dir(args->save_dir);
    if (args->test_dir) {
        bs_script_init(&app->script, &app->scene, &app->input, &app->mixer);
        int failures = bs_script_run_tests(&app->script, args->test_dir);
        app->exit_code = failures ? 1 : 0;
        return 1;
    }
    if (args->tool) {
        bs_script_init(&app->script, &app->scene, &app->input, &app->mixer);
        app->exit_code = bs_script_run_tool(&app->script, args->tool, args->out_dir ? args->out_dir : ".") ? 1 : 0;
        return 1;
    }
    if (has_gl) {
        if (bs_render_init(&app->renderer, BS_INTERNAL_W, BS_INTERNAL_H, is_es) != 0) {
            app->exit_code = 1;
            return -1;
        }
        app->has_gl = 1;
        app->is_es = is_es;
    }
    if (start_scripts(app) != 0) {
        app->exit_code = 1;
        return -1;
    }
    return 0;
}

int bs_app_reload(bs_app *app) {
    bs_script_free(&app->script);
    bs_mixer_stop_all(&app->mixer);
    bs_scene_clear(&app->scene);
    app->args.scenario = NULL;
    int rc = start_scripts(app);
    BS_INFO("reloaded scripts: %s", rc == 0 ? "ok" : "failed");
    return rc;
}

void bs_app_to_internal(int win_w, int win_h, float wx, float wy, float *x, float *y) {
    int lb[4];
    bs_letterbox(win_w, win_h, BS_INTERNAL_W, BS_INTERNAL_H, lb);
    *x = (wx - (float)lb[0]) * BS_INTERNAL_W / (float)(lb[2] ? lb[2] : 1);
    *y = (wy - (float)lb[1]) * BS_INTERNAL_H / (float)(lb[3] ? lb[3] : 1);
}

static int fail(bs_app *app) {
    app->exit_code = 1;
    return -1;
}

int bs_app_tick(bs_app *app, double real_dt, int win_w, int win_h) {
    int sc = bs_script_scenario_step(&app->script);
    if (sc < 0) return fail(app);
    if (sc > 0) {
        BS_INFO("scenario passed after %ld frames", app->script.frames);
        return 1;
    }
    /* headless runs are deterministic: exactly one fixed step per tick */
    int steps = app->args.headless ? 1 : bs_loop_advance(&app->loop, real_dt);
    for (int i = 0; i < steps; i++) {
        if (bs_script_update(&app->script, app->loop.step) != 0) return fail(app);
        bs_particles_update(&app->particles, (float)app->loop.step);
        bs_input_end_step(&app->input);
    }
    app->scene.time = (float)app->script.time;
    if (bs_script_draw(&app->script) != 0) return fail(app);
    if (app->has_gl && app->xr_active) bs_render_frame_xr(&app->renderer, &app->scene, app->xr_fbo, app->xr, app->xr_views);
    else if (app->has_gl) bs_render_frame(&app->renderer, &app->scene, win_w, win_h);
    else bs_scene_clear(&app->scene);
    if (app->args.headless && app->args.frames && app->script.frames >= app->args.frames) {
        if (app->script.scenario) {
            BS_ERROR("scenario timed out after %ld frames", app->args.frames);
            return fail(app);
        }
        return 1;
    }
    return 0;
}

void bs_app_shutdown(bs_app *app) {
    bs_script_free(&app->script);
    bs_mixer_free(&app->mixer); /* the audio device is already closed */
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
