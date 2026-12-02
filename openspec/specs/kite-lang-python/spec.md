# kite-lang-python Specification

## Purpose

Defines KITE Python, a safe subset of Python 3 that kids can learn in the game and use outside it.

## Requirements

### Requirement: Real subset
Every program accepted by KITE Python SHALL also be valid Python 3 syntax, and SHALL behave the same for the supported features (numbers, strings, lists, dicts, functions, if/elif/else, while, for, f-strings).

#### Scenario: Floor division
- **WHEN** a program prints `-7 // 2` and `-7 % 2`
- **THEN** it prints `-4` and `1`, as Python does

### Requirement: Friendly errors
Compile and runtime errors SHALL name the line and explain the problem in plain words.

#### Scenario: Unknown name
- **WHEN** a program uses a variable that was never set
- **THEN** the error says the computer doesn't know that name yet, with its line number

#### Scenario: Unsupported feature
- **WHEN** a program uses `class`
- **THEN** the error says that `class` is not supported in KITE Python yet

### Requirement: Conditional expressions
`a if c else b` SHALL evaluate only the chosen side.

#### Scenario: The other side is not run
- **WHEN** a program evaluates `1 if True else boom()`
- **THEN** boom is never called
