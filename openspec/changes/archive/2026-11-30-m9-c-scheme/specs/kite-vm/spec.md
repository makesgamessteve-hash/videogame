# Spec Delta

## Purpose
Defines the KITE-16 virtual CPU.

## ADDED Requirements

### Requirement: Closures and tail calls
The VM SHALL support function values that carry captured values, a jump that only treats the false value as false, and a tail call that reuses the current frame.

#### Scenario: Captured value
- **WHEN** a closure is created with a captured value and called later
- **THEN** it can read that value

#### Scenario: Tail call
- **WHEN** a function tail-calls itself many times
- **THEN** the number of frames stays the same
