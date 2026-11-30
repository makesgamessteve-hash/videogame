# Proposal

## Why
Day 7 of the campaign teaches pure functions and types with Haskell (the clock-tower timing puzzle). The plan calls this the highest technical risk: Haskell needs type inference, laziness and curried functions on the same KITE-16 that runs every other language.

## What Changes
- **KITE Haskell**, a Haskell 2010 subset:
  - Syntax: the layout rule, equations with patterns, guards and `where`, `let`, `case`, `if` and lambdas.
  - Operators: sections, backticks, and user operators with fixity declarations.
  - Lists: comprehensions, ranges, and infinite lists.
  - Types: `data` types, type synonyms, and signatures with `Num`/`Eq`/`Ord`/`Show` contexts.
- **Hindley–Milner type inference**:
  - Dependency groups (SCCs) keep the prelude polymorphic.
  - Signatures are checked with rigid type variables.
  - A number flag on type variables stands in for the `Num` class.
  - Errors are friendly, in English and German.
- **Call-by-need**:
  - New VM value: the lazy value (thunk).
  - New opcodes: `THUNK` and `FORCE`; results are memoized on return.
  - `kvm_force` lets natives (`show`, `==`, `compare`) force values re-entrantly.
- **Curried functions:**
  - Full calls to known functions are direct n-ary calls.
  - Partial applications and function values use shared curried wrappers.
- **Runtime library** (`hbuiltins.c`):
  - Deep force and Haskell-exact `show` (the shortest Double that reads back the same, plus escapes).
  - Structural `==` and `compare`.
  - Constructor names for `show`.
- **Prelude** (`Prelude.hs`), in KITE Haskell: about 70 standard functions, `Maybe`/`Either`, and the game types `Shape`, `Effect`, `Move`, `Input`.
- **Game Kit glue** (`haskell_glue.py`). Pure hooks:
  - `start`, `enemy`, `collect`, `defeat` and `picture`.
  - An Elm-style world: `initial`, `step` and `view`.
  - Every hook's type is checked at compile time.
- **Content:**
  - Cart *Clock Tower*.
  - Book *KITE Haskell* (EN + DE).
  - Haskell syntax colours.
- **Quality:**
  - GHC fidelity check (carts and book examples).
  - A test program whose output must match GHC's exactly.
  - About 60 error cases.
  - `fuzz_haskell` (it found a token leak on the error path, now fixed).

## Capabilities
### New Capabilities
- `kite-lang-haskell`: the KITE Haskell language and its game interface.

### Modified Capabilities
- `kite-vm`: lazy values.
- `books`: the Haskell book.

## Impact
New `src/kite/{haskell,hbuiltins}.c`, `data/core/kite/{Prelude.hs,haskell_glue.py}` and `tools/Kite.hs`. Changes to the VM, value and machine code, `api_kite.c`, `cart.lua`, `editor.lua`, `fidelity.py`, the fuzz targets and CI.
