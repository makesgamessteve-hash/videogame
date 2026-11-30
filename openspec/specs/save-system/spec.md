# save-system Specification

## Purpose

Defines how game progress is stored between sessions on desktop and the web.

## Requirements

### Requirement: Persistent saves
The game SHALL write and read named saves in the user's data folder on desktop and in browser storage on the web, so they survive restarts and page reloads.

#### Scenario: Round trip
- **WHEN** a save is written and the game is restarted
- **THEN** reading the save returns the same data

### Requirement: Safe save names
Save names SHALL consist only of lowercase letters, digits, `-` and `_`; other names SHALL be rejected without touching the file system.

#### Scenario: Path escape attempt
- **WHEN** a script tries to write a save named `../evil`
- **THEN** the write is rejected
