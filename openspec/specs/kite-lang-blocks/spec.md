# kite-lang-blocks Specification

## Purpose

Defines KITE Blocks, the visual programming language for beginners.

## Requirements

### Requirement: Blocks compile to Python
A Blocks program SHALL compile to valid, readable KITE Python that uses the Game Kit. Event blocks SHALL become Game Kit hooks, and stacks without an event block SHALL be ignored.

#### Scenario: Simple program
- **WHEN** a program has "when a level starts → set player speed to 2"
- **THEN** the Python contains `def on_level_start(number):` with `player.speed = 2`, and the cart runs

#### Scenario: Loose blocks
- **WHEN** a stack has no event block on top
- **THEN** it is not compiled and the editor shows it faded

#### Scenario: Real Python
- **WHEN** a Blocks sample is compiled
- **THEN** the result is valid CPython 3 syntax

### Requirement: Blocks editor
The KITE OS SHALL provide a blocks editor with a category palette, a scrollable workspace, drag and drop with snapping (sequence, C-slot, argument), editable fields and a trash can, usable with mouse, touch and gamepad.

#### Scenario: Build by dragging
- **WHEN** the player drags an event block and then a statement under it
- **THEN** the statement snaps into the stack and the program compiles

#### Scenario: Delete
- **WHEN** a block is dropped on the trash or back on the palette
- **THEN** it and the blocks below it are removed

#### Scenario: Gamepad
- **WHEN** a player uses only a gamepad
- **THEN** they can move a cursor, grab, drop and edit fields

### Requirement: Show me the Python
The editor SHALL show the generated Python next to the blocks and highlight the lines of the selected block. Errors SHALL be shown on the block that caused them.

#### Scenario: Highlight
- **WHEN** the player selects a block while the Python view is open
- **THEN** the lines that block produced are highlighted

#### Scenario: Error on block
- **WHEN** a compile or runtime error happens in generated code
- **THEN** the block that produced that line is marked

### Requirement: Convert to Python
The player SHALL be able to turn a Blocks cart into a Python cart, after a confirmation. The conversion is one-way.

#### Scenario: Convert
- **WHEN** the player confirms Convert to Python
- **THEN** the cart's language becomes Python, its code is the generated Python, and it opens in the text editor
