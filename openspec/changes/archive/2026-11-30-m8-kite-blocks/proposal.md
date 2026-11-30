# Proposal

## Why
The v0.1 play-test showed that typing Python is a big first step for young players. A Scratch-like block language lets beginners build a real game on day 1 by snapping blocks together. Because blocks compile to readable KITE Python, they also make a bridge to text code instead of a dead end.

## What Changes
- **KITE Blocks**:
  - About 40 blocks in 8 colour-coded categories: events, player, looks, sound, control, variables, game, and operators.
  - Programs are saved as `main.blocks` (JSON) in a cart.
- **Blocks editor** in KITE OS:
  - A palette with category tabs and a scrollable workspace.
  - Drag and drop with snapping: below a block, into C-slots, and into argument slots.
  - Fields: a number pad for numbers, the keyboard for text, and tap-to-cycle for choices.
  - A trash can.
  - Works with mouse, touch and a gamepad cursor.
- **Compiler** from Blocks to KITE Python:
  - Events become Game Kit hooks, and variables become globals.
  - A block↔line map drives "Show me the Python" (side by side, with the selected block's lines highlighted).
  - Compile and runtime errors are shown on the offending block.
- **Convert to Python** turns a Blocks cart into a text cart (one way, with a confirmation).
- **Game Kit** gains `chase`, `wander` and `distance` helpers (the default enemy brain now uses them), plus `on_collect` and `on_defeat` hooks.
- **Content**:
  - *Pixel Garden* becomes a Blocks cart; the Python version stays as *Pixel Garden (Python)*.
  - A new Blocks sample: *Bug Catcher*.
  - A *KITE Blocks* book in EN and DE.
- **Story**: day 1 introduces Blocks.
- **Fidelity**: the `blocks2py` tool writes every Blocks sample as Python, and the CPython check covers those files too.

## Capabilities
### New Capabilities
- `kite-lang-blocks`: the block language, its editor and its compiler.

### Modified Capabilities
- `kite-os`: adds a Blocks view and Convert to Python.
- `books`: adds the KITE Blocks book.
- `story-campaign`: day 1 starts with Blocks.

## Impact
New `scripts/kite/blocks/{defs,compile,editor}.lua` and `scripts/tools/blocks2py.lua`. Changes to `kite/os.lua`, `kite/cart.lua`, `kite/kit.py`, `i18n/{en,de}.lua`, the carts and books, `tools/check.sh` and `tools/fidelity.py`.
