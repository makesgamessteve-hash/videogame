# Spec Delta

## ADDED Requirements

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
