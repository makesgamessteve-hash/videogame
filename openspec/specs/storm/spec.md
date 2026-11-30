# storm Specification

## Purpose

Defines the magic storm night: who comes out of the rifts and how the player fixes them.

## Requirements

### Requirement: Storm director budget
The storm director SHALL build each night from the enemies and bosses of the player's published games and the built-in carts, and SHALL normalize every design to a difficulty budget so that no cart can make the night unfair.

#### Scenario: Wild stats
- **WHEN** a published game has an enemy with huge or invalid hit points or speed
- **THEN** its glitchling gets clamped stats within the village range

#### Scenario: Budget
- **WHEN** a night is planned for a storm level
- **THEN** the regular glitchlings fit that level's budget and there is one boss

### Requirement: Gentle combat
Glitchlings SHALL chase the player and cost one heart on contact. The Patch Wand SHALL fix the glitchlings in front of the player. Running out of hearts SHALL only return the player to the start of the street with full hearts.

#### Scenario: Fixing a glitchling
- **WHEN** the player swings the wand at a glitchling in front of them until its hit points run out
- **THEN** it bursts into confetti and goes home

#### Scenario: Fainting
- **WHEN** the player loses all hearts
- **THEN** they wake at the street's start with full hearts and the storm continues

#### Scenario: Winning
- **WHEN** all glitchlings and the boss are fixed
- **THEN** the storm calms and the player returns home

### Requirement: District hazards
Storms SHALL use the district's rifts. In the park, glowing tiles cost one heart at most once per second; at the river, the water rises during the night.

#### Scenario: Glowing tiles
- **WHEN** the player stands on a glowing tile in the park storm
- **THEN** they lose one heart and get a second to hop off

### Requirement: The Big Glitch
The square storm's boss SHALL be the Big Glitch: bigger and tougher than other bosses, and drawn like a boss from the player's games.

#### Scenario: Finale boss
- **WHEN** the waves on the square are fixed
- **THEN** the Big Glitch comes out of the big rift
