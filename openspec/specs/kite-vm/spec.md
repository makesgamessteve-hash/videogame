# kite-vm Specification

## Purpose

Defines the KITE-16 virtual CPU that runs every cartridge safely, whatever language it was written in.

## Requirements

### Requirement: Safe execution
Programs SHALL run in a sandbox without access to the host, with a memory limit and an instruction budget per frame; exceeding a limit SHALL stop the program with a friendly message instead of freezing or crashing the game.

#### Scenario: Endless loop
- **WHEN** a cart runs `while True: pass`
- **THEN** it stops within one frame with a message that the program takes too long

#### Scenario: Runaway memory
- **WHEN** a cart keeps appending to a list
- **THEN** it stops with "Out of memory" and the game keeps running

### Requirement: Video memory
Writing a colour number to addresses 0x8000 + y·240 + x SHALL set that pixel of the KITE screen.

#### Scenario: Poke a pixel
- **WHEN** an assembler program stores 8 at address 32768
- **THEN** the top-left pixel shows palette colour 8

### Requirement: Closures and tail calls
The VM SHALL support function values that carry captured values, a jump that only treats the false value as false, and a tail call that reuses the current frame.

#### Scenario: Captured value
- **WHEN** a closure is created with a captured value and called later
- **THEN** it can read that value

#### Scenario: Tail call
- **WHEN** a function tail-calls itself many times
- **THEN** the number of frames stays the same

### Requirement: Lazy values
The VM SHALL support lazy values that run their computation the first time they are forced, remember the result, and report a value that needs itself as an endless loop.

#### Scenario: Forced once
- **WHEN** a lazy value is forced twice
- **THEN** its computation runs once

#### Scenario: Self-reference
- **WHEN** a lazy value needs itself to be computed
- **THEN** the KITE stops with a friendly endless-loop message
