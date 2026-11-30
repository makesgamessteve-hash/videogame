/* The `bs` table: everything Lua scripts can ask of the engine. */
#include "script/host.h"
#include "core/log.h"
#include "core/save.h"
#include "core/vfs.h"
#include "render/render.h"
#include "render/voxel.h"
#include "core/image.h"
#include <SDL3/SDL.h>
#include "lua.h"
#include "lauxlib.h"

#define MESH_MT "bs.mesh"
#define TEX_MT "bs.texture"
#define VOX_MT "bs.vox"
#define S(L) bs_script_from(L)

static void push_mesh(lua_State *L, bs_mesh *mesh);
void bs_api_kite_register(lua_State *L);
static float optf(lua_State *L, int i, float d) { return (float)luaL_optnumber(L, i, d); }
static unsigned optc(lua_State *L, int i) { return (unsigned)luaL_optinteger(L, i, 0xFFFFFFFF); }

/* ---- general ---- */
static int l_log(lua_State *L) { BS_INFO("%s", luaL_checkstring(L, 1)); return 0; }
static int l_time(lua_State *L) { lua_pushnumber(L, S(L)->time); return 1; }
static int l_frames(lua_State *L) { lua_pushinteger(L, S(L)->frames); return 1; }
static int l_screen_size(lua_State *L) {
    lua_pushinteger(L, BS_INTERNAL_W);
    lua_pushinteger(L, BS_INTERNAL_H);
    return 2;
}

static int l_read(lua_State *L) {
    size_t n;
    char *data = bs_vfs_read(luaL_checkstring(L, 1), &n);
    if (!data) return 0;
    lua_pushlstring(L, data, n);
    SDL_free(data);
    return 1;
}

static int l_locale(lua_State *L) {
    int n = 0;
    SDL_Locale **loc = SDL_GetPreferredLocales(&n);
    lua_pushstring(L, loc && n > 0 ? loc[0]->language : "en");
    SDL_free(loc);
    return 1;
}

/* ---- 3D ---- */
static int l_mesh_gc(lua_State *L) {
    bs_mesh **m = luaL_checkudata(L, 1, MESH_MT);
    bs_mesh_free(*m);
    *m = NULL;
    return 0;
}

static int l_mesh_cube(lua_State *L) {
    push_mesh(L, bs_mesh_cube(optf(L, 1, 0.5f)));
    return 1;
}

static float numf(lua_State *L, int t, const char *k, float d) {
    lua_getfield(L, t, k);
    float v = (float)luaL_optnumber(L, -1, d);
    lua_pop(L, 1);
    return v;
}

static int boolf(lua_State *L, int t, const char *k) {
    lua_getfield(L, t, k);
    int v = lua_toboolean(L, -1);
    lua_pop(L, 1);
    return v;
}

static void arrayf(lua_State *L, int t, const char *k, float *out, int n) {
    lua_getfield(L, t, k);
    if (lua_istable(L, -1))
        for (int i = 0; i < n; i++) {
            lua_rawgeti(L, -1, i + 1);
            if (lua_isnumber(L, -1)) out[i] = (float)lua_tonumber(L, -1);
            lua_pop(L, 1);
        }
    lua_pop(L, 1);
}

static bs_texture *check_tex(lua_State *L, int i);

/* Material from an options table at index t. */
static bs_material read_material(lua_State *L, int t) {
    bs_material m = bs_material_default();
    arrayf(L, t, "color", m.color, 4);
    arrayf(L, t, "uv", m.uv, 4);
    m.rough = numf(L, t, "rough", m.rough);
    m.metal = numf(L, t, "metal", m.metal);
    m.emissive = numf(L, t, "emissive", 0);
    m.flags = (boolf(L, t, "billboard") ? BS_DRAW_BILLBOARD : 0) | (boolf(L, t, "alpha_test") ? BS_DRAW_ALPHA_TEST : 0) |
              (boolf(L, t, "no_shadow") ? BS_DRAW_NO_SHADOW : 0) | (boolf(L, t, "unlit") ? BS_DRAW_UNLIT : 0);
    lua_getfield(L, t, "tex");
    if (!lua_isnil(L, -1)) m.tex = check_tex(L, lua_gettop(L));
    lua_pop(L, 1);
    return m;
}

