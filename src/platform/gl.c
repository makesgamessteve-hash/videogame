#include "platform/gl.h"
#ifndef __EMSCRIPTEN__
#include <SDL3/SDL.h>
#include "core/log.h"

#define BS_GL_DEF(ret, name, args) bs_pfn_##name bs_##name;
BS_GL_FUNCS(BS_GL_DEF)
#undef BS_GL_DEF

int bs_gl_load(void) {
    int ok = 1;
#define BS_GL_LOAD(ret, name, args) \
    bs_##name = (bs_pfn_##name)SDL_GL_GetProcAddress(#name); \
    if (!bs_##name) { BS_ERROR("missing GL function %s", #name); ok = 0; }
    BS_GL_FUNCS(BS_GL_LOAD)
#undef BS_GL_LOAD
    return ok;
}
#endif
