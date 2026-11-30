# Spec Delta

## Purpose
Defines how player-facing text is localized.

## ADDED Requirements

### Requirement: Translated error messages
When the game language is German, error messages from the KITE-16 compilers and VM SHALL be shown in German where a translation exists, and in English otherwise.

#### Scenario: German error
- **WHEN** a German player forgets a ';' in C
- **THEN** the KITE shows "Hier fehlt ';'"
