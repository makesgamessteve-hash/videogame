/* libFuzzer targets for everything that reads untrusted cartridge data.
   Build with -DBS_FUZZ=ON (clang); one binary per target via -DFUZZ_TARGET=<n>. */
#include "kite/vm.h"
#include "kite/builtins.h"
#include "kite/python.h"
#include "kite/asm.h"
#include "kite/kjson.h"
#include "kite/cc.h"
#include "kite/scheme.h"
#include "kite/haskell.h"
#include "render/voxel.h"
#include <SDL3/SDL.h>

int LLVMFuzzerTestOneInput(const uint8_t *data, size_t size) {
    char *src = SDL_malloc(size + 1);
    SDL_memcpy(src, data, size);
    src[size] = 0;
    char err[200];
    int line;
#if FUZZ_TARGET == 3
    bs_vox *v = bs_vox_parse(data, size, err, sizeof err);
    if (v) {
        bs_mesh_free(bs_vox_mesh(&v->frames[0]));
        bs_vox_free(v);
    }
#else
    kvm *vm = SDL_malloc(sizeof *vm);
    kvm_init(vm, 1 << 20);
    kbuiltins_register(vm, 1);
#if FUZZ_TARGET == 0
    int p = kite_compile_python(vm, src, err, sizeof err, &line);
#elif FUZZ_TARGET == 1
    int p = kite_assemble(vm, src, err, sizeof err, &line);
#elif FUZZ_TARGET == 4
    static const char header[] = "typedef struct thing { float x, y; int hp; } thing;\nextern thing *player;\n"
                                 "void say(const char *s);\n#define TILE 16\nenum { LEFT, RIGHT };\n";
    int p = kite_compile_c(vm, header, src, err, sizeof err, &line);
#elif FUZZ_TARGET == 5
    int p = kite_compile_scheme(vm, src, err, sizeof err, &line);
#elif FUZZ_TARGET == 6
    static char *prelude;
    if (!prelude) prelude = SDL_LoadFile(FUZZ_PRELUDE, NULL);
    int p = kite_compile_haskell(vm, prelude, src, err, sizeof err, &line);
#else
    kv out;
    int p = -1;
    kjson_parse(vm, src, size, &out, err, sizeof err);
#endif
    if (p >= 0) { /* run what compiled, briefly */
        kvm_start_proto(vm, p);
        kvm_run(vm, 20000);
    }
    kvm_free(vm);
    SDL_free(vm);
#endif
    SDL_free(src);
    return 0;
}
