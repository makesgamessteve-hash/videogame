# game-testing Specification

## Purpose

Defines automated, frame-accurate tests that play the real game headlessly.

## Requirements

### Requirement: Scenario tests
The engine SHALL run a scenario script alongside the real game loop that can wait a number of frames, inject input actions, inspect game state, take screenshots, and pass or fail the run.

#### Scenario: Walk to the desk
- **WHEN** a scenario holds `forward` for two seconds from the bedroom start
- **THEN** the player is at the desk and the KITE-16 prompt is visible

#### Scenario: Failing expectation
- **WHEN** a scenario's expectation fails
- **THEN** the engine exits with a non-zero status and prints the reason

### Requirement: Deterministic simulation
Headless runs SHALL be deterministic: the same scenario produces the same game state every run.

#### Scenario: Repeat
- **WHEN** the same scenario runs twice
- **THEN** the final player position is identical

### Requirement: Reading KITE memory in tests
Lua tests SHALL be able to read one word of a running KITE program's memory with `m:peek(addr)`, and an address outside memory SHALL raise an error.

#### Scenario: A bot reads bullets
- **WHEN** an assembler cart stores bullet positions in RAM
- **THEN** `m:peek` returns those values to the test bot