/* bs.draw(mesh, {x,y,z, yaw,pitch,roll, sx,sy,sz | scale, color={r,g,b,a}, tex, uv, rough, metal,
                  emissive, alpha_test, unlit, no_shadow, billboard}) */
static int l_draw(lua_State *L) {
    bs_mesh **m = luaL_checkudata(L, 1, MESH_MT);
    if (lua_isnoneornil(L, 2)) {
        lua_settop(L, 1);
        lua_newtable(L);
    }
    luaL_checktype(L, 2, LUA_TTABLE);
    float sc = numf(L, 2, "scale", 1);
    bs_vec3 pos = bs_v3(numf(L, 2, "x", 0), numf(L, 2, "y", 0), numf(L, 2, "z", 0));
    bs_vec3 size = bs_v3(numf(L, 2, "sx", sc), numf(L, 2, "sy", sc), numf(L, 2, "sz", sc));
    bs_mat4 model = bs_m4_mul(bs_m4_translate(pos),
                    bs_m4_mul(bs_m4_rotate(bs_v3(0, 1, 0), numf(L, 2, "yaw", 0)),
                    bs_m4_mul(bs_m4_rotate(bs_v3(1, 0, 0), numf(L, 2, "pitch", 0)),
                    bs_m4_mul(bs_m4_rotate(bs_v3(0, 0, 1), numf(L, 2, "roll", 0)), bs_m4_scale(size)))));
    bs_material mat = read_material(L, 2);
    bs_scene_add(S(L)->scene, *m, model, &mat);
    return 0;
}

static void push_mesh(lua_State *L, bs_mesh *mesh) {
    bs_mesh **m = lua_newuserdatauv(L, sizeof *m, 0);
    *m = mesh;
    luaL_setmetatable(L, MESH_MT);
}

/* bs.mesh_build(verts, indices): 8 floats per vertex (pos, normal, uv), 0-based indices */
static int l_mesh_build(lua_State *L) {
    luaL_checktype(L, 1, LUA_TTABLE);
    luaL_checktype(L, 2, LUA_TTABLE);
    int nf = (int)luaL_len(L, 1), ni = (int)luaL_len(L, 2);
    luaL_argcheck(L, nf > 0 && nf % BS_VERTEX_FLOATS == 0, 1, "need 8 numbers per vertex");
    luaL_argcheck(L, ni > 0 && ni % 3 == 0, 2, "need 3 indices per triangle");
    int nv = nf / BS_VERTEX_FLOATS;
    float *v = SDL_malloc(sizeof(float) * (size_t)nf);
    unsigned *idx = SDL_malloc(sizeof(unsigned) * (size_t)ni);
    for (int i = 0; i < nf; i++) {
        lua_rawgeti(L, 1, i + 1);
        v[i] = (float)lua_tonumber(L, -1);
        lua_pop(L, 1);
    }
    for (int i = 0; i < ni; i++) {
        lua_rawgeti(L, 2, i + 1);
        lua_Integer k = lua_tointeger(L, -1);
        lua_pop(L, 1);
        if (k < 0 || k >= nv) {
            SDL_free(v);
            SDL_free(idx);
            return luaL_error(L, "index %d out of range", (int)k);
        }
        idx[i] = (unsigned)k;
    }
    push_mesh(L, bs_mesh_create(v, nv, idx, ni));
    SDL_free(v);
    SDL_free(idx);
    return 1;
}

static int l_mesh_info(lua_State *L) {
    bs_mesh **m = luaL_checkudata(L, 1, MESH_MT);
    lua_pushinteger(L, (*m)->nverts);
    lua_pushinteger(L, (*m)->nindices / 3);
    return 2;
}

static int l_draw_count(lua_State *L) { lua_pushinteger(L, S(L)->scene->count); return 1; }

static int l_camera(lua_State *L) {
    bs_scene *sc = S(L)->scene;
    sc->eye = bs_v3(optf(L, 1, 0), optf(L, 2, 0), optf(L, 3, 0));
    sc->target = bs_v3(optf(L, 4, 0), optf(L, 5, 0), optf(L, 6, -1));
    sc->fov_deg = optf(L, 7, 60);
    return 0;
}

