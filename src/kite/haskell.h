#ifndef KITE_HASKELL_H
#define KITE_HASKELL_H
#include "kite/vm.h"
/* KITE Haskell: a lazy, typed subset of Haskell 2010 compiled to KITE-16 bytecode. prelude is the
   text of the KITE prelude (data/core/kite/Prelude.hs). Returns the module function, or -1 with a
   kid-friendly message in err/line (line 0 = inside the prelude). */
int kite_compile_haskell(kvm *vm, const char *prelude, const char *src, char *err, int errsz, int *line);
#endif
