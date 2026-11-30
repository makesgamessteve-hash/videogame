#ifndef KITE_BUILTINS_H
#define KITE_BUILTINS_H
#include "kite/vm.h"
/* Python-flavoured core library shared by all KITE languages: print, len, range, str, int, ...,
   list/dict/str methods, and the math and random modules. */
void kbuiltins_register(kvm *vm, unsigned seed);
int  kbuiltin_method(kvm *vm, kv self, const char *name);
int  kbuiltin_call_method(kvm *vm, kv self, int method, kv *args, int n, kv *ret);
/* The KITE Scheme library (pairs, lists, vectors, numeric tower helpers, text). */
void kscheme_register(kvm *vm);
/* The KITE Haskell runtime (deep force, show, ==, compare, error). */
void khaskell_register(kvm *vm);
#endif