static int l_light(lua_State *L) {
    bs_scene *sc = S(L)->scene;
    sc->light_dir = bs_v3_norm(bs_v3(optf(L, 1, 0), optf(L, 2, -1), optf(L, 3, 0)));
    sc->light_color = bs_v3(optf(L, 4, 1), optf(L, 5, 1), optf(L, 6, 1));
    sc->ambient = bs_v3(optf(L, 7, 0.1f), optf(L, 8, 0.1f), optf(L, 9, 0.1f));
    return 0;
}

static int l_point_light(lua_State *L) {
    int i = bs_scene_light(S(L)->scene, bs_v3(optf(L, 1, 0), optf(L, 2, 0), optf(L, 3, 0)),
                           bs_v3(optf(L, 4, 1), optf(L, 5, 1), optf(L, 6, 1)), optf(L, 7, 5));
    lua_pushboolean(L, i >= 0);
    return 1;
}

static int l_clear(lua_State *L) {
    S(L)->scene->clear = bs_v3(optf(L, 1, 0), optf(L, 2, 0), optf(L, 3, 0));
    return 0;
}

static int l_sky(lua_State *L) {
    bs_scene_sky(S(L)->scene, (float)luaL_checknumber(L, 1), optf(L, 2, 0));
    return 0;
}

static int l_fog(lua_State *L) {
    bs_scene *sc = S(L)->scene;
    sc->fog_density = optf(L, 1, 0);
    sc->fog_height = optf(L, 2, 3);
    return 0;
}

static int l_render_settings(lua_State *L) {
    static const char *tiers[] = {"high", "mobile", NULL};
    luaL_checktype(L, 1, LUA_TTABLE);
    bs_scene *sc = S(L)->scene;
    lua_getfield(L, 1, "tier");
    if (!lua_isnil(L, -1)) sc->tier = luaL_checkoption(L, -1, "high", tiers);
    lua_pop(L, 1);
    lua_getfield(L, 1, "dither");
    if (!lua_isnil(L, -1)) sc->dither = lua_toboolean(L, -1);
    lua_pop(L, 1);
    sc->bloom = numf(L, 1, "bloom", sc->bloom);
    sc->shafts = numf(L, 1, "shafts", sc->shafts);
    sc->comfort = numf(L, 1, "comfort", sc->comfort);
    sc->exposure = numf(L, 1, "exposure", sc->exposure);
    sc->sun_shadow_radius = numf(L, 1, "shadow_radius", sc->sun_shadow_radius);
    return 0;
}

static int l_xr_active(lua_State *L) { lua_pushboolean(L, S(L)->xr_active); return 1; }

/* bs.xr_origin(x, y, z, yaw): where the player stands in VR; returns whether VR is active. */
static int l_xr_origin(lua_State *L) {
    bs_scene *sc = S(L)->scene;
    sc->xr_origin = bs_v3(optf(L, 1, 0), optf(L, 2, 0), optf(L, 3, 0));
    sc->xr_yaw = optf(L, 4, 0);
    lua_pushboolean(L, S(L)->xr_active);
    return 1;
}

static int l_shadow_light(lua_State *L) {
    S(L)->scene->shadow_light = (int)luaL_checkinteger(L, 1) - 1;
    return 0;
}

static int l_water(lua_State *L) {
    bs_water w = {optf(L, 1, 0), optf(L, 2, 0), optf(L, 3, 1), optf(L, 4, 1), optf(L, 5, 0),
                  {optf(L, 6, 0.1f), optf(L, 7, 0.3f), optf(L, 8, 0.35f)}};
    lua_pushboolean(L, bs_scene_water(S(L)->scene, &w) >= 0);
    return 1;
}

