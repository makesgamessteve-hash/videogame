/* Platform entry point (glue): window, GL context and the SDL main-callback loop.
   All logic lives in app.c so it can be unit-tested. */
#define SDL_MAIN_USE_CALLBACKS 1
#include <SDL3/SDL.h>
#include <SDL3/SDL_main.h>
#include "app.h"
#include "core/log.h"
#include "platform/gl.h"
#include "core/save.h"
#ifdef __EMSCRIPTEN__
#include <emscripten.h>
static void web_flush(void) { EM_ASM(FS.syncfs(false, function (e) { if (e) console.warn('save sync failed', e); });); }
#endif
static bs_app g_app;
extern void bs_xr_install(void);

static SDL_Window *g_win;
static SDL_GLContext g_ctx;
static Uint64 g_last;
static SDL_AudioStream *g_audio;
static SDL_Gamepad *g_pad;

static void audio_lock(void *ud) { SDL_LockAudioStream(ud); }
static void audio_unlock(void *ud) { SDL_UnlockAudioStream(ud); }

static void SDLCALL audio_cb(void *ud, SDL_AudioStream *stream, int additional, int total) {
    float buf[1024];
    int frames = additional / (int)(sizeof(float) * 2);
    while (frames > 0) {
        int n = frames > 512 ? 512 : frames;
        bs_mixer_render(&g_app.mixer, buf, n); /* called with the stream lock held */
        SDL_PutAudioStreamData(stream, buf, n * (int)sizeof(float) * 2);
        frames -= n;
    }
}

static void open_audio(void) {
    if (!SDL_InitSubSystem(SDL_INIT_AUDIO)) return;
    SDL_AudioSpec spec = {SDL_AUDIO_F32, 2, g_app.mixer.rate};
    g_audio = SDL_OpenAudioDeviceStream(SDL_AUDIO_DEVICE_DEFAULT_PLAYBACK, &spec, audio_cb, NULL);
    if (!g_audio) { BS_WARN("no audio: %s", SDL_GetError()); return; }
    g_app.mixer.lock = audio_lock;
    g_app.mixer.unlock = audio_unlock;
    g_app.mixer.lock_ud = g_audio;
    SDL_ResumeAudioStreamDevice(g_audio);
}

static int try_context(int es) {
    SDL_GL_SetAttribute(SDL_GL_CONTEXT_PROFILE_MASK, es ? SDL_GL_CONTEXT_PROFILE_ES : SDL_GL_CONTEXT_PROFILE_CORE);
    SDL_GL_SetAttribute(SDL_GL_CONTEXT_MAJOR_VERSION, 3);
    SDL_GL_SetAttribute(SDL_GL_CONTEXT_MINOR_VERSION, es ? 0 : 3);
    SDL_GL_SetAttribute(SDL_GL_CONTEXT_FLAGS, es ? 0 : SDL_GL_CONTEXT_FORWARD_COMPATIBLE_FLAG);
    SDL_GL_SetAttribute(SDL_GL_DEPTH_SIZE, 24);
    g_ctx = SDL_GL_CreateContext(g_win);
    return g_ctx != NULL;
}

