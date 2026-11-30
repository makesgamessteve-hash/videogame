#include "script/host.h"
#include "script/lcov.h"
#include "core/log.h"
#include "core/vfs.h"
#include "render/mesh.h"
#include <SDL3/SDL.h>
#include <stdlib.h>
#include <string.h>
#include "lua.h"
#include "lauxlib.h"
#include "lualib.h"

#define HOST_KEY "bs.host"
#define MESH_MT "bs.mesh"

static bs_script *host(lua_State *L) {
    lua_getfield(L, LUA_REGISTRYINDEX, HOST_KEY);
    bs_script *s = lua_touserdata(L, -1);
    lua_pop(L, 1);
    return s;
}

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

/* ---- bs.* API ---------------------------------------------------------- */
static float optf(lua_State *L, int i, float d) { return (float)luaL_optnumber(L, i, d); }

static int l_log(lua_State *L) {
    BS_INFO("%s", luaL_checkstring(L, 1));
    return 0;
}

static int l_time(lua_State *L) { lua_pushnumber(L, host(L)->time); return 1; }
static int l_frames(lua_State *L) { lua_pushinteger(L, host(L)->frames); return 1; }

static int l_mesh_gc(lua_State *L) {
    bs_mesh **m = luaL_checkudata(L, 1, MESH_MT);
    bs_mesh_free(*m);
    *m = NULL;
    return 0;
}

static int l_mesh_cube(lua_State *L) {
    float half = optf(L, 1, 0.5f);
    bs_mesh **m = lua_newuserdatauv(L, sizeof *m, 0);
    *m = bs_mesh_cube(half);
    luaL_setmetatable(L, MESH_MT);
    return 1;
}

/* bs.draw(mesh, x, y, z, yaw, pitch, scale, r, g, b) */
static int l_draw(lua_State *L) {
    bs_mesh **m = luaL_checkudata(L, 1, MESH_MT);
    bs_vec3 pos = bs_v3(optf(L, 2, 0), optf(L, 3, 0), optf(L, 4, 0));
    float yaw = optf(L, 5, 0), pitch = optf(L, 6, 0), sc = optf(L, 7, 1);
    bs_mat4 model = bs_m4_mul(bs_m4_translate(pos),
                    bs_m4_mul(bs_m4_rotate(bs_v3(0, 1, 0), yaw),
                    bs_m4_mul(bs_m4_rotate(bs_v3(1, 0, 0), pitch), bs_m4_scale(bs_v3(sc, sc, sc)))));
    bs_scene_add(host(L)->scene, *m, model, optf(L, 8, 1), optf(L, 9, 1), optf(L, 10, 1));
    return 0;
}

static int l_draw_count(lua_State *L) { lua_pushinteger(L, host(L)->scene->count); return 1; }

static int l_camera(lua_State *L) {
    bs_scene *sc = host(L)->scene;
    sc->eye = bs_v3(optf(L, 1, 0), optf(L, 2, 0), optf(L, 3, 0));
    sc->target = bs_v3(optf(L, 4, 0), optf(L, 5, 0), optf(L, 6, -1));
    sc->fov_deg = optf(L, 7, 60);
    return 0;
}

static int l_light(lua_State *L) {
    bs_scene *sc = host(L)->scene;
    sc->light_dir = bs_v3_norm(bs_v3(optf(L, 1, 0), optf(L, 2, -1), optf(L, 3, 0)));
    sc->light_color = bs_v3(optf(L, 4, 1), optf(L, 5, 1), optf(L, 6, 1));
    sc->ambient = bs_v3(optf(L, 7, 0.1f), optf(L, 8, 0.1f), optf(L, 9, 0.1f));
    return 0;
}

static int l_clear(lua_State *L) {
    host(L)->scene->clear = bs_v3(optf(L, 1, 0), optf(L, 2, 0), optf(L, 3, 0));
    return 0;
}

static const luaL_Reg bs_api[] = {
    {"log", l_log}, {"time", l_time}, {"frames", l_frames}, {"mesh_cube", l_mesh_cube},
    {"draw", l_draw}, {"draw_count", l_draw_count}, {"camera", l_camera},
    {"light", l_light}, {"clear", l_clear}, {NULL, NULL}};

/* ---- loading through the VFS ------------------------------------------ */
int bs_script_loadfile(bs_script *s, const char *vfs_path) {
    char real[1024], chunk[1100];
    size_t size = 0;
    char *src = bs_vfs_read(vfs_path, &size);
    if (!src) {
        lua_pushfstring(s->L, "file not found: %s", vfs_path);
        return -1;
    }
    bs_vfs_resolve(vfs_path, real, sizeof real);
    SDL_snprintf(chunk, sizeof chunk, "@%s", vfs_path);
    int rc = luaL_loadbuffer(s->L, src, size, chunk);
    SDL_free(src);
    if (rc != LUA_OK) return -1;
    bs_lcov_register(s->L, real);
    return 0;
}

/* package.searchers entry: require("a.b") -> scripts/a/b.lua */
static int vfs_searcher(lua_State *L) {
    char path[512];
    SDL_snprintf(path, sizeof path, "scripts/%s.lua", luaL_checkstring(L, 1));
    for (char *p = path + 8; *p; p++)
        if (*p == '.' && strcmp(p, ".lua") != 0) *p = '/';
    if (bs_script_loadfile(host(L), path) != 0) {
        lua_pushfstring(L, "\n\tno file '%s' in data", path);
        return 1;
    }
    lua_pushstring(L, path);
    return 2;
}

int bs_script_init(bs_script *s, bs_scene *scene) {
    SDL_zerop(s);
    s->scene = scene;
    s->game_ref = LUA_NOREF;
    s->L = luaL_newstate();
    lua_State *L = s->L;
    luaL_openlibs(L);
    lua_pushlightuserdata(L, s);
    lua_setfield(L, LUA_REGISTRYINDEX, HOST_KEY);
    luaL_newmetatable(L, MESH_MT);
    lua_pushcfunction(L, l_mesh_gc);
    lua_setfield(L, -2, "__gc");
    lua_pop(L, 1);
    luaL_newlib(L, bs_api);
    lua_setglobal(L, "bs");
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