static int l_emit(lua_State *L) {
    bs_particles *ps = S(L)->scene->particles;
    int kind = bs_particles_kind(luaL_checkstring(L, 1));
    luaL_argcheck(L, kind >= 0, 1, "unknown particle kind");
    float tint[4] = {optf(L, 7, 1), optf(L, 8, 1), optf(L, 9, 1), optf(L, 10, 1)};
    int n = ps ? bs_particles_emit(ps, kind, bs_v3(optf(L, 2, 0), optf(L, 3, 0), optf(L, 4, 0)),
                                   (int)luaL_optinteger(L, 5, 1), optf(L, 6, 0.02f), tint) : 0;
    lua_pushinteger(L, n);
    return 1;
}

static int l_particle_count(lua_State *L) {
    bs_particles *ps = S(L)->scene->particles;
    lua_pushinteger(L, ps ? ps->count : 0);
    return 1;
}

static int l_wind(lua_State *L) {
    bs_particles *ps = S(L)->scene->particles;
    if (ps) ps->wind = bs_v3(optf(L, 1, 0), optf(L, 2, 0), optf(L, 3, 0));
    return 0;
}

/* ---- voxels ---- */
static bs_vox *check_vox(lua_State *L, int i) { return *(bs_vox **)luaL_checkudata(L, i, VOX_MT); }

static int l_vox_gc(lua_State *L) {
    bs_vox **v = luaL_checkudata(L, 1, VOX_MT);
    bs_vox_free(*v);
    *v = NULL;
    return 0;
}

static int push_vox(lua_State *L, bs_vox *v, const char *err) {
    if (!v) {
        lua_pushnil(L);
        lua_pushstring(L, err);
        return 2;
    }
    bs_vox **ud = lua_newuserdatauv(L, sizeof *ud, 0);
    *ud = v;
    luaL_setmetatable(L, VOX_MT);
    return 1;
}

/* bs.vox_parse(bytes): a model from .vox file contents (e.g. a cart's own model) */
static int l_vox_parse(lua_State *L) {
    size_t n;
    const char *data = luaL_checklstring(L, 1, &n);
    char err[128] = "";
    return push_vox(L, bs_vox_parse(data, n, err, sizeof err), err);
}

static int l_vox_load(lua_State *L) {
    size_t n;
    char *data = bs_vfs_read(luaL_checkstring(L, 1), &n), err[128] = "file not found";
    bs_vox *v = data ? bs_vox_parse(data, n, err, sizeof err) : NULL;
    SDL_free(data);
    if (!v) {
        lua_pushnil(L);
        lua_pushstring(L, err);
        return 2;
    }
    bs_vox **ud = lua_newuserdatauv(L, sizeof *ud, 0);
    *ud = v;
    luaL_setmetatable(L, VOX_MT);
    return 1;
}

static int l_vox_frames(lua_State *L) {
    bs_vox *v = check_vox(L, 1);
    lua_pushinteger(L, v->nframes);
    lua_pushinteger(L, v->frames[0].sx);
    lua_pushinteger(L, v->frames[0].sy);
    lua_pushinteger(L, v->frames[0].sz);
    return 4;
}

static int l_vox_mesh(lua_State *L) {
    bs_vox *v = check_vox(L, 1);
    int f = (int)luaL_optinteger(L, 2, 1);
    luaL_argcheck(L, f >= 1 && f <= v->nframes, 2, "no such frame");
    bs_mesh *m = bs_vox_mesh(&v->frames[f - 1]);
    if (!m) return 0;
    push_mesh(L, m);
    return 1;
}

static void push_tex(lua_State *L, bs_texture *t);

static int l_vox_palette(lua_State *L) {
    push_tex(L, bs_vox_palette_texture(check_vox(L, 1)));
    return 1;
}

/* ---- textures & 2D ---- */
typedef struct { bs_texture *t; int owned; } tex_ud;

static int l_tex_gc(lua_State *L) {
    tex_ud *u = luaL_checkudata(L, 1, TEX_MT);
    if (u->owned) bs_texture_free(u->t);
    u->t = NULL;
    return 0;
}

void bs_push_texture(lua_State *L, bs_texture *t, int owned) {
    tex_ud *u = lua_newuserdatauv(L, sizeof *u, 0);
    u->t = t;
    u->owned = owned;
    luaL_setmetatable(L, TEX_MT);
}