SDL_AppResult SDL_AppInit(void **state, int argc, char **argv) {
    bs_args args;
    if (bs_args_parse(argc, argv, &args) != 0) return SDL_APP_FAILURE;
    SDL_SetAppMetadata("Byte Storm", "0.0.1", "io.github.makesgamessteve-hash.bytestorm");
    int has_gl = 0, is_es = 0;
    if (!args.test_dir && !args.tool) {
        if (args.headless) SDL_SetHint(SDL_HINT_VIDEO_DRIVER, "offscreen");
        if (!SDL_Init(SDL_INIT_VIDEO | SDL_INIT_GAMEPAD)) {
            BS_ERROR("SDL_Init: %s", SDL_GetError());
            return SDL_APP_FAILURE;
        }
        g_win = SDL_CreateWindow("Byte Storm", 1280, 720,
                                 SDL_WINDOW_OPENGL | SDL_WINDOW_RESIZABLE | SDL_WINDOW_HIGH_PIXEL_DENSITY |
                                 (args.headless ? SDL_WINDOW_HIDDEN : 0));
        if (!g_win) {
            BS_ERROR("window: %s", SDL_GetError());
            return SDL_APP_FAILURE;
        }
#ifdef __EMSCRIPTEN__
        is_es = 1;
        has_gl = try_context(1);
#else
        has_gl = try_context(0) || (is_es = try_context(1));
#endif
        if (has_gl) has_gl = bs_gl_load();
        if (!has_gl) {
            BS_ERROR("no OpenGL 3.3 / ES 3.0 context: %s", SDL_GetError());
            return SDL_APP_FAILURE;
        }
        SDL_GL_SetSwapInterval(1);
        BS_INFO("GL: %s", (const char *)glGetString(GL_VERSION));
    }
#ifdef __EMSCRIPTEN__
    if (!args.save_dir) args.save_dir = "/save"; /* IDBFS, mounted by the page before main() */
    bs_save_set_flush(web_flush);
#endif
    int rc = bs_app_init(&g_app, &args, has_gl, is_es);
    if (rc == 0 && !args.headless) open_audio();
    if (g_win) SDL_StartTextInput(g_win);
#ifdef __EMSCRIPTEN__
    bs_xr_install();
#endif
    g_last = SDL_GetTicksNS();
    if (rc == 1) return g_app.exit_code ? SDL_APP_FAILURE : SDL_APP_SUCCESS;
    return rc == 0 ? SDL_APP_CONTINUE : SDL_APP_FAILURE;
}

#ifdef __EMSCRIPTEN__
/* ---- WebXR glue (called from web/webxr.js) ---- */

EMSCRIPTEN_KEEPALIVE void bs_xr_begin(void) { g_app.xr_active = g_app.script.xr_active = 1; }
EMSCRIPTEN_KEEPALIVE void bs_xr_end(void) { g_app.xr_active = g_app.script.xr_active = 0; }

EMSCRIPTEN_KEEPALIVE void bs_xr_input(float lx, float ly, float rx, float ry, int trig, int grip, int a, int b) {
    bs_input *in = &g_app.input;
    bs_input_pad_axis(in, SDL_GAMEPAD_AXIS_LEFTX, lx);
    bs_input_pad_axis(in, SDL_GAMEPAD_AXIS_LEFTY, ly);
    bs_input_pad_axis(in, SDL_GAMEPAD_AXIS_RIGHTX, rx);
    bs_input_pad_axis(in, SDL_GAMEPAD_AXIS_RIGHTY, ry * 0.2f);
    bs_input_pad_button(in, SDL_GAMEPAD_BUTTON_WEST, trig);   /* "x": interact / Patch Wand */
    bs_input_pad_button(in, SDL_GAMEPAD_BUTTON_SOUTH, a || grip);
    bs_input_pad_button(in, SDL_GAMEPAD_BUTTON_EAST, b);
}

EMSCRIPTEN_KEEPALIVE void bs_xr_frame(int fbo, int n, const float *data, float dt) {
    g_app.xr_fbo = (unsigned)fbo;
    g_app.xr_views = n > 2 ? 2 : n;
    for (int v = 0; v < g_app.xr_views; v++) {
        SDL_memcpy(g_app.xr[v].view, data + v * 36, sizeof(float) * 16);
        SDL_memcpy(g_app.xr[v].proj, data + v * 36 + 16, sizeof(float) * 16);
        for (int k = 0; k < 4; k++) g_app.xr[v].viewport[k] = (int)data[v * 36 + 32 + k];
    }
    bs_app_tick(&g_app, dt, 1, 1);
}
#endif

