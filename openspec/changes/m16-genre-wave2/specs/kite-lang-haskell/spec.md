# Spec Delta

## ADDED Requirements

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