static void push_tex(lua_State *L, bs_texture *t) { bs_push_texture(L, t, 1); }

bs_texture *bs_check_texture(lua_State *L, int i) { return ((tex_ud *)luaL_checkudata(L, i, TEX_MT))->t; }
static bs_texture *check_tex(lua_State *L, int i) { return bs_check_texture(L, i); }

static int l_texture(lua_State *L) {
    bs_texture *t = bs_texture_load(luaL_checkstring(L, 1));
    if (!t) return 0;
    push_tex(L, t);
    return 1;
}

static int l_texture_new(lua_State *L) {
    int w = (int)luaL_checkinteger(L, 1), h = (int)luaL_checkinteger(L, 2);
    luaL_argcheck(L, w > 0 && h > 0 && w <= 4096 && h <= 4096, 1, "size must be 1..4096");
    push_tex(L, bs_texture_create(w, h, NULL));
    return 1;
}

static int l_texture_set(lua_State *L) {
    bs_texture_set(check_tex(L, 1), (int)luaL_checkinteger(L, 2), (int)luaL_checkinteger(L, 3),
                   (unsigned)luaL_checkinteger(L, 4));
    return 0;
}

static int l_texture_get(lua_State *L) {
    lua_pushinteger(L, bs_texture_get(check_tex(L, 1), (int)luaL_checkinteger(L, 2), (int)luaL_checkinteger(L, 3)));
    return 1;
}

static int l_png_write(lua_State *L) {
    bs_texture *t = check_tex(L, 2);
    lua_pushboolean(L, bs_image_write_png(luaL_checkstring(L, 1), t->w, t->h, t->pixels, 0) == 0);
    return 1;
}

static int l_png_encode(lua_State *L) {
    bs_texture *t = check_tex(L, 1);
    int len = 0;
    unsigned char *png = bs_image_encode_png(t->w, t->h, t->pixels, &len);
    lua_pushlstring(L, (const char *)png, (size_t)len);
    SDL_free(png);
    return 1;
}

static int l_png_decode(lua_State *L) {
    size_t n;
    const char *data = luaL_checklstring(L, 1, &n);
    int w, h;
    unsigned char *px = bs_image_decode(data, n, &w, &h);
    if (!px) return 0;
    push_tex(L, bs_texture_create(w, h, px));
    bs_image_free(px);
    return 1;
}

static int l_mkdir(lua_State *L) {
    lua_pushboolean(L, SDL_CreateDirectory(luaL_checkstring(L, 1)));
    return 1;
}

static int l_write_file(lua_State *L) {
    size_t n;
    const char *data = luaL_checklstring(L, 2, &n);
    lua_pushboolean(L, SDL_SaveFile(luaL_checkstring(L, 1), data, n));
    return 1;
}

static int l_texture_size(lua_State *L) {
    bs_texture *t = check_tex(L, 1);
    lua_pushinteger(L, t->w);
    lua_pushinteger(L, t->h);
    return 2;
}

static int l_rect(lua_State *L) {
    bs_scene_quad(S(L)->scene, NULL, optf(L, 1, 0), optf(L, 2, 0), optf(L, 3, 0), optf(L, 4, 0), 0, 0, 1, 1, optc(L, 5));
    return 0;
}

/* bs.image(tex, x, y, w, h, u0, v0, u1, v1, rgba) — w/h default to the texture size */
static int l_image(lua_State *L) {
    bs_texture *t = check_tex(L, 1);
    bs_scene_quad(S(L)->scene, t, optf(L, 2, 0), optf(L, 3, 0), optf(L, 4, (float)t->w), optf(L, 5, (float)t->h),
                  optf(L, 6, 0), optf(L, 7, 0), optf(L, 8, 1), optf(L, 9, 1), optc(L, 10));
    return 0;
}

static int l_text(lua_State *L) {
    bs_script *s = S(L);
    if (!s->font) s->font = bs_texture_load("fonts/font8x8.png");
    if (!s->font) return luaL_error(L, "font missing: fonts/font8x8.png");
    lua_pushinteger(L, bs_scene_text(s->scene, s->font, luaL_checkstring(L, 1), optf(L, 2, 0), optf(L, 3, 0),
                                     (int)luaL_optinteger(L, 5, 1), optc(L, 4)));
    return 1;
}

