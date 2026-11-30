#ifndef KITE_SCHEME_H
#define KITE_SCHEME_H
#include "kite/vm.h"
/* KITE Scheme: a subset of R7RS-small compiled to KITE-16 bytecode. Returns the module function,
   or -1 with a kid-friendly message in err/line. */
int kite_compile_scheme(kvm *vm, const char *src, char *err, int errsz, int *line);
#endif
