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

### Requirement: Messages app
KITE OS SHALL have a Messages app showing today's call and tasks, Mo's challenges, the trophy shelf, and after the festival New Game+ and the Storm Machine. Its Grown-ups tab SHALL stay locked until a maths question is answered.

#### Scenario: Wrong answer
- **WHEN** a child picks a wrong answer in the Grown-ups tab
- **THEN** a new question appears and the settings stay hidden

### Requirement: Fix the boot screen
The `kite_boot` assembler cart SHALL hang because a loop never calls FRAME; when it runs for four seconds without an error, the day 4 task is done.

#### Scenario: Fixed
- **WHEN** the player adds FRAME to the idle loop and runs the cart
- **THEN** the boot screen keeps running and the task is ticked off

### Requirement: Long cart lists
The cartridge list SHALL page when there are more carts than fit on the screen.

#### Scenario: Next page
- **WHEN** there are more than 15 carts and the player presses ">"
- **THEN** the next 15 carts are shown

### Requirement: Running KITE-32 carts
KITE OS SHALL show KITE-32 carts scaled to its screen, pass the mouse in KITE pixels and the buttons C (key C), D (key V) and START (Enter), and SHALL not treat mouse clicks as the A button on the KITE-32.

#### Scenario: Mouse
- **WHEN** the player clicks in the middle of a running KITE-32 cart
- **THEN** mouse_x() is about 160 and btn(A) stays false

### Requirement: Cart pages
A click on the cartridge list SHALL only pick carts shown on the current page.

#### Scenario: Below the list
- **WHEN** the player clicks below the last row shown
- **THEN** no cart is opened
