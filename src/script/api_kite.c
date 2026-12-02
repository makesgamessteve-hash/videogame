/* Lua side of the KITE-16: machines, canvas drawing on textures, the player's files. */
#include "script/host.h"
#include "kite/machine.h"
#include "kite/asm.h"
#include "render/canvas.h"
#include "core/userfs.h"
#include "core/vfs.h"
#include <SDL3/SDL.h>
#ifdef __EMSCRIPTEN__
extern int bs_web_download(const char *path); /* web/share.js */
#endif
#include "lua.h"
#include "lauxlib.h"

#define MACHINE_MT "bs.kite"
#define TEX_MT "bs.texture"

void bs_push_texture(lua_State *L, bs_texture *t, int owned);
bs_texture *bs_check_texture(lua_State *L, int i);

static bs_texture *font(lua_State *L) {
    bs_script *s = bs_script_from(L);
    if (!s->font) s->font = bs_texture_load("fonts/font8x8.png");
    if (!s->font) luaL_error(L, "font missing: fonts/font8x8.png");
    return s->font;
}

static unsigned col(lua_State *L, int i) { return (unsigned)luaL_optinteger(L, i, 0xFFFFFFFF); }
static int ci(lua_State *L, int i) { return (int)luaL_checknumber(L, i); }

/* ---- canvas methods on textures ---- */
static int c_clear(lua_State *L) { bs_canvas_clear(bs_check_texture(L, 1), col(L, 2)); return 0; }
static int c_pset(lua_State *L) { bs_canvas_pset(bs_check_texture(L, 1), ci(L, 2), ci(L, 3), col(L, 4)); return 0; }
static int c_line(lua_State *L) { bs_canvas_line(bs_check_texture(L, 1), ci(L, 2), ci(L, 3), ci(L, 4), ci(L, 5), col(L, 6)); return 0; }
static int c_rect(lua_State *L) { bs_canvas_rect(bs_check_texture(L, 1), ci(L, 2), ci(L, 3), ci(L, 4), ci(L, 5), col(L, 6)); return 0; }
static int c_fill(lua_State *L) { bs_canvas_fill(bs_check_texture(L, 1), ci(L, 2), ci(L, 3), ci(L, 4), ci(L, 5), col(L, 6)); return 0; }
static int c_circ(lua_State *L) {
    bs_canvas_circ(bs_check_texture(L, 1), ci(L, 2), ci(L, 3), ci(L, 4), col(L, 5), lua_toboolean(L, 6));
    return 0;
}
static int c_text(lua_State *L) {
    lua_pushinteger(L, bs_canvas_text(bs_check_texture(L, 1), font(L), luaL_checkstring(L, 2), ci(L, 3), ci(L, 4), col(L, 5)));
    return 1;
}
static int c_stretch(lua_State *L) {
    bs_canvas_stretch(bs_check_texture(L, 1), bs_check_texture(L, 2), ci(L, 3), ci(L, 4), ci(L, 5), ci(L, 6), ci(L, 7), ci(L, 8),
                      ci(L, 9), ci(L, 10), lua_toboolean(L, 11));
    return 0;
}
static int c_blit(lua_State *L) {
    bs_canvas_blit(bs_check_texture(L, 1), bs_check_texture(L, 2), ci(L, 3), ci(L, 4), ci(L, 5), ci(L, 6), ci(L, 7), ci(L, 8),
                   lua_toboolean(L, 9), (int)luaL_optinteger(L, 10, 1));
    return 0;
}

/* ---- machines ---- */
typedef struct { kite_machine m; } machine_ud;
static kite_machine *check_m(lua_State *L) { return &((machine_ud *)luaL_checkudata(L, 1, MACHINE_MT))->m; }

static int m_gc(lua_State *L) {
    machine_ud *u = luaL_checkudata(L, 1, MACHINE_MT);
    if (u->m.screen) kite_machine_free(&u->m);
    return 0;
}

static int l_kite_new(lua_State *L) {
    machine_ud *u = lua_newuserdatauv(L, sizeof *u, 1);
    kite_machine_init(&u->m, font(L), bs_script_from(L)->mixer);
    luaL_setmetatable(L, MACHINE_MT);
    bs_push_texture(L, u->m.screen, 0); /* keep one borrowed screen handle with the machine */
    lua_setiuservalue(L, -2, 1);
    return 1;
}

