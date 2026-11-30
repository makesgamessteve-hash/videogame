# inventory-loot Specification

## Purpose

Defines the backpack that carries upgrades between games and how it is kept fair.

## Requirements

### Requirement: Loot crosses worlds
Upgrades collected inside a game SHALL be stored in the backpack and SHALL give their bonus in every game the player enters afterwards.

#### Scenario: Speed boots
- **WHEN** the player found speed boots in one game and enters another
- **THEN** the player is faster there too

### Requirement: Power normalizer
Each upgrade SHALL be clamped to its stat's limit and the total bonus per stat SHALL be capped, whatever numbers a cart uses.

#### Scenario: Cheesy upgrade
- **WHEN** a cart gives an upgrade of speed +50
- **THEN** the backpack stores at most +0.5 and the total speed bonus never exceeds +1
