# Spec Delta

## ADDED Requirements

### Requirement: Graphics choice
The player SHALL be able to choose between "Beautiful" (high tier) and "Fast" (mobile tier: no SSAO, light shafts or lamp shadows), and the choice SHALL be kept.

#### Scenario: Slow computer
- **WHEN** the player picks "Fast"
- **THEN** the game renders with the mobile tier from then on, also after a restart
