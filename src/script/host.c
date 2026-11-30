#include "script/host.h"
#include "script/lcov.h"
#include "core/log.h"
#include "core/vfs.h"
#include "render/mesh.h"
#include "render/texture.h"
#include <SDL3/SDL.h>
#include <stdlib.h>
#include <string.h>
#include "lua.h"
#include "lauxlib.h"
#include "lualib.h"

#define HOST_KEY "bs.host"

bs_script *bs_script_from(lua_State *L) {
    lua_getfield(L, LUA_REGISTRYINDEX, HOST_KEY);
    bs_script *s = lua_touserdata(L, -1);
    lua_pop(L, 1);
    return s;
}
#define host bs_script_from

static int traceback(lua_State *L) {
    luaL_traceback(L, L, lua_tostring(L, 1), 1);
    return 1;
}

/* Calls the function under nargs arguments; logs errors with traceback. */
static int pcall(bs_script *s, int nargs, int nres) {
    lua_State *L = s->L;
    int base = lua_gettop(L) - nargs;
    lua_pushcfunction(L, traceback);
    lua_insert(L, base);
    int rc = lua_pcall(L, nargs, nres, base);
    lua_remove(L, base);
    if (rc != LUA_OK) {
        BS_ERROR("lua: %s", lua_tostring(L, -1));
        lua_pop(L, 1);
        s->failed = 1;
        return -1;
    }
    return 0;
}

/* ---- loading through the VFS ------------------------------------------ */
/* Works on any thread (coroutines call require too), so it takes the lua_State explicitly. */
static int loadfile_on(lua_State *L, const char *vfs_path) {
    char real[1024], chunk[1100];
    size_t size = 0;
    char *src = bs_vfs_read(vfs_path, &size);
    if (!src) {
        lua_pushfstring(L, "file not found: %s", vfs_path);
        return -1;
    }
    bs_vfs_resolve(vfs_path, real, sizeof real);
    SDL_snprintf(chunk, sizeof chunk, "@%s", vfs_path);
    int rc = luaL_loadbuffer(L, src, size, chunk);
    SDL_free(src);
    if (rc != LUA_OK) return -1;
    bs_lcov_register(L, real);
    return 0;
}

int bs_script_loadfile(bs_script *s, const char *vfs_path) { return loadfile_on(s->L, vfs_path); }

/* package.searchers entry: require("a.b") -> scripts/a/b.lua */
static int vfs_searcher(lua_State *L) {
    char path[512];
    SDL_snprintf(path, sizeof path, "scripts/%s.lua", luaL_checkstring(L, 1));
    for (char *p = path + 8; *p; p++)
        if (*p == '.' && strcmp(p, ".lua") != 0) *p = '/';
    if (loadfile_on(L, path) != 0) {
        lua_pushfstring(L, "\n\tno file '%s' in data (%s)", path, lua_tostring(L, -1));
        return 1;
    }
    lua_pushstring(L, path);
    return 2;
}

int bs_script_init(bs_script *s, bs_scene *scene, bs_input *input, bs_mixer *mixer) {
    SDL_zerop(s);
    s->scene = scene;
    s->input = input;
    s->mixer = mixer;
    s->game_ref = s->scenario_ref = LUA_NOREF;
    s->L = luaL_newstate();
    lua_State *L = s->L;
    luaL_openlibs(L);
    lua_pushlightuserdata(L, s);
    lua_setfield(L, LUA_REGISTRYINDEX, HOST_KEY);
    bs_api_register(L);
    /* searcher 2 (after preload): data files win over anything on disk */
    lua_getglobal(L, "package");
    lua_getfield(L, -1, "searchers");
    lua_pushcfunction(L, vfs_searcher);
    for (int i = (int)luaL_len(L, -2); i >= 2; i--) {
        lua_rawgeti(L, -2, i);
        lua_rawseti(L, -3, i + 1);
    }
    lua_rawseti(L, -2, 2);
    lua_pop(L, 2);
    bs_lcov_attach(L);
    return 0;
}

void bs_script_free(bs_script *s) {
    if (s->L) lua_close(s->L);
    s->L = NULL;
    bs_texture_free(s->font);
    s->font = NULL;
}

int bs_script_run_main(bs_script *s) {
    if (bs_script_loadfile(s, "scripts/main.lua") != 0) {
        BS_ERROR("lua: %s", lua_tostring(s->L, -1));
        lua_pop(s->L, 1);
        s->failed = 1;
        return -1;
    }
    if (pcall(s, 0, 1) != 0) return -1;
    if (!lua_istable(s->L, -1)) {
        BS_ERROR("scripts/main.lua must return a table");
        lua_pop(s->L, 1);
        s->failed = 1;
        return -1;
    }
    lua_getglobal(s->L, "package");
    lua_getfield(s->L, -1, "loaded");
    lua_pushvalue(s->L, -3);
    lua_setfield(s->L, -2, "main"); /* scenarios can require("main") to reach the running game */
    lua_pop(s->L, 2);
    s->game_ref = luaL_ref(s->L, LUA_REGISTRYINDEX);
    return 0;
}

