# kite-lang-asm Specification

## Purpose

Defines KITE Assembler and the assembly view that shows what any program compiles to.

## Requirements

### Requirement: Assembler programs
The assembler SHALL accept labels, registers R0–R31, numbers, texts, the K16 instructions and the macros MOV, SYS, CALL, JEQ/JNE/JLT/JLE/JGT/JGE, LOAD/STORE, PUSH/POP, JSR/RTS, FRAME and HALT.

#### Scenario: Countdown
- **WHEN** a program loops `SYS print, R0` while subtracting 1 from R0 = 3
- **THEN** it prints 3, 2, 1

### Requirement: Show me the assembly
The KITE OS SHALL show the instruction listing of the current program, with labels and source line numbers.

#### Scenario: Python listing
- **WHEN** the player opens the assembly view of a Python cart
- **THEN** each function is listed with its instructions and the Python line each one came from

### Requirement: Eight arguments for SYS and CALL
SYS and CALL SHALL pass up to 8 values, and no operand SHALL be silently dropped.

#### Scenario: sspr from assembler
- **WHEN** an assembler program calls SYS sspr with 8 values
- **THEN** sspr receives all 8