static int l_text_width(lua_State *L) {
    lua_pushinteger(L, bs_text_width(luaL_checkstring(L, 1), (int)luaL_optinteger(L, 2, 1)));
    return 1;
}

static int l_quad_count(lua_State *L) { lua_pushinteger(L, S(L)->scene->nverts / 6); return 1; }

/* ---- input ---- */
static int scancode(lua_State *L, int i) {
    SDL_Scancode sc = SDL_GetScancodeFromName(luaL_checkstring(L, i));
    if (sc == SDL_SCANCODE_UNKNOWN) return luaL_argerror(L, i, "unknown key name");
    return (int)sc;
}

static int pad_button(lua_State *L, int i) {
    SDL_GamepadButton b = SDL_GetGamepadButtonFromString(luaL_checkstring(L, i));
    if (b == SDL_GAMEPAD_BUTTON_INVALID) return luaL_argerror(L, i, "unknown gamepad button");
    return (int)b;
}

static int pad_axis(lua_State *L, int i) {
    SDL_GamepadAxis a = SDL_GetGamepadAxisFromString(luaL_checkstring(L, i));
    if (a == SDL_GAMEPAD_AXIS_INVALID) return luaL_argerror(L, i, "unknown gamepad axis");
    return (int)a;
}

#define BOOLFN(name, expr) static int name(lua_State *L) { lua_pushboolean(L, expr); return 1; }
BOOLFN(l_key_down, bs_input_key_down(S(L)->input, scancode(L, 1)))
BOOLFN(l_key_pressed, bs_input_key_pressed(S(L)->input, scancode(L, 1)))
BOOLFN(l_key_released, bs_input_key_released(S(L)->input, scancode(L, 1)))
BOOLFN(l_mouse_down, bs_input_mouse_down(S(L)->input, (int)luaL_checkinteger(L, 1)))
BOOLFN(l_mouse_pressed, bs_input_mouse_pressed(S(L)->input, (int)luaL_checkinteger(L, 1)))
BOOLFN(l_pad_down, bs_input_pad_down(S(L)->input, pad_button(L, 1)))
BOOLFN(l_pad_pressed, bs_input_pad_pressed(S(L)->input, pad_button(L, 1)))

static int l_pad_axis(lua_State *L) { lua_pushnumber(L, S(L)->input->axis[pad_axis(L, 1)]); return 1; }

static int l_mouse(lua_State *L) {
    bs_input *in = S(L)->input;
    lua_pushnumber(L, in->mouse_x);
    lua_pushnumber(L, in->mouse_y);
    lua_pushnumber(L, in->mouse_dx);
    lua_pushnumber(L, in->mouse_dy);
    lua_pushnumber(L, in->wheel);
    return 5;
}

static int l_touches(lua_State *L) {
    bs_input *in = S(L)->input;
    lua_newtable(L);
    int n = 0;
    for (int i = 0; i < BS_TOUCHES; i++) {
        bs_touch *t = &in->touch[i];
        if (!t->active && !in->touch_ended[i]) continue;
        lua_createtable(L, 0, 7);
        lua_pushinteger(L, t->id); lua_setfield(L, -2, "id");
        lua_pushnumber(L, t->x); lua_setfield(L, -2, "x");
        lua_pushnumber(L, t->y); lua_setfield(L, -2, "y");
        lua_pushnumber(L, t->sx); lua_setfield(L, -2, "sx");
        lua_pushnumber(L, t->sy); lua_setfield(L, -2, "sy");
        lua_pushboolean(L, in->touch_began[i]); lua_setfield(L, -2, "began");
        lua_pushboolean(L, in->touch_ended[i]); lua_setfield(L, -2, "ended");
        lua_rawseti(L, -2, ++n);
    }
    return 1;
}

static int l_last_device(lua_State *L) {
    static const char *names[] = {"keyboard", "mouse", "gamepad", "touch"};
    lua_pushstring(L, names[S(L)->input->last_device]);
    return 1;
}

