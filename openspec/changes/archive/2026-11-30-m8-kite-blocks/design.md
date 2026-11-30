# Design

## Context
Carts run on the KITE-16 VM with the Python Game Kit. The KITE OS is drawn into a 480×270 canvas, and input arrives as one pointer (mouse or first finger) plus the pad buttons.

## Goals / Non-Goals
**Goals:**
- A block language that compiles to real, readable Python.
- An editor that works with every input device.
- One sample cart remade in Blocks.

**Non-Goals:**
- `forever` and `wait` blocks. The game runs frame by frame, so "every frame" replaces `forever`, and timers come from variables.
- Custom blocks/functions (a later version).
- Converting Python back to Blocks.

## Decisions
- **Blocks compile to Python source, not bytecode.** That gives one compiler, one debugger, one Game Kit and the CPython fidelity check for free. It also means "Show me the Python" shows exactly what runs.
- **Events map to Game Kit hooks:**

  | Event | Hook |
  |---|---|
  | level start | `on_level_start(number)` |
  | every frame, when button pressed | `update()` (button: `if btnp(X):`) |
  | enemy think | `enemy_think(thing)` |
  | collect | `on_collect(thing)` |
  | defeat | `on_defeat(thing)` |
  | drawing | `draw()` |

  Several hats of the same event are concatenated in workspace order.
- **Variables** are module globals, initialized to 0 at the top. Each generated function declares the globals it assigns. Names are cleaned up to identifiers, and a name that is a keyword or builtin gets a `my_` prefix.
- **Data model:** `{version, vars, scripts: [{x, y, blocks: [block]}]}`. Each block is `{op, args: {..}, body: [..], else: [..]}`, and an argument is either a literal or a reporter block. A stack without a hat is kept but not compiled (it is drawn faded), as in Scratch.
- **Line map:** while emitting code, the compiler records the block path for each line. A VM error line maps back to a block, which the editor marks red and scrolls to.
- **Layout is computed, not stored**: only stack positions are saved. Block sizes come from the label text, so the EN and DE labels both fit.
- **Input:**
  - Mouse and touch share one pointer.
  - The gamepad moves a cursor with the d-pad: A grabs and drops, B cancels.
  - Number fields open a number pad, and text fields use the physical keyboard or the on-screen keyboard.
  - Choice fields cycle on tap.

## Testing
- Lua unit tests:
  - The compiler: every block, nesting, variables, errors and the line map.
  - The editor: dragging from the palette, snapping, the C-slot, argument drop, trash, field editing, scrolling, the gamepad cursor, Show Python and Convert.
  - The OS integration.
- The `blocks2py` tool and the fidelity check.
- Scenario `scenario_blocks.lua`: build a tiny game with blocks by simulated pointer input, run it, publish it.

## Risks / Trade-offs
- A 480×270 canvas is small for blocks. Labels are short, and the workspace scrolls.
- Generated code style is fixed. That is fine for teaching, because it stays consistent.
