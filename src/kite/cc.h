#ifndef KITE_CC_H
#define KITE_CC_H
#include "kite/vm.h"
/* KITE C: a safe subset of C99 compiled to KITE-16 bytecode. header is the text of kite.h (used
   when the program writes #include "kite.h"). Returns the module function, or -1 with a
   kid-friendly message in err/line (line 0 = inside kite.h). */
int kite_compile_c(kvm *vm, const char *header, const char *src, char *err, int errsz, int *line);
#endif
