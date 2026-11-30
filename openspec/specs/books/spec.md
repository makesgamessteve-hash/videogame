# books Specification

## Purpose

Defines the books on the bedroom shelf: the KITE-16's online help, available in English and German.

## Requirements

### Requirement: Readable, searchable books
The reader SHALL show the books of the current language as two-page spreads and SHALL search all of them for words, ignoring upper/lower case including German umlauts.

#### Scenario: Search
- **WHEN** the player searches for "frame"
- **THEN** a list of matching pages appears and choosing one opens that page

### Requirement: Runnable examples
Every code example SHALL have a "Try it" button that opens it in the KITE-16 code editor, and every example in every language SHALL compile and run without errors (checked automatically).

#### Scenario: Try it
- **WHEN** the player presses "Try it" under an example
- **THEN** the KITE-16 opens a playground with exactly that code, ready to run

### Requirement: Same books in both languages
The English and German editions SHALL contain the same books with the same examples.

#### Scenario: Missing translation
- **WHEN** a book exists in English but its German edition has fewer examples
- **THEN** the automated tests fail