static int m_reset(lua_State *L) { kite_machine_reset(check_m(L)); return 0; }

static int m_sprites(lua_State *L) {
    size_t n;
    const char *png = luaL_checklstring(L, 2, &n);
    lua_pushboolean(L, kite_machine_set_sprites(check_m(L), png, n) == 0);
    return 1;
}

static int m_json(lua_State *L) {
    size_t n;
    const char *json = luaL_checklstring(L, 3, &n);
    lua_pushboolean(L, kite_machine_set_json(check_m(L), luaL_checkstring(L, 2), json, n) == 0);
    return 1;
}

static int m_load(lua_State *L) {
    static const char *langs[] = {"python", "asm", "c", "scheme", "haskell", NULL};
    kite_machine *m = check_m(L);
    int lang = luaL_checkoption(L, 2, "python", langs);
    char *header = lang == KL_C ? bs_vfs_read("kite/kite.h", NULL) : lang == KL_HASKELL ? bs_vfs_read("kite/Prelude.hs", NULL) : NULL;
    m->c_header = header;
    lua_pushboolean(L, kite_machine_load(m, (kite_lang)lang, luaL_checkstring(L, 3), lua_toboolean(L, 4)) == 0);
    m->c_header = NULL;
    SDL_free(header);
    return 1;
}

/* m:frame({left, right, up, down, a, b, c, d, start}) */
static int m_frame(lua_State *L) {
    kite_machine *m = check_m(L);
    if (lua_istable(L, 2))
        for (int i = 0; i < KITE_BUTTONS; i++) {
            lua_rawgeti(L, 2, i + 1);
            m->btn[i] = (unsigned char)lua_toboolean(L, -1);
            lua_pop(L, 1);
        }
    kite_machine_frame(m);
    return 0;
}

/* m:model(16 or 32): right after m:reset(). */
static int m_model(lua_State *L) {
    kite_machine *m = check_m(L);
    kite_machine_set_model(m, (int)luaL_checkinteger(L, 2));
    lua_pushinteger(L, m->w);
    lua_pushinteger(L, m->h);
    return 2;
}

/* m:mouse(x, y, left, right) in KITE screen pixels. */
static int m_mouse(lua_State *L) {
    kite_machine *m = check_m(L);
    m->mouse_x = (int)luaL_checknumber(L, 2);
    m->mouse_y = (int)luaL_checknumber(L, 3);
    m->mouse[0] = (unsigned char)lua_toboolean(L, 4);
    m->mouse[1] = (unsigned char)lua_toboolean(L, 5);
    return 0;
}

/* m:save_dirty(): true once after the cart called save(). */
static int m_save_dirty(lua_State *L) {
    kite_machine *m = check_m(L);
    lua_pushboolean(L, m->save_dirty);
    m->save_dirty = 0;
    return 1;
}

static int m_screen(lua_State *L) {
    check_m(L);
    lua_getiuservalue(L, 1, 1);
    return 1;
}

static int m_status(lua_State *L) {
    static const char *modes[] = {"stopped", "running", "running", "error"};
    kite_machine *m = check_m(L);
    lua_pushstring(L, modes[m->mode]);
    if (m->mode != KM_ERROR) return 1;
    lua_pushstring(L, m->error);
    lua_pushinteger(L, m->error_line);
    lua_pushstring(L, m->error_in);
    return 4;
}

static int m_console(lua_State *L) {
    kite_machine *m = check_m(L);
    lua_createtable(L, m->ncon, 0);
    for (int i = 0; i < m->ncon; i++) {
        lua_pushstring(L, m->console[i]);
        lua_rawseti(L, -2, i + 1);
    }
    return 1;
}

static int m_print(lua_State *L) { kite_print(check_m(L), luaL_checkstring(L, 2)); return 0; }

static int m_disasm(lua_State *L) {
    kite_machine *m = check_m(L);
    if (m->vm.nprotos == 0) return 0;
    luaL_Buffer b;
    luaL_buffinit(L, &b);
    for (int i = m->main_proto; i < m->vm.nprotos; i++) {
        char *t = kite_disassemble(&m->vm, i);
        luaL_addstring(&b, t);
        luaL_addstring(&b, "\n");
        SDL_free(t);
    }
    luaL_pushresult(&b);
    return 1;
}

