# localization Specification

## Purpose

Defines how all player-facing text is provided in English and German.

## Requirements

### Requirement: Two complete languages
Every player-facing text SHALL exist in English and German, looked up by key, with placeholders filled at runtime.

#### Scenario: Missing translation
- **WHEN** a key exists in one language file but not the other
- **THEN** the automated tests fail

#### Scenario: Placeholder
- **WHEN** the text for `hud.coins` is requested with `{n=3}`
- **THEN** the number 3 appears in the text

### Requirement: Language selection
The game SHALL start in the system language when it is German or English (English otherwise) and SHALL allow switching languages at runtime.

#### Scenario: German system
- **WHEN** the operating system's preferred language is German
- **THEN** the game starts in German

### Requirement: Translated error messages
When the game language is German, error messages from the KITE-16 compilers and VM SHALL be shown in German where a translation exists, and in English otherwise.

#### Scenario: German error
- **WHEN** a German player forgets a ';' in C
- **THEN** the KITE shows "Hier fehlt ';'"

### Requirement: Matching placeholders
Every text SHALL use the same `{placeholders}` in English and German, and long texts SHALL wrap on screen instead of running off it.

#### Scenario: A long German message
- **WHEN** a message is wider than the screen
- **THEN** it is shown on several centered lines