static int l_text_input(lua_State *L) { lua_pushstring(L, S(L)->input->text); return 1; }
static int l_capture_mouse(lua_State *L) { S(L)->want_capture = lua_toboolean(L, 1); return 0; }

/* Test/automation hooks: same paths as real devices. */
static int l_inject_key(lua_State *L) { bs_input_key(S(L)->input, scancode(L, 1), lua_toboolean(L, 2)); return 0; }
static int l_inject_mouse_button(lua_State *L) {
    bs_input_mouse_button(S(L)->input, (int)luaL_checkinteger(L, 1), lua_toboolean(L, 2));
    return 0;
}
static int l_inject_mouse_move(lua_State *L) {
    bs_input *in = S(L)->input;
    bs_input_mouse_motion(in, in->mouse_x + optf(L, 1, 0), in->mouse_y + optf(L, 2, 0), optf(L, 1, 0), optf(L, 2, 0));
    return 0;
}
static int l_inject_pad_button(lua_State *L) { bs_input_pad_button(S(L)->input, pad_button(L, 1), lua_toboolean(L, 2)); return 0; }
static int l_inject_pad_axis(lua_State *L) { bs_input_pad_axis(S(L)->input, pad_axis(L, 1), optf(L, 2, 0)); return 0; }
static int l_inject_touch(lua_State *L) {
    bs_input_touch(S(L)->input, (int)luaL_checkinteger(L, 1), optf(L, 2, 0), optf(L, 3, 0), lua_toboolean(L, 4));
    return 0;
}
static int l_inject_text(lua_State *L) { bs_input_text(S(L)->input, luaL_checkstring(L, 1)); return 0; }
static int l_input_end_step(lua_State *L) { bs_input_end_step(S(L)->input); return 0; }

/* ---- sound ---- */
static float fieldf(lua_State *L, const char *k, float d) {
    lua_getfield(L, 1, k);
    float v = (float)luaL_optnumber(L, -1, d);
    lua_pop(L, 1);
    return v;
}

static int l_tone(lua_State *L) {
    static const char *waves[] = {"sine", "square", "saw", "triangle", "noise", NULL};
    luaL_checktype(L, 1, LUA_TTABLE);
    bs_tone t = bs_tone_default();
    lua_getfield(L, 1, "wave");
    t.wave = (bs_wave)luaL_checkoption(L, -1, "square", waves);
    lua_pop(L, 1);
    t.freq = fieldf(L, "freq", t.freq);
    t.duration = fieldf(L, "dur", t.duration);
    t.volume = fieldf(L, "vol", t.volume);
    t.pan = fieldf(L, "pan", t.pan);
    t.slide = fieldf(L, "slide", t.slide);
    t.duty = fieldf(L, "duty", t.duty);
    t.env.attack = fieldf(L, "a", t.env.attack);
    t.env.decay = fieldf(L, "d", t.env.decay);
    t.env.sustain = fieldf(L, "s", t.env.sustain);
    t.env.release = fieldf(L, "r", t.env.release);
    t.fx.fm_ratio = fieldf(L, "fm", 0);
    t.fx.fm_depth = fieldf(L, "fmdepth", 0);
    t.fx.lfo_rate = fieldf(L, "lfo", 0);
    t.fx.lfo_depth = fieldf(L, "lfodepth", 0);
    t.fx.cutoff = fieldf(L, "cutoff", 0);
    t.fx.crush = fieldf(L, "crush", 0);
    t.fx.delay = fieldf(L, "delay", 0);
    t.fx.reverb = fieldf(L, "reverb", 0);
    lua_pushinteger(L, bs_mixer_play(S(L)->mixer, &t));
    return 1;
}

static int l_sound_stop_all(lua_State *L) { bs_mixer_stop_all(S(L)->mixer); return 0; }
static int l_sound_active(lua_State *L) { lua_pushinteger(L, bs_mixer_active(S(L)->mixer)); return 1; }

/* ---- saves & screenshots ---- */
static int l_save_write(lua_State *L) {
    size_t n;
    const char *data = luaL_checklstring(L, 2, &n);
    lua_pushboolean(L, bs_save_write(luaL_checkstring(L, 1), data, n) == 0);
    return 1;
}

