# Spec Delta

## ADDED Requirements

### Requirement: Sprite strips
KITE-32 Haskell apps SHALL be able to draw a `Strip [Int] x y` shape: sprites 16 px apart in a row, skipping negative numbers and ones off the screen.

#### Scenario: A map row
- **WHEN** an app draws Strip [3, -1, 4] 0 0
- **THEN** sprite 3 is at x 0, nothing at x 16, and sprite 4 at x 32
