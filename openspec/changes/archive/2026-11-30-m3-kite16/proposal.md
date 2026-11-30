# Proposal

## Why
The KITE-16 is the heart of Byte Storm: kids write real code on it. M3 delivers the fantasy computer itself, two languages (KITE Assembler and KITE Python), the cartridge format with its Game Kit, and the KITE OS with a code editor, so a kid can sit at the desk, change a game and play it.

## What Changes
- K16 virtual CPU: 32-bit instructions over 256 registers per function, managed heap with mark & sweep GC, memory limit, per-frame instruction budget, 64K-word RAM with video memory at 0x8000, PUSH/POP and JSR/RTS, FRAME yield, breakpoints/stepping in the VM.
- KITE Python: tokenizer (indentation, f-strings) and single-pass compiler for a real subset of Python 3; kid-friendly error messages.
- KITE Assembler: the K16 instruction set in text plus macros (MOV, SYS, CALL, JEQ...), and a disassembler ("what the KITE-16 really runs").
- KITE machine: 240×135 screen with a 32-colour palette, drawing/input/sound natives, console, run modes (frame loop or update/draw callbacks).
- Cartridges: `cart.json` + code + `levels/*.json` + `sprites.png`; the Game Kit (written in KITE Python, readable by kids) provides levels, player, enemies, bosses, loot, upgrades and a publishing checklist.
- KITE OS (Lua): desktop, cart list, code editor (syntax colours, auto-indent, key repeat, error line), assembly view, game view, touch keyboard; the player's carts are saved in their own folder.
- Bedroom: sitting at the desk opens the KITE OS; the monitor shows its live screen.
- Fuzz targets for every untrusted-input parser; a fidelity check that KITE Python files are real Python.
- The debugger *UI* (breakpoints in the editor) moves to M8 together with C and Scheme; the VM support is in place.

## Capabilities
### New Capabilities
- `kite-vm`: the fantasy CPU, its safety limits and its debugging hooks.
- `kite-lang-python`: the KITE Python language.
- `kite-lang-asm`: the KITE Assembler language and the assembly view.
- `cartridge-model`: cartridge files, the Game Kit and the publishing checklist.
- `kite-os`: the computer's user interface and code editor.

### Modified Capabilities

## Impact
New `src/kite/*`, `src/render/canvas.c`, `src/core/userfs.c`, Lua `scripts/kite/*`, `data/core/kite/kit.py`, sample carts in `data/core/carts/`.