SDL_AppResult SDL_AppIterate(void *state) {
#ifdef __EMSCRIPTEN__
    if (g_app.xr_active) return SDL_APP_CONTINUE; /* the headset drives frames while in VR */
#endif
    Uint64 now = SDL_GetTicksNS();
    double dt = (double)(now - g_last) / 1e9;
    g_last = now;
    int w = 0, h = 0;
    SDL_GetWindowSizeInPixels(g_win, &w, &h);
    int rc = bs_app_tick(&g_app, dt, w, h);
    SDL_GL_SwapWindow(g_win);
    if (!g_app.args.headless && SDL_GetWindowRelativeMouseMode(g_win) != (bool)g_app.script.want_capture)
        SDL_SetWindowRelativeMouseMode(g_win, g_app.script.want_capture);
    if (rc == 0) return SDL_APP_CONTINUE;
    return rc == 1 && !g_app.exit_code ? SDL_APP_SUCCESS : SDL_APP_FAILURE;
}

SDL_AppResult SDL_AppEvent(void *state, SDL_Event *e) {
    bs_input *in = &g_app.input;
    int w = 1, h = 1;
    float x, y;
    if (g_win) SDL_GetWindowSizeInPixels(g_win, &w, &h);
    float dpi = g_win ? SDL_GetWindowPixelDensity(g_win) : 1.0f;
    switch (e->type) {
    case SDL_EVENT_QUIT: return SDL_APP_SUCCESS;
    case SDL_EVENT_KEY_DOWN:
    case SDL_EVENT_KEY_UP:
        if (e->key.repeat) break;
        if (e->type == SDL_EVENT_KEY_DOWN && e->key.scancode == SDL_SCANCODE_F5) { bs_app_reload(&g_app); break; }
        bs_input_key(in, e->key.scancode, e->key.down);
        break;
    case SDL_EVENT_TEXT_INPUT: bs_input_text(in, e->text.text); break;
    case SDL_EVENT_MOUSE_MOTION:
        if (e->motion.which == SDL_TOUCH_MOUSEID) break;
        bs_app_to_internal(w, h, e->motion.x * dpi, e->motion.y * dpi, &x, &y);
        bs_input_mouse_motion(in, x, y, e->motion.xrel, e->motion.yrel);
        break;
    case SDL_EVENT_MOUSE_BUTTON_DOWN:
    case SDL_EVENT_MOUSE_BUTTON_UP:
        if (e->button.which == SDL_TOUCH_MOUSEID) break;
        bs_input_mouse_button(in, e->button.button, e->button.down);
        break;
    case SDL_EVENT_MOUSE_WHEEL: bs_input_wheel(in, e->wheel.y); break;
    case SDL_EVENT_FINGER_DOWN:
    case SDL_EVENT_FINGER_MOTION:
    case SDL_EVENT_FINGER_UP:
        bs_app_to_internal(w, h, e->tfinger.x * w, e->tfinger.y * h, &x, &y);
        bs_input_touch(in, (int)e->tfinger.fingerID, x, y, e->type != SDL_EVENT_FINGER_UP);
        break;
    case SDL_EVENT_GAMEPAD_ADDED: if (!g_pad) g_pad = SDL_OpenGamepad(e->gdevice.which); break;
    case SDL_EVENT_GAMEPAD_BUTTON_DOWN:
    case SDL_EVENT_GAMEPAD_BUTTON_UP: bs_input_pad_button(in, e->gbutton.button, e->gbutton.down); break;
    case SDL_EVENT_GAMEPAD_AXIS_MOTION: bs_input_pad_axis(in, e->gaxis.axis, e->gaxis.value / 32767.0f); break;
    default: break;
    }
    return SDL_APP_CONTINUE;
}

void SDL_AppQuit(void *state, SDL_AppResult result) {
    if (g_audio) SDL_DestroyAudioStream(g_audio);
    if (g_pad) SDL_CloseGamepad(g_pad);
    bs_app_shutdown(&g_app);
    if (g_ctx) SDL_GL_DestroyContext(g_ctx);
    if (g_win) SDL_DestroyWindow(g_win);
}
