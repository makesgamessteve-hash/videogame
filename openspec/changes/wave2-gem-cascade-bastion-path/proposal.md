# Proposal

## Why
Wave 2 of the genre games needs a puzzle game written in KITE Blocks and a tower defense game written in KITE Scheme. Blocks only knew the old Game Kit (levels, a player, enemies), so a whole KITE-32 game could not be built from blocks.

## What Changes
- **General-purpose blocks** for KITE-32 programs, with EN/DE labels and palette entries:
  - Events: "when the game starts".
  - Lists (in variables, counted from 0): empty list, add, item, set item, length.
  - Control: "for i from a to b" and "while".
  - My blocks: define, do, result of, report.
  - Looks: clear screen, box, frame, sprite, write with a colour, words from the cart's strings.
  - Input: just pressed (now with C, D and START), mouse x/y, mouse clicked, mouse button down.
  - Variables: save and saved.
  - Maths: `//` and `%`, letters in a text; join takes text in both holes.
  - Three new palette categories (Input, Lists, My blocks); the category tabs grow with the list.
- **Gem Cascade** (puzzle, KITE Blocks): match-3 on an 8x8 board with cascades, striped gems, colour bombs, reshuffles and 20 levels with points, stone and relic goals; stars per level are saved.
- **Bastion Path** (tower defense, KITE Scheme): four maps, 24 waves, four towers with upgrades and selling, five raider types and a boss, interest, fast-forward; best lives per map are saved.
- `tools/py2blocks.py` turns a small KITE Python text into a Blocks program, for writing big Blocks carts.
