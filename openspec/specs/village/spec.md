# village Specification

## Purpose

Defines the outdoor village the player can walk around in.

## Requirements

### Requirement: Village district
The game SHALL offer a first-person village district (street, houses, park, pond and street lamps) that the player enters through the bedroom door and leaves through the same door.

#### Scenario: Walk outside
- **WHEN** the player uses the bedroom door by day
- **THEN** they stand in the village street and can walk back home through the door

#### Scenario: Solid ground and walls
- **WHEN** the player walks around the village
- **THEN** they stay on the ground and cannot walk through houses
