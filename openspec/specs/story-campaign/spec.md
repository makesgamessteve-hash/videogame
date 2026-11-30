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
- **WHEN** the player goes to bed on a day whose night was already lived, or after the festival
- **THEN** the night passes normally with KITE-Net reviews

### Requirement: Storm night
Days 4 to 7 SHALL each end with a storm night in one district (street, park, river, clock tower). Going to bed starts the storm, the player goes outside to win it, and the next night follows the campaign.

#### Scenario: Storm arrives
- **WHEN** the player goes to bed on day 5
- **THEN** the storm waits in the park and going outside starts it there

#### Scenario: Storm won
- **WHEN** the player has won tonight's storm
- **THEN** the player sleeps and wakes up on the next day

### Requirement: Day 1 with Blocks
On day 1 the story SHALL point the player to the Blocks version of Pixel Garden and the KITE Blocks book.

#### Scenario: First steps
- **WHEN** a new game starts
- **THEN** the welcome text points to Pixel Garden in Blocks

### Requirement: Nine days
The campaign SHALL have nine days. Each day has a call from Grandma Ada or Mo, tasks that the KITE ticks off from what the player does, and a night. Tasks SHALL never block the next night.

#### Scenario: A task done by playing
- **WHEN** the player runs a C cart on day 5
- **THEN** the task "Run a C game" is ticked off and a note appears

### Requirement: Dream nights
On day 2 the night SHALL pull the player into a sample game, and on day 3 into their newest published game (or a sample when there is none).

#### Scenario: Own game
- **WHEN** the player has published a game and goes to bed on day 3
- **THEN** they play that game from the inside and wake up on day 4

### Requirement: Finale and festival
On day 8 the night SHALL pull the player into their newest game, then wake them for the Big Glitch on the square. On day 9 the festival SHALL roll fireworks and credits that list the player's published games. Afterwards the game is a sandbox.

#### Scenario: Festival
- **WHEN** the player goes to bed on day 9
- **THEN** the credits roll with their games, and the next morning the story is finished

### Requirement: Challenges and trophies
Mo's challenges SHALL reward coins once, and trophies SHALL be kept on a shelf in the Messages app, also across New Game+.

#### Scenario: Three languages
- **WHEN** the player has run games in Blocks, Python and C
- **THEN** the "Three languages" challenge pays 20 coins once

### Requirement: New Game+ and teacher mode
After the festival, New Game+ SHALL restart the story on day 1 keeping carts, coins and trophies. Behind a maths question, teacher mode SHALL open game entering and allow choosing any day.

#### Scenario: Teacher picks a day
- **WHEN** a grown-up answers the question and picks day 6
- **THEN** that day's night (the river storm) comes next
