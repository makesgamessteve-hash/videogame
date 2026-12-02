# Spec Delta

## ADDED Requirements

### Requirement: Genre games
The cartridge library SHALL include genre games on the KITE-32. Each game SHALL:
- be original;
- be playable for 15–45 minutes;
- have EN/DE text and art drawn by a script in the repository;
- have a test bot that completes it by pressing buttons.

Wave 1 SHALL cover farming, action RPG, first-person shooter, platformer, squad tactics, 4X strategy and space combat.

#### Scenario: A bot finishes a game
- **WHEN** a genre game's bot plays it in the tests
- **THEN** the game reaches its winning end within the frame limit

#### Scenario: Gore switch
- **WHEN** GORE is off
- **THEN** no genre game draws blood or gore
