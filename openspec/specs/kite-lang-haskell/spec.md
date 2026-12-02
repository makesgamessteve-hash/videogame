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

### Requirement: KITE-32 apps
- A KITE Haskell cart MAY define `appStart :: Int -> w`, `appStep :: Pad -> w -> w` and `appDraw :: w -> [Shape]`, and optionally `appBest :: w -> Int`.
- The glue SHALL step the world once per frame with the buttons and mouse, draw its shapes, and save the best value.
- Constructors SHALL allow up to 16 fields.

#### Scenario: Wide game state
- **WHEN** a cart defines a constructor with 13 fields and partly applies it
- **THEN** it compiles and computes the same result as GHC

### Requirement: Long loops and arrays
- KITE Haskell SHALL run `sum`, `foldl`, `length`, `any`, `all`, `elem`, `and` and `or` over long lists without running out of stack, because `seq`, `&&` and `||` keep tail calls.
- `import Data.Array` SHALL provide `listArray`, `!`, `//`, `bounds` and `elems` with Int indices, printing like GHC.

#### Scenario: Summing a long list
- **WHEN** a program sums a list of 10000 numbers
- **THEN** it prints the same result as GHC

### Requirement: App sounds and phrases
KITE-32 Haskell apps SHALL be able to draw `Phrase` shapes (translated `@key` parts joined with plain text) and play `Tone` sounds.

#### Scenario: A translated phrase
- **WHEN** an app draws Phrase ["@gold", ": 5"]
- **THEN** the player sees the cart's word for gold in their language, then ": 5"

### Requirement: Sprite strips
KITE-32 Haskell apps SHALL be able to draw a `Strip [Int] x y` shape: sprites 16 px apart in a row, skipping negative numbers and ones off the screen.

#### Scenario: A map row
- **WHEN** an app draws Strip [3, -1, 4] 0 0
- **THEN** sprite 3 is at x 0, nothing at x 16, and sprite 4 at x 32
