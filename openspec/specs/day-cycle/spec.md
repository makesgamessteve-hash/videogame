# day-cycle Specification

## Purpose

Defines how in-game days pass: time moves on only when the player goes to bed.

## Requirements

### Requirement: Sleeping
Going to bed SHALL run the night (the audience plays the day's published games, with a visible progress screen) and SHALL start the next day in the morning with a summary of new reviews.

#### Scenario: A night with a published game
- **WHEN** the player published one game and goes to bed
- **THEN** they wake up on the next day and are told how many new reviews arrived
