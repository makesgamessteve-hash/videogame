# Spec Delta

## ADDED Requirements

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
