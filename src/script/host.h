#ifndef BS_HOST_H
#define BS_HOST_H
#include "render/scene.h"

typedef struct lua_State lua_State;
typedef struct {
    lua_State *L;
    bs_scene *scene;
    int game_ref;   /* registry ref of the table returned by scripts/main.lua */
    double time;    /* simulated seconds */
    long frames;    /* fixed updates run */
    int failed;     /* a script error happened */
} bs_script;

int  bs_script_init(bs_script *s, bs_scene *scene);   /* 0 on success */
void bs_script_free(bs_script *s);
/* Load a script file through the VFS and leave the chunk on the stack (coverage-registered). */
int  bs_script_loadfile(bs_script *s, const char *vfs_path);
int  bs_script_run_main(bs_script *s);                 /* loads scripts/main.lua */
int  bs_script_update(bs_script *s, double dt);
int  bs_script_draw(bs_script *s);
/* Runs test files (absolute paths) with the runner module found in test_dir. Returns failures. */
int  bs_script_run_tests(bs_script *s, const char *test_dir);
#endif
