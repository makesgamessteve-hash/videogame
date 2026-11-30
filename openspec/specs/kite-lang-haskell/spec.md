# kite-lang-haskell Specification

## Purpose

Defines KITE Haskell, the lazy and typed Haskell 2010 subset of the KITE-16.

## Requirements

### Requirement: Real Haskell
KITE Haskell programs SHALL type-check with a standard Haskell compiler, and SHALL compute the same values that it computes.

#### Scenario: Same answers as GHC
- **WHEN** the oracle program is run on the KITE and with GHC
- **THEN** both print exactly the same text

### Requirement: Type inference
The compiler SHALL infer types (Hindley-Milner), check type signatures, and report type errors in kid-friendly words.

#### Scenario: Wrong type
- **WHEN** a function declared as Int returns True
- **THEN** the KITE says it expected Int but got Bool

### Requirement: Laziness
Values SHALL be computed only when needed and at most once, so infinite lists can be used.

#### Scenario: Infinite list
- **WHEN** a program takes the first 5 primes from an infinite sieve
- **THEN** it finishes and shows [2,3,5,7,11]

### Requirement: Pure game hooks
A Haskell cart SHALL interact with the Game Kit only through typed pure hooks (start, enemy, collect, defeat, picture, and initial/step/view), and the compiler SHALL check their types.

#### Scenario: Wrong hook type
- **WHEN** a cart defines start with a type other than Int -> [Effect]
- **THEN** the compiler names the expected type
