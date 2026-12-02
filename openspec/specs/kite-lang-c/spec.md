# kite-lang-c Specification

## Purpose

Defines KITE C, the safe C99 subset that the KITE-16 compiles and runs.

## Requirements

### Requirement: Real C
KITE C programs SHALL compile with a standard C99 compiler against `kite.h`, and SHALL behave as in C: integer division and remainder truncate, implicit numeric conversions apply, and structs are reached through pointers.

#### Scenario: Integer maths
- **WHEN** a program computes -7 / 2 and -7 % 2 with ints
- **THEN** the results are -3 and -1

#### Scenario: Fidelity
- **WHEN** CI checks the sample carts and book examples
- **THEN** each compiles with gcc -std=c99 -Werror against kite.h

### Requirement: Safety
KITE C SHALL check every array position, SHALL reject pointer arithmetic, malloc and whole-struct copies with a friendly message, and SHALL only allow `#include "kite.h"`.

#### Scenario: Out of bounds
- **WHEN** a program reads a[-1] or a[n] of an array of n elements
- **THEN** it stops with an error that names the position

#### Scenario: Struct copy
- **WHEN** a program assigns one struct variable to another
- **THEN** the compiler suggests using a pointer or setting each field

### Requirement: Room for big programs
- KITE C SHALL accept programs with up to 1024 names (globals, functions and constants).
- It SHALL keep struct fields correct however many texts the program holds.
- Where a field name cannot be encoded, it SHALL stop with "This program uses too many different names" instead of compiling wrong code.

#### Scenario: Hundreds of names
- **WHEN** a program declares 600 globals
- **THEN** it compiles and runs; past 1024 names the compiler says "Too many names in this program"

#### Scenario: Structs after many texts
- **WHEN** a struct is declared, then 300 texts, then an array of that struct
- **THEN** its fields read and write correctly