static void push_kv(lua_State *L, kv v, int depth) {
    switch (v.t) {
    case KT_BOOL: lua_pushboolean(L, (int)v.u.i); break;
    case KT_INT: lua_pushinteger(L, v.u.i); break;
    case KT_FLOAT: lua_pushnumber(L, v.u.f); break;
    case KT_STR: lua_pushlstring(L, KSTR(v)->s, (size_t)KSTR(v)->len); break;
    case KT_LIST:
        if (depth > 8) { lua_pushnil(L); break; }
        lua_createtable(L, KLIST(v)->len, 0);
        if (KLIST(v)->len == 0) luaL_setmetatable(L, "json.array"); /* so an empty list saves as [] */
        for (int i = 0; i < KLIST(v)->len; i++) {
            push_kv(L, KLIST(v)->a[i], depth + 1);
            lua_rawseti(L, -2, i + 1);
        }
        break;
    case KT_PAIR: { /* a Scheme list becomes a Lua array (an improper tail is left out) */
        if (depth > 8) { lua_pushnil(L); break; }
        lua_newtable(L);
        int i = 0;
        for (kv p = v; p.t == KT_PAIR && i < 100000; p = KPAIR(p)->cdr) {
            push_kv(L, KPAIR(p)->car, depth + 1);
            lua_rawseti(L, -2, ++i);
        }
        break;
    }
    case KT_DICT: case KT_OBJ: {
        if (depth > 8) { lua_pushnil(L); break; }
        kdict *d = KDICT(v);
        lua_createtable(L, 0, d->count);
        for (int i = 0; i < d->cap; i++) {
            kv k = d->keys[i];
            if (k.t != KT_STR && k.t != KT_INT) continue;
            push_kv(L, k, depth + 1);
            push_kv(L, d->vals[i], depth + 1);
            lua_rawset(L, -3);
        }
        break;
    }
    default: lua_pushnil(L); break;
    }
}

/* Read a global of the running program as a Lua value (lists/dicts/objects become tables). */
static int m_global(lua_State *L) {
    kite_machine *m = check_m(L);
    push_kv(L, kvm_get_global(&m->vm, luaL_checkstring(L, 2)), 0);
    return 1;
}

/* The song the cart asked for since the last call: name, "-" for stop, or nil. */
static int m_music(lua_State *L) {
    kite_machine *m = check_m(L);
    if (!m->music_dirty) return 0;
    m->music_dirty = 0;
    lua_pushstring(L, m->music);
    return 1;
}

/* Set a global number (or nil) in the running program, e.g. analog input from the 3D view. */
static int m_set_global(lua_State *L) {
    kite_machine *m = check_m(L);
    const char *name = luaL_checkstring(L, 2);
    if (lua_isnoneornil(L, 3)) kdict_del(KDICT(m->vm.globals), kvm_str(&m->vm, name));
    else kvm_set_global(&m->vm, name, lua_isinteger(L, 3) ? kv_int(lua_tointeger(L, 3)) : kv_float(luaL_checknumber(L, 3)));
    return 0;
}

/* Read one word of the program's RAM (what LOAD and peek see), e.g. an assembler game's tables. */
static int m_peek(lua_State *L) {
    kite_machine *m = check_m(L);
    lua_Integer addr = luaL_checkinteger(L, 2);
    luaL_argcheck(L, addr >= 0 && addr < KITE_RAM, 2, "no such memory address");
    lua_pushinteger(L, (lua_Integer)m->vm.ram[addr]);
    return 1;
}

static int m_budget(lua_State *L) { check_m(L)->budget = (long)luaL_checkinteger(L, 2); return 0; }
static int m_frames(lua_State *L) { lua_pushinteger(L, check_m(L)->frame); return 1; }

/* ---- the player's files ---- */
static int l_user_write(lua_State *L) {
    size_t n;
    const char *d = luaL_checklstring(L, 2, &n);
    lua_pushboolean(L, bs_userfs_write(luaL_checkstring(L, 1), d, n) == 0);
    return 1;
}

