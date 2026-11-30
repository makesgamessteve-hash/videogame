#ifndef KITE_KJSON_H
#define KITE_KJSON_H
#include "kite/vm.h"
/* Parse JSON (untrusted cart data) into KITE values: objects -> dict, arrays -> list.
   Returns 0 on success; nesting depth and size are limited. */
int kjson_parse(kvm *vm, const char *text, size_t len, kv *out, char *err, int errsz);
#endif
