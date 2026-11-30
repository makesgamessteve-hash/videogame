# Design

## Context
- The VM had functions without environments, so it had no closures.
- Python's compiler is single-pass with register descriptors.
- The Game Kit is KITE Python and calls hooks by global name.

## Goals / Non-Goals
**Goals:**
- Real subsets of C99 and R7RS-small that run games with the same Game Kit.
- Kid-friendly errors in English and German.

**Non-Goals:**
- C: malloc, pointer arithmetic or unions.
- Scheme: macros, call/cc, exact fractions, variadic lambdas.

## Decisions
- **One runtime model for all languages.** C structs and Scheme objects are KITE objects, so `player->speed` (C), `(get player 'speed)` (Scheme) and `player.speed` (Python) reach the same Game Kit object.
- **C structs are references.** A struct pointer is the object itself, so `&ball` and `p->x` behave exactly like C. Copying a whole struct, or passing one by value, is a compile error that suggests a pointer. That keeps C's value semantics honest without a hidden copy.
- **The C header is data.** `kite.h` lives in `data/core/kite/` and is lexed in place at `#include`. Kit names are only visible after the include, as in real C.
- **Scheme scope pass, then codegen.** A resolver finds every variable each lambda captures. Only variables that are both captured and changed (including internal defines, letrec and named-let names) are boxed into a one-element list. Everything else stays in registers.
- **Tail calls.** `TAILCALL` reuses the current frame for KITE functions and closures. For natives, or at host depth, it acts as a CALL followed by the RET the compiler always emits.
- **Truthiness.** Scheme tests use `JF`, which jumps only on `#f`, so `0` and `'()` are true as R7RS requires.
- **German errors** come from a Lua pattern table (`i18n/errors_de.lua`). The compilers stay English-only and simple.

## Testing
- Lua tests: one large program per language with known results, about 110 C and 75 Scheme error cases, all library procedures, and printing.
- Fidelity: gcc `-fsyntax-only -Werror` against `kite.h`, and chibi-scheme loading each program with a stub kit.
- Fuzzing: `fuzz_c` and `fuzz_scheme` run in CI.

## Risks / Trade-offs
- Scheme symbols are texts, so `(symbol? "a")` is true.
- C `float` is double precision on the KITE.