static int push_owned(lua_State *L, char *s, size_t n) {
    if (!s) return 0;
    lua_pushlstring(L, s, n);
    SDL_free(s);
    return 1;
}

static int l_user_read(lua_State *L) {
    size_t n;
    char *s = bs_userfs_read(luaL_checkstring(L, 1), &n);
    return push_owned(L, s, n);
}

static int split_lines(lua_State *L, char *s) {
    lua_newtable(L);
    if (!s) return 1;
    int i = 0;
    for (char *tok = s, *nl; *tok; tok = nl + 1) {
        nl = SDL_strchr(tok, '\n');
        if (nl) *nl = 0;
        lua_pushstring(L, tok);
        lua_rawseti(L, -2, ++i);
        if (!nl) break;
    }
    SDL_free(s);
    return 1;
}

static int l_user_list(lua_State *L) { return split_lines(L, bs_userfs_list(luaL_optstring(L, 1, ""))); }
static int l_user_remove(lua_State *L) { lua_pushboolean(L, bs_userfs_remove(luaL_checkstring(L, 1)) == 0); return 1; }
/* bs.offer_file(path): in the browser, download one of the player's files; elsewhere it stays in the
   user folder (returns false). */
static int l_offer_file(lua_State *L) {
    const char *path = luaL_checkstring(L, 1);
    int ok = 0;
#ifdef __EMSCRIPTEN__
    char full[1200];
    if (bs_userfs_path_ok(path)) {
        SDL_snprintf(full, sizeof full, "%s/%s", bs_userfs_root(), path);
        ok = bs_web_download(full);
    }
#else
    (void)path;
#endif
    lua_pushboolean(L, ok);
    return 1;
}

static int l_user_root(lua_State *L) { lua_pushstring(L, bs_userfs_root()); return 1; }

static int l_list_dir(lua_State *L) { return split_lines(L, bs_vfs_list(luaL_checkstring(L, 1))); }

void bs_api_kite_register(lua_State *L) {
    static const luaL_Reg canvas[] = {{"clear", c_clear}, {"pset", c_pset}, {"line", c_line}, {"rect", c_rect},
                                      {"fill", c_fill}, {"circ", c_circ}, {"text", c_text}, {"blit", c_blit},
                                      {"stretch", c_stretch}, {NULL, NULL}};
    luaL_getmetatable(L, TEX_MT);
    lua_newtable(L);
    luaL_setfuncs(L, canvas, 0);
    lua_setfield(L, -2, "__index");
    lua_pop(L, 1);
    static const luaL_Reg methods[] = {{"reset", m_reset}, {"sprites", m_sprites}, {"json", m_json}, {"load", m_load},
                                       {"frame", m_frame}, {"screen", m_screen}, {"status", m_status},
                                       {"console", m_console}, {"print", m_print}, {"disasm", m_disasm},
                                       {"global", m_global}, {"set_global", m_set_global}, {"peek", m_peek}, {"budget", m_budget}, {"music", m_music}, {"frames", m_frames},
                                       {"model", m_model}, {"mouse", m_mouse}, {"save_dirty", m_save_dirty}, {NULL, NULL}};
    luaL_newmetatable(L, "json.array"); /* json.lua writes tables with this metatable as arrays */
    lua_pushboolean(L, 1);
    lua_setfield(L, -2, "__jsonarray");
    lua_pop(L, 1);
    luaL_newmetatable(L, MACHINE_MT);
    lua_newtable(L);
    luaL_setfuncs(L, methods, 0);
    lua_setfield(L, -2, "__index");
    lua_pushcfunction(L, m_gc);
    lua_setfield(L, -2, "__gc");
    lua_pop(L, 1);
    static const luaL_Reg fns[] = {{"kite_new", l_kite_new}, {"user_write", l_user_write}, {"user_read", l_user_read},
                                   {"user_list", l_user_list}, {"user_remove", l_user_remove}, {"list_dir", l_list_dir},
                                   {"offer_file", l_offer_file}, {"user_root", l_user_root},
                                   {NULL, NULL}};
    lua_getglobal(L, "bs");
    luaL_setfuncs(L, fns, 0);
    lua_pop(L, 1);
}
