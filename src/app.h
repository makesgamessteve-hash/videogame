#ifndef BS_APP_H
#define BS_APP_H
#include "core/loop.h"
#include "core/input.h"
#include "audio/mixer.h"
#include "render/render.h"
#include "script/host.h"

typedef struct {
    int headless;
    long frames;          /* headless: number of fixed updates to run (0 = unlimited) */
    const char *data_dir; /* folder that holds core/ (default: <exe dir>/data) */
    const char *test_dir; /* run Lua tests from this folder and exit */
    const char *lua_cov;  /* write Lua coverage (lcov) to this file at exit */
    const char *scenario; /* run this scenario script alongside the game */
    const char *save_dir; /* override the save folder */
    const char *tool;     /* run data script scripts/tools/<tool>.lua and exit */
    const char *out_dir;  /* output folder for tools */
    const char *mods_dir; /* mount every folder in here over core/ (default: <data>/../mods) */
} bs_args;

typedef struct {
    bs_args args;
    bs_loop loop;
    bs_scene scene;
    bs_input input;
    bs_mixer mixer;
    bs_particles particles;
    bs_renderer renderer;
    bs_script script;
    int has_gl, is_es;
    int exit_code;
    /* WebXR: while active, frames come from the headset and render once per eye */
    int xr_active, xr_views;
    unsigned xr_fbo;
    bs_xr_view xr[2];
} bs_app;

/* Returns 0 on success, -1 on an unknown or incomplete option. */
int  bs_args_parse(int argc, char **argv, bs_args *a);
/* Sets up VFS, scripts and (if has_gl) the renderer. 0 = run, 1 = finished (tests), -1 = error */
int  bs_app_init(bs_app *app, const bs_args *args, int has_gl, int is_es);
/* One presented frame. Returns 0 to continue, 1 when done, -1 on a fatal error. */
int  bs_app_tick(bs_app *app, double real_dt, int win_w, int win_h);
/* Restart the Lua side (hot reload after editing scripts). 0 on success. */
int  bs_app_reload(bs_app *app);
/* Map window pixels to internal-resolution pixels (letterbox aware). */
void bs_app_to_internal(int win_w, int win_h, float wx, float wy, float *x, float *y);
void bs_app_shutdown(bs_app *app);
#endif
