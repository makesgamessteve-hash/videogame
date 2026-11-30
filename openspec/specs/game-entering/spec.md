# game-entering Specification

## Purpose

Defines how the player steps into a running cartridge and plays it in first person.

## Requirements

### Requirement: Same game, new view
Entering a cart SHALL show the cart's current level as a 3D world built from its tiles and sprites, while the cart's own code and the Game Kit keep simulating it.

#### Scenario: Walls from tiles
- **WHEN** a level row contains solid tiles
- **THEN** walls stand there in 3D, textured with those tiles' sprites

#### Scenario: Cart logic still applies
- **WHEN** the player picks up a coin inside the 3D world
- **THEN** the cart's score goes up exactly as in the 2D game

### Requirement: First-person controls
The player SHALL move and look in first person (keyboard/mouse, gamepad or touch), and the A action SHALL use the Patch Wand in the direction the player looks.

#### Scenario: Wand hits an enemy
- **WHEN** the player faces an enemy close by and uses the wand
- **THEN** the enemy is hurt as by the cart's own attack

### Requirement: Leaving
The player SHALL be able to leave the game at any time; winning the cart, or the cart crashing, also brings the player back with a message.

#### Scenario: Crash inside
- **WHEN** the cart has a runtime error while the player is inside
- **THEN** the player is returned and told the line and the problem

### Requirement: Voxel things
A thing whose definition names a voxel model SHALL be drawn as that model (animated through its frames) instead of a sprite billboard.

#### Scenario: Voxel enemy
- **WHEN** a cart's enemy has a voxel model and the player enters the game
- **THEN** the enemy appears as the 3D model