static int l_save_read(lua_State *L) {
    size_t n;
    char *data = bs_save_read(luaL_checkstring(L, 1), &n);
    if (!data) return 0;
    lua_pushlstring(L, data, n);
    SDL_free(data);
    return 1;
}

static int l_save_remove(lua_State *L) { lua_pushboolean(L, bs_save_remove(luaL_checkstring(L, 1)) == 0); return 1; }

static int l_screenshot(lua_State *L) {
    bs_renderer *r = S(L)->renderer;
    lua_pushboolean(L, r && r->ready && bs_render_screenshot(r, luaL_checkstring(L, 1)) == 0);
    return 1;
}

static const luaL_Reg api[] = {
    {"log", l_log}, {"time", l_time}, {"frames", l_frames}, {"screen_size", l_screen_size},
    {"read", l_read}, {"locale", l_locale},
    {"mesh_cube", l_mesh_cube}, {"draw", l_draw}, {"draw_count", l_draw_count}, {"camera", l_camera},
    {"light", l_light}, {"point_light", l_point_light}, {"clear", l_clear},
    {"mesh_build", l_mesh_build}, {"mesh_info", l_mesh_info}, {"sky", l_sky}, {"fog", l_fog},
    {"render_settings", l_render_settings}, {"xr_origin", l_xr_origin}, {"xr_active", l_xr_active}, {"shadow_light", l_shadow_light}, {"water", l_water},
    {"emit", l_emit}, {"particle_count", l_particle_count}, {"wind", l_wind},
    {"vox_load", l_vox_load}, {"vox_parse", l_vox_parse}, {"vox_frames", l_vox_frames}, {"vox_mesh", l_vox_mesh}, {"vox_palette", l_vox_palette},
    {"png_write", l_png_write}, {"png_encode", l_png_encode}, {"png_decode", l_png_decode}, {"mkdir", l_mkdir}, {"write_file", l_write_file},
    {"texture", l_texture}, {"texture_new", l_texture_new}, {"texture_set", l_texture_set},
    {"texture_get", l_texture_get}, {"texture_size", l_texture_size},
    {"rect", l_rect}, {"image", l_image}, {"text", l_text}, {"text_width", l_text_width}, {"quad_count", l_quad_count},
    {"key_down", l_key_down}, {"key_pressed", l_key_pressed}, {"key_released", l_key_released},
    {"mouse", l_mouse}, {"mouse_down", l_mouse_down}, {"mouse_pressed", l_mouse_pressed},
    {"pad_down", l_pad_down}, {"pad_pressed", l_pad_pressed}, {"pad_axis", l_pad_axis},
    {"touches", l_touches}, {"last_device", l_last_device}, {"text_input", l_text_input},
    {"capture_mouse", l_capture_mouse},
    {"inject_key", l_inject_key}, {"inject_mouse_button", l_inject_mouse_button},
    {"inject_mouse_move", l_inject_mouse_move}, {"inject_pad_button", l_inject_pad_button},
    {"inject_pad_axis", l_inject_pad_axis}, {"inject_touch", l_inject_touch}, {"inject_text", l_inject_text}, {"input_end_step", l_input_end_step},
    {"tone", l_tone}, {"sound_stop_all", l_sound_stop_all}, {"sound_active", l_sound_active},
    {"save_write", l_save_write}, {"save_read", l_save_read}, {"save_remove", l_save_remove},
    {"screenshot", l_screenshot}, {NULL, NULL}};

void bs_api_register(lua_State *L) {
    luaL_newmetatable(L, MESH_MT);
    lua_pushcfunction(L, l_mesh_gc);
    lua_setfield(L, -2, "__gc");
    luaL_newmetatable(L, TEX_MT);
    lua_pushcfunction(L, l_tex_gc);
    lua_setfield(L, -2, "__gc");
    luaL_newmetatable(L, VOX_MT);
    lua_pushcfunction(L, l_vox_gc);
    lua_setfield(L, -2, "__gc");
    lua_pop(L, 3);
    luaL_newlib(L, api);
    lua_setglobal(L, "bs");
    bs_api_kite_register(L);
}
