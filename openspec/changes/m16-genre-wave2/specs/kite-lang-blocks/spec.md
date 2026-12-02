# Spec Delta

## ADDED Requirements

### Requirement: Blocks for whole KITE-32 games
KITE Blocks SHALL offer general-purpose blocks so a whole KITE-32 game can be written without the Game Kit: a "when the game starts" event, lists kept in variables, counting and while loops, blocks the player defines and calls (with a value to report), drawing (clear, box, frame, sprite, coloured text, the cart's translated strings), input (buttons incl. C, D and START, the mouse) and save/load. Each SHALL compile to KITE Python that is also valid CPython.

#### Scenario: A defined block
- **WHEN** a program defines a block "sum up" and uses "result of sum up" elsewhere
- **THEN** the Python has `def sum_up():` and calls `sum_up()`, and variables it changes are declared global

#### Scenario: Unknown block name
- **WHEN** a "do" block names a block that was never defined, or a defined block has a variable's name
- **THEN** compiling fails with an error shown on that block

#### Scenario: A Blocks genre game
- **WHEN** Gem Cascade is opened in the Blocks editor
- **THEN** its scripts show without errors and its Python compiles and runs to the end in the bot test
