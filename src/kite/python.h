#ifndef KITE_PYTHON_H
#define KITE_PYTHON_H
#include "kite/vm.h"
/* KITE Python: a safe subset of Python 3 compiled to KITE-16 bytecode. Returns the index of the
   new module function (run it with kvm_start_proto), or -1 with a kid-friendly message in err/line. */
int kite_compile_python(kvm *vm, const char *src, char *err, int errsz, int *line);
#endif
