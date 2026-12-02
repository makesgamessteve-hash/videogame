# Proposal

## Why
Wave 2 of the genre library adds action and thinking games, so that every KITE language has a real game behind it.

## What Changes
Eight original KITE-32 genre carts. Each one comes with:
- art drawn by a script, or by the code;
- EN/DE strings;
- a saved best result;
- blood only while `GORE` is on;
- a bot test that finishes it.

| Cart | Genre | Language |
|---|---|---|
| Blaze Barrage | vertical shoot 'em up | Assembler |
| Rust Street | side-scrolling beat 'em up | C |
| Turbo Horizon | pseudo-3D road racing | C |
| Ember Fist | one-on-one fighting | Python |
| Gem Cascade | match-3 puzzle | Blocks |
| Bastion Path | tower defense | Scheme |
| Brightmoor | city builder | Python |
| Deepdelve | turn-based roguelike | Haskell |

Language additions arrive only where a game needs them, for example new general-purpose blocks for KITE-32 programs in Blocks.

## Impact
- New:
  - `data/core/carts/<eight carts>/`
  - `scripts/tools/art/<carts>.lua`
  - `tests/genres/test_<cart>.lua` and the bots
- Small language and host changes where a game needs them, each with its own tests.
