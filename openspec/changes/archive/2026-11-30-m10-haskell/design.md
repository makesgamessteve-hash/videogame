# Design

## Context
M9 added closures and tail calls to the VM. Haskell additionally needs laziness, type inference and currying.

## Goals / Non-Goals
**Goals:**
- Real Haskell that GHC accepts.
- Inference with friendly errors.
- Laziness, including infinite lists.
- Games written as pure functions.

**Non-Goals:**
- User type classes and instances.
- `do`/IO and monads.
- Records.
- Modules other than `Kite`.

## Decisions
- **Classes without classes.** `Num` is a flag on type variables: unifying with anything other than Int or Double is an error. `Eq`, `Ord` and `Show` are accepted for every type at compile time. At runtime, `==`, `compare` and `show` work structurally, and use opcodes when the type is known to be simple.
- **Laziness.**
  - Each non-trivial argument becomes a closure turned into a thunk.
  - `FORCE` runs a thunk in a fresh frame above the caller's registers, re-executes itself so chains of thunks resolve, and memoizes the result on return.
  - Natives force through `kvm_force`, which calls back into the VM.
- **Currying.**
  - Top-level and local functions are compiled as n-ary closures with a known arity.
  - A value or partial application uses a shared wrapper `C_n_k` that collects one argument per call.
  - Lambdas are wrapped immediately.
  - Unknown calls apply one argument at a time.
- **Recursive bindings.** Every let/where binding lives in a box, so definitions in a block can refer to each other (`xs = 1 : xs`). This includes pattern bindings, which get one lazy selector per variable.
- **Data:**
  - `[tag, fields…]`, where the tag is the constructor's number (so derived `Ord` order holds).
  - Tuples use tag -1.
  - Lists are pairs and `[]` is None; `String = [Char]`.
  - Bool is a KITE bool.
- **Game interface.** Haskell globals are stored as `hs_<name>`, so they never clash with Game Kit names. The Python glue calls the pure hooks, deep-forces their results and applies them.
- **Prelude errors** name the prelude line.

## Testing
- An oracle test: one program covering most features prints `show` of many results, and the text must equal GHC 9.4's output.
- A glue test plays a level through every effect, move and shape.
- About 60 error cases.
- The book doc-tests.
- Fidelity with GHC (`-fno-code` against `tools/Kite.hs`).
- `fuzz_haskell`.

## Risks / Trade-offs
- Thunks make Haskell slower than the other languages. Kids' games are small, and the frame budget applies.
- Without user classes, `show` on a type without `deriving Show` works on the KITE but not in GHC. The fidelity check catches this in samples.
