# kite-os Specification

## Purpose

Defines the KITE OS that the player uses at the desk: carts, editor, assembly view and game screen.

## Requirements

### Requirement: Edit, run, fix
The player SHALL be able to open a cart, edit its code, run it, see errors marked on their line, and save their own copy.

#### Scenario: Syntax error
- **WHEN** the player runs code with an unclosed bracket
- **THEN** the editor highlights the line where the bracket was opened and explains the problem

#### Scenario: Save a sample
- **WHEN** the player saves a built-in sample cart
- **THEN** a copy named `my_<cart>` is created in the player's own folder

### Requirement: Works with touch
On touch screens the KITE OS SHALL offer an on-screen keyboard with the symbols needed for code and tap targets for every button.

#### Scenario: Typing on a tablet
- **WHEN** the player taps keys on the on-screen keyboard
- **THEN** the characters appear in the editor

### Requirement: Blocks carts
The KITE OS SHALL open carts whose language is `blocks` in the blocks editor, and Run SHALL compile the blocks and start the cart.

#### Scenario: Open a Blocks cart
- **WHEN** the player selects a Blocks cart
- **THEN** the blocks editor opens with its program
