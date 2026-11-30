/* The `bs` table: everything Lua scripts can ask of the engine. */
#include "script/host.h"
#include "core/log.h"
#include "core/save.h"
#include "core/vfs.h"
#include "render/render.h"
#include <SDL3/SDL.h>
#include "lua.h"
#include "lauxlib.h"

#define MESH_MT "bs.mesh"
#define TEX_MT "bs.texture"
#define S(L) bs_script_from(L)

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
    float half = optf(L, 1, 0.5f);
    bs_mesh **m = lua_newuserdatauv(L, sizeof *m, 0);
    *m = bs_mesh_cube(half);
    luaL_setmetatable(L, MESH_MT);
    return 1;
}

/* bs.draw(mesh, x, y, z, yaw, pitch, sx, r, g, b, sy, sz) */
static int l_draw(lua_State *L) {
    bs_mesh **m = luaL_checkudata(L, 1, MESH_MT);
    bs_vec3 pos = bs_v3(optf(L, 2, 0), optf(L, 3, 0), optf(L, 4, 0));
    float yaw = optf(L, 5, 0), pitch = optf(L, 6, 0), sx = optf(L, 7, 1);
    bs_vec3 sc = bs_v3(sx, optf(L, 11, sx), optf(L, 12, sx));
    bs_mat4 model = bs_m4_mul(bs_m4_translate(pos),
                    bs_m4_mul(bs_m4_rotate(bs_v3(0, 1, 0), yaw),
                    bs_m4_mul(bs_m4_rotate(bs_v3(1, 0, 0), pitch), bs_m4_scale(sc))));
    bs_scene_add(S(L)->scene, *m, model, optf(L, 8, 1), optf(L, 9, 1), optf(L, 10, 1));
    return 0;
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

/* ---- textures & 2D ---- */
static int l_tex_gc(lua_State *L) {
    bs_texture **t = luaL_checkudata(L, 1, TEX_MT);
    bs_texture_free(*t);
    *t = NULL;
    return 0;
}

static void push_tex(lua_State *L, bs_texture *t) {
    bs_texture **ud = lua_newuserdatauv(L, sizeof *ud, 0);
    *ud = t;
    luaL_setmetatable(L, TEX_MT);
}

static bs_texture *check_tex(lua_State *L, int i) { return *(bs_texture **)luaL_checkudata(L, i, TEX_MT); }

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
    lua_pop(L, 2);
    luaL_newlib(L, api);
    lua_setglobal(L, "bs");
}
