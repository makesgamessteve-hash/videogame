# kite-lang-scheme Specification

## Purpose

Defines KITE Scheme, the R7RS-small subset of the KITE-16.

## Requirements

### Requirement: Real Scheme
KITE Scheme SHALL support define, lambda with closures, if, cond, case, and, or, when, unless, let, let*, letrec, named let, begin, set! and quote. Only #f SHALL be false, and programs SHALL load in a standard R7RS Scheme.

#### Scenario: Closures
- **WHEN** a function returns a lambda that changes a variable it captured
- **THEN** each call sees the updated value

#### Scenario: Truth
- **WHEN** a program tests 0 or '()
- **THEN** the test is true

### Requirement: Proper tail calls
Calls in tail position SHALL not grow the call stack, so loops written as recursion can run any number of times.

#### Scenario: Long loop
- **WHEN** a named let loops 10000 times
- **THEN** it finishes without a stack error
