#ifndef BS_HOST_H
#define BS_HOST_H
#include "render/scene.h"
#include "core/input.h"
#include "audio/mixer.h"

typedef struct lua_State lua_State;
typedef struct bs_renderer bs_renderer;

typedef struct bs_script {
    lua_State *L;
    bs_scene *scene;
    bs_input *input;
    bs_mixer *mixer;
    bs_renderer *renderer; /* may be NULL (no GL) */
    bs_texture *font;      /* loaded on first text draw */
    int game_ref;          /* registry ref of the table returned by scripts/main.lua */
    double time;           /* simulated seconds */
    long frames;           /* fixed updates run */
    int failed;            /* a script error happened */
    int want_capture;      /* scripts asked for relative mouse mode */
    int xr_active;         /* a WebXR session is running (set by the platform) */
    lua_State *scenario;   /* scenario coroutine, if any */
    int scenario_ref, scenario_wait;
} bs_script;

int  bs_script_init(bs_script *s, bs_scene *scene, bs_input *input, bs_mixer *mixer);
void bs_script_free(bs_script *s);
/* Load a script file through the VFS and leave the chunk on the stack (coverage-registered). */
int  bs_script_loadfile(bs_script *s, const char *vfs_path);
int  bs_script_run_main(bs_script *s);                 /* loads scripts/main.lua */
int  bs_script_update(bs_script *s, double dt);
int  bs_script_draw(bs_script *s);
/* Runs test files with the runner module found in test_dir. Returns failures. */
int  bs_script_run_tests(bs_script *s, const char *test_dir);
/* Scenario: a file returning a function, run as a coroutine once per frame. */
int  bs_script_scenario_load(bs_script *s, const char *path);
int  bs_script_scenario_step(bs_script *s); /* 0 running, 1 passed, -1 failed */
/* Tool mode: run scripts/tools/<name>.lua, which returns function(out_dir). 0 on success. */
int  bs_script_run_tool(bs_script *s, const char *name, const char *out_dir);
void bs_api_register(lua_State *L);
bs_script *bs_script_from(lua_State *L);
#endif
