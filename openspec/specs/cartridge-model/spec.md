# cartridge-model Specification

## Purpose

Defines KITE cartridges and the Game Kit that gives every game levels, a player, enemies, bosses, loot and upgrades.

## Requirements

### Requirement: Cartridge files
A cartridge SHALL be a folder with `cart.json` (title, language, code file, tiles, things, level list), its code, `levels/<name>.json` (rows of characters) and an optional `sprites.png` (16×16 cells).

#### Scenario: Broken cart
- **WHEN** `cart.json` or a listed level is missing or not valid JSON
- **THEN** the cart is not loaded and the KITE OS says which file is the problem

### Requirement: Game Kit
Every cart SHALL get the Game Kit, which loads the levels, moves the player with the arrow keys, attacks with A, runs enemy and boss behaviour, collects loot and upgrades, and opens the exit once the level's boss is defeated. Cart code can override behaviour with hooks.

#### Scenario: Boss guards the exit
- **WHEN** the player reaches the exit while the level's boss is alive
- **THEN** the kit says to defeat the boss first and the level doesn't end

### Requirement: Publishing checklist
The KITE OS SHALL tell the player which of level, enemy, boss and loot/upgrade a cart is still missing.

#### Scenario: No boss
- **WHEN** a cart without a boss is run
- **THEN** the status bar lists "boss" as missing
