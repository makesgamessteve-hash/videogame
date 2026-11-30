#ifndef BS_APP_H
#define BS_APP_H
#include "core/loop.h"
#include "render/render.h"
#include "script/host.h"

typedef struct {
    int headless;
    long frames;          /* headless: number of fixed updates to run (0 = unlimited) */
    const char *data_dir; /* folder that holds core/ (default: <exe dir>/data) */
    const char *test_dir; /* run Lua tests from this folder and exit */
    const char *lua_cov;  /* write Lua coverage (lcov) to this file at exit */
} bs_args;

typedef struct {
    bs_args args;
    bs_loop loop;
    bs_scene scene;
    bs_renderer renderer;
    bs_script script;
    int has_gl;
    int exit_code;
} bs_app;

/* Returns 0 on success, -1 on an unknown or incomplete option. */
int  bs_args_parse(int argc, char **argv, bs_args *a);
/* Sets up VFS, scripts and (if has_gl) the renderer. 0 = run, 1 = finished (tests), -1 = error */
int  bs_app_init(bs_app *app, const bs_args *args, int has_gl, int is_es);
/* One presented frame. Returns 0 to continue, 1 when done, -1 on a fatal script error. */
int  bs_app_tick(bs_app *app, double real_dt, int win_w, int win_h);
void bs_app_shutdown(bs_app *app);
#endif
