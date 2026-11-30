/* Platform entry point (glue): window, GL context and the SDL main-callback loop.
   All logic lives in app.c so it can be unit-tested. */
#define SDL_MAIN_USE_CALLBACKS 1
#include <SDL3/SDL.h>
#include <SDL3/SDL_main.h>
#include "app.h"
#include "core/log.h"
#include "platform/gl.h"

static bs_app g_app;
static SDL_Window *g_win;
static SDL_GLContext g_ctx;
static Uint64 g_last;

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
    if (!args.test_dir) {
        if (args.headless) SDL_SetHint(SDL_HINT_VIDEO_DRIVER, "offscreen");
        if (!SDL_Init(SDL_INIT_VIDEO)) {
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
    int rc = bs_app_init(&g_app, &args, has_gl, is_es);
    g_last = SDL_GetTicksNS();
    if (rc == 1) return g_app.exit_code ? SDL_APP_FAILURE : SDL_APP_SUCCESS;
    return rc == 0 ? SDL_APP_CONTINUE : SDL_APP_FAILURE;
}

SDL_AppResult SDL_AppIterate(void *state) {
    Uint64 now = SDL_GetTicksNS();
    double dt = (double)(now - g_last) / 1e9;
    g_last = now;
    int w = 0, h = 0;
    SDL_GetWindowSizeInPixels(g_win, &w, &h);
    int rc = bs_app_tick(&g_app, dt, w, h);
    SDL_GL_SwapWindow(g_win);
    if (rc == 0) return SDL_APP_CONTINUE;
    return rc == 1 && !g_app.exit_code ? SDL_APP_SUCCESS : SDL_APP_FAILURE;
}

SDL_AppResult SDL_AppEvent(void *state, SDL_Event *e) {
    if (e->type == SDL_EVENT_QUIT) return SDL_APP_SUCCESS;
    if (e->type == SDL_EVENT_KEY_DOWN && e->key.key == SDLK_ESCAPE && !g_app.args.headless) return SDL_APP_SUCCESS;
    return SDL_APP_CONTINUE;
}

void SDL_AppQuit(void *state, SDL_AppResult result) {
    bs_app_shutdown(&g_app);
    if (g_ctx) SDL_GL_DestroyContext(g_ctx);
    if (g_win) SDL_DestroyWindow(g_win);
}
