# Proposal

## Why
The campaign teaches C on day 5 (Grandma's old notes) and Scheme on day 6 (fractal trees). Both must be real languages: what kids write must also compile with gcc and run in a real Scheme.

## What Changes
- **KITE C**, a C99 subset:
  - Supported: int/char/bool/float/double, `const char *` texts, structs, enums, typedefs, arrays of up to 3 dimensions, pointers to structs, `#define` constants, `#ifndef` guards, and `#include "kite.h"`.
  - Statements: if, while, do-while, for, switch, break/continue and return.
  - C semantics are kept: `/` and `%` truncate, and conversions are implicit.
  - Arrays are bounds-checked (no negative positions).
  - Not supported: malloc, pointer arithmetic, goto, bit operations, and copying whole structs (use a pointer).
- **`kite.h`**: the real header. It is shared by the KITE compiler and by gcc in CI.
- **KITE Scheme**, an R7RS-small subset:
  - Forms: define, lambda, if, cond, case, and, or, when, unless, let, let*, letrec, named let, begin, set! and quote.
  - Closures; variables that are captured and changed get boxed.
  - Proper tail calls.
  - A prelude (map, for-each, filter, folds, assoc, iota…) written in KITE Scheme.
  - Library: pairs, lists, vectors, numbers and text.
  - `(get thing 'field)` and `(put! thing 'field v)` reach Game Kit objects.
- **VM additions:**
  - Closures: `CAPTURE`, `GETUP` and a closure value type.
  - Pairs (a cons cell type).
  - `JF`: jump only on `#f`.
  - `TAILCALL`.
  - Strict list positions for C.
  - Natives `_cdiv`, `_cmod` and `_array`.
- **Game Kit**: `same(a, b)` for comparing texts.
- **Content:**
  - Carts *Crystal Caves* (C) and *Fractal Forest* (Scheme).
  - Books *KITE C* and *KITE Scheme* (EN + DE), doc-tested.
  - C and Scheme syntax colours, and Try-it for both languages.
- **German error messages** for all compilers, via a pattern table.
- **Quality:**
  - Fidelity: gcc for C, chibi-scheme for Scheme (carts and book examples).
  - New fuzz targets for both compilers. They found three input bugs, now fixed: a directive token leak and two end-of-input reads.

## Capabilities
### New Capabilities
- `kite-lang-c`: the KITE C language.
- `kite-lang-scheme`: the KITE Scheme language.

### Modified Capabilities
- `kite-vm`: closures, pairs, tail calls, strict indexing.
- `books`: the C and Scheme books.
- `localization`: translated error messages.

## Impact
New `src/kite/{cc,scheme,sbuiltins}.c`, `data/core/kite/{kite.h,prelude.scm}`, `tools/kite_stub.scm`, carts and books. Changes to the VM, value, builtins and machine code, `api_kite.c`, `cart.lua`, `os.lua`, `editor.lua`, `i18n.lua`, `fidelity.py`, the fuzz targets and CI.
