# Design

## Context
Engine M0–M2 is in place. The KITE must be safe for untrusted carts (sharing comes in M12) and fast enough on the web (single-threaded).

## Goals / Non-Goals
**Goals:** VM, Python, Assembler, machine, carts + Game Kit, KITE OS, editor. **Non-Goals:** C/Scheme/Haskell (M8/M9), editor debugger UI (M8), creative editors (M4), 3D entering (M6).

## Decisions
- **One CPU for all languages**: register VM like Lua's (A/B/C and Bx forms); the assembler is its text form, so "show me the assembly" is a real listing, not a mock-up.
- **Python compiled in one pass** with a token-level pre-scan for Python's local-variable rule; f-strings are rewritten to `("a" + str(x) + "b")` at token level.
- **Game Kit in KITE Python** (`data/core/kite/kit.py`): moddable and readable by kids; carts hook in with `on_level_start`, `update`, `draw`, `enemy_think`. Entities are attribute objects (`obj()`), which are `SimpleNamespace` in real Python.
- **Machine is pure C without file I/O**: Lua reads cart files (from data/ or the user folder) and hands bytes to the machine — easy to test, one trust boundary.
- **KITE OS at 480×270** drawn by CPU canvas ops into a texture: crisp 1:1 when sitting at the desk, and the same texture is the monitor in 3D.
- **Player files** live under `<pref>/user/` (IndexedDB on the web) with strict path validation.

## Testing
C unit tests for VM/compilers/builtins/assembler (hundreds of program snippets and error cases), machine natives, JSON, canvas, user files; Lua tests for editor/keyboard/OS/cart; scenario `scenario_kite_python.lua` plays the whole loop; libFuzzer targets in CI; `tools/fidelity.py` compiles every KITE Python file with CPython.

## Risks / Trade-offs
- Our Python differs in corner cases (e.g. reading a later-assigned local yields the global instead of UnboundLocalError). Accepted; documented in the KITE Python book (M5).
- CPU canvas uploads ~0.5 MB per frame; fine on desktop/web; revisit on Quest in M7.
