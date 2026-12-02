# Spec Delta

## ADDED Requirements

### Requirement: KITE-32 apps
- A KITE Haskell cart MAY define `appStart :: Int -> w`, `appStep :: Pad -> w -> w` and `appDraw :: w -> [Shape]`, and optionally `appBest :: w -> Int`.
- The glue SHALL step the world once per frame with the buttons and mouse, draw its shapes, and save the best value.
- Constructors SHALL allow up to 16 fields.

#### Scenario: Wide game state
- **WHEN** a cart defines a constructor with 13 fields and partly applies it
- **THEN** it compiles and computes the same result as GHC
