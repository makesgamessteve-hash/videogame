#ifndef KITE_ASM_H
#define KITE_ASM_H
#include "kite/vm.h"
/* KITE Assembler: the text form of KITE-16 instructions plus friendly macros (MOV, SYS, JEQ ...).
   Registers R0..R31 are yours; the assembler uses R40..R47 as scratch. */
/* Returns the new module function's index, or -1 with the error in err/line. */
int  kite_assemble(kvm *vm, const char *src, char *err, int errsz, int *line);
/* Human-readable listing of a compiled function (any language). Caller frees with SDL_free. */
char *kite_disassemble(const kvm *vm, int proto);
#endif