/* Push game[name] if it is a function; returns 1 if pushed. */
static int push_method(bs_script *s, const char *name) {
    if (s->game_ref == LUA_NOREF) return 0;
    lua_rawgeti(s->L, LUA_REGISTRYINDEX, s->game_ref);
    lua_getfield(s->L, -1, name);
    lua_remove(s->L, -2);
    if (lua_isfunction(s->L, -1)) return 1;
    lua_pop(s->L, 1);
    return 0;
}

int bs_script_update(bs_script *s, double dt) {
    s->time += dt;
    s->frames++;
    if (!push_method(s, "update")) return 0;
    lua_pushnumber(s->L, dt);
    return pcall(s, 1, 0);
}

int bs_script_draw(bs_script *s) {
    if (!push_method(s, "draw")) return 0;
    return pcall(s, 0, 0);
}

static int cmp_str(const void *a, const void *b) { return strcmp(*(char *const *)a, *(char *const *)b); }

int bs_script_run_tests(bs_script *s, const char *test_dir) {
    lua_State *L = s->L;
    int n = 0;
    char **files = SDL_GlobDirectory(test_dir, "test_*.lua", 0, &n);
    if (!files || n == 0) {
        BS_ERROR("no test_*.lua files in %s", test_dir);
        SDL_free(files);
        return 1;
    }
    qsort(files, (size_t)n, sizeof *files, cmp_str);
    lua_getglobal(L, "package");
    lua_pushfstring(L, "%s/?.lua", test_dir);
    lua_setfield(L, -2, "path");
    lua_pop(L, 1);
    lua_getglobal(L, "require");
    lua_pushstring(L, "runner");
    if (pcall(s, 1, 1) != 0) { SDL_free(files); return 1; }
    lua_getfield(L, -1, "run");
    lua_remove(L, -2);
    lua_createtable(L, n, 0);
    for (int i = 0; i < n; i++) {
        lua_pushfstring(L, "%s/%s", test_dir, files[i]);
        lua_rawseti(L, -2, i + 1);
    }
    SDL_free(files);
    if (pcall(s, 1, 1) != 0) return 1;
    int failures = (int)lua_tointeger(L, -1);
    lua_pop(L, 1);
    return failures;
}

static void set_path_for(lua_State *L, const char *file) {
    char dir[1024];
    SDL_strlcpy(dir, file, sizeof dir);
    char *slash = SDL_strrchr(dir, '/');
    if (slash) *slash = 0; else SDL_strlcpy(dir, ".", sizeof dir);
    lua_getglobal(L, "package");
    lua_pushfstring(L, "%s/?.lua", dir);
    lua_setfield(L, -2, "path");
    lua_pop(L, 1);
}

int bs_script_scenario_load(bs_script *s, const char *path) {
    lua_State *L = s->L;
    set_path_for(L, path);
    if (luaL_loadfile(L, path) != LUA_OK) {
        BS_ERROR("scenario: %s", lua_tostring(L, -1));
        lua_pop(L, 1);
        return -1;
    }
    if (pcall(s, 0, 1) != 0) return -1;
    if (!lua_isfunction(L, -1)) {
        BS_ERROR("scenario %s must return a function", path);
        lua_pop(L, 1);
        return -1;
    }
    s->scenario = lua_newthread(L);
    s->scenario_ref = luaL_ref(L, LUA_REGISTRYINDEX); /* keeps the thread alive */
    lua_xmove(L, s->scenario, 1);                     /* function onto the thread */
    s->scenario_wait = 0;
    return 0;
}

int bs_script_scenario_step(bs_script *s) {
    if (!s->scenario) return 0;
    if (s->scenario_wait > 0) {
        s->scenario_wait--;
        return 0;
    }
    int nres = 0;
    int rc = lua_resume(s->scenario, s->L, 0, &nres);
    if (rc == LUA_YIELD) {
        s->scenario_wait = nres > 0 ? (int)lua_tointeger(s->scenario, -1) : 0;
        lua_pop(s->scenario, nres);
        return 0;
    }
    if (rc != LUA_OK) {
        luaL_traceback(s->L, s->scenario, lua_tostring(s->scenario, -1), 0);
        BS_ERROR("scenario failed: %s", lua_tostring(s->L, -1));
        lua_pop(s->L, 1);
        s->scenario = NULL;
        return -1;
    }
    s->scenario = NULL;
    return 1;
}

int bs_script_run_tool(bs_script *s, const char *name, const char *out_dir) {
    char path[256];
    SDL_snprintf(path, sizeof path, "scripts/tools/%s.lua", name);
    if (bs_script_loadfile(s, path) != 0) {
        BS_ERROR("tool: %s", lua_tostring(s->L, -1));
        lua_pop(s->L, 1);
        return -1;
    }
    if (pcall(s, 0, 1) != 0) return -1;
    if (!lua_isfunction(s->L, -1)) {
        lua_pop(s->L, 1);
        BS_ERROR("tool %s must return a function", name);
        return -1;
    }
    lua_pushstring(s->L, out_dir);
    return pcall(s, 1, 0);
}
