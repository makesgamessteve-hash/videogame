#ifndef BS_TEST_HELPERS_H
#define BS_TEST_HELPERS_H
#include <SDL3/SDL.h>
#include <stdlib.h>
#include "platform/gl.h"
#include "core/input.h"
#include "audio/mixer.h"

static bs_input g_in;
static bs_mixer g_mx;

#define FIX(p) BS_SOURCE_DIR "/tests/c/fixtures/" p

/* Shared hidden GL context on SDL's offscreen driver (Mesa llvmpipe in CI).
   Returns 1 when available. CI sets BS_REQUIRE_GL=1 so a missing context fails instead of skipping. */
static int test_gl(int *is_es) {
    static int state = -1, es = 0;
    static SDL_Window *win;
    if (state < 0) {
        state = 0;
        SDL_SetHint(SDL_HINT_VIDEO_DRIVER, "offscreen");
        if (SDL_Init(SDL_INIT_VIDEO) && (win = SDL_CreateWindow("t", 64, 64, SDL_WINDOW_OPENGL | SDL_WINDOW_HIDDEN))) {
            for (es = 0; es < 2 && !state; es++) {
                SDL_GL_SetAttribute(SDL_GL_CONTEXT_PROFILE_MASK, es ? SDL_GL_CONTEXT_PROFILE_ES : SDL_GL_CONTEXT_PROFILE_CORE);
                SDL_GL_SetAttribute(SDL_GL_CONTEXT_MAJOR_VERSION, 3);
                SDL_GL_SetAttribute(SDL_GL_CONTEXT_MINOR_VERSION, es ? 0 : 3);
                state = SDL_GL_CreateContext(win) != NULL && bs_gl_load();
            }
            es--;
        }
        if (!state && getenv("BS_REQUIRE_GL")) {
            SDL_Log("BS_REQUIRE_GL set but no GL context: %s", SDL_GetError());
            exit(2);
        }
    }
    if (is_es) *is_es = es;
    return state;
}
#endif
