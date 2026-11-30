# kitenet Specification

## Purpose

Defines KITE-Net: the simulated, offline community where kids publish games and get feedback.

## Requirements

### Requirement: Publishing
A cart SHALL only be publishable when it has a level, an enemy, a boss and loot or an upgrade; published carts are played by the audience during the next night.

#### Scenario: Incomplete cart
- **WHEN** the player tries to publish a cart without a boss
- **THEN** publishing is refused and the checklist shows what is missing

### Requirement: Simulated audience
Virtual players with different play styles SHALL play the published cart in the real KITE-16 and SHALL turn what happened into star ratings and reviews; runtime errors SHALL become bug reports naming the line.

#### Scenario: Crashing cart
- **WHEN** a published cart divides by zero while being played
- **THEN** the next morning a review reports the bug with its line number

### Requirement: Rewards and shop
Reviews SHALL earn coins and followers; coins SHALL buy library packs, extra colours and room decorations.

#### Scenario: Buying a lava lamp
- **WHEN** the player buys the lava lamp
- **THEN** it appears in the bedroom and lights it

### Requirement: Offline and private
KITE-Net SHALL work without any network connection and SHALL never send data anywhere.

#### Scenario: No internet
- **WHEN** the game runs without a network
- **THEN** publishing, reviews and the shop work as usual
