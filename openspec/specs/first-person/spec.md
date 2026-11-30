# first-person Specification

## Purpose

Defines how the player moves through the 3D world in first person and interacts with objects.

## Requirements

### Requirement: Walk and look
The player SHALL walk, look around and be blocked by walls and furniture.

#### Scenario: Wall
- **WHEN** the player walks into a wall
- **THEN** the player stops at the wall (or slides along it) and never passes through

### Requirement: Interaction prompt
When the player looks at an interactive object within reach, the game SHALL show a prompt in the current language, and pressing interact SHALL trigger the object.

#### Scenario: KITE-16 desk
- **WHEN** the player stands at the desk and looks at the computer
- **THEN** a prompt to use the KITE-16 is shown
