# story-campaign Specification

## Purpose

Defines the story beats that move the campaign forward.

## Requirements

### Requirement: Night 1 lightning
On the first night, going to bed SHALL trigger the lightning strike, pull the player into a game in first person, and afterwards the player SHALL wake up on day 2 with the Patch Wand and the ability to enter games from the KITE-16.

#### Scenario: First night
- **WHEN** the player goes to bed on day 1
- **THEN** lightning strikes, the player plays a game from the inside, and wakes up on day 2 able to enter games

#### Scenario: Later nights
- **WHEN** the player goes to bed on any later day
- **THEN** the night passes normally with KITE-Net reviews

### Requirement: Storm night
From day 4 on, after the lightning night, going to bed SHALL start the magic storm in the village until the player wins it once.

#### Scenario: Storm arrives
- **WHEN** the player goes to bed on day 4 or later and has not yet won the storm
- **THEN** the storm night starts outside

#### Scenario: Storm won
- **WHEN** the player has won the storm
- **THEN** later nights pass normally

### Requirement: Day 1 with Blocks
On day 1 the story SHALL point the player to the Blocks version of Pixel Garden and the KITE Blocks book.

#### Scenario: First steps
- **WHEN** a new game starts
- **THEN** the welcome text points to Pixel Garden in Blocks
