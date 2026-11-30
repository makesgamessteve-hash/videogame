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

### Requirement: Willowbrook districts
Besides the street, the village SHALL have a park, a river with a bridge, a clock tower and a square with a fountain and a big screen, inside 64 × 52 m. Each district SHALL have its own rifts and a start position for storm nights.

#### Scenario: Crossing the river
- **WHEN** the player walks to the river
- **THEN** only the bridge leads across

### Requirement: Neighbours
Six neighbours SHALL stand in the village by day. Talking to one SHALL show a line in the player's language that changes before the storms, during them, and after the festival.

#### Scenario: Talking to Mo
- **WHEN** the player stands next to Mo on day 1 and presses the interact key
- **THEN** Mo says a day-1 line
