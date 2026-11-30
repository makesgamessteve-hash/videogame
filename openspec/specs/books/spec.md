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

### Requirement: KITE Blocks book
The bookshelf SHALL contain a *KITE Blocks* book in English and German. It SHALL explain every block category with small examples.

#### Scenario: Read about blocks
- **WHEN** the player opens the KITE Blocks book
- **THEN** it explains events, player, looks, sound, control, variables, game and operator blocks

### Requirement: C and Scheme books
The bookshelf SHALL contain *KITE C* and *KITE Scheme* in English and German. Every example SHALL run on the KITE-16 and SHALL pass the real-language check.

#### Scenario: Examples are real
- **WHEN** the book examples are checked
- **THEN** C examples compile with gcc and Scheme examples load in chibi-scheme

### Requirement: Haskell book
The bookshelf SHALL contain *KITE Haskell* in English and German, covering functions and types, patterns, guards, lists, laziness, data types, the game hooks and the game world. Every example SHALL run on the KITE-16 and type-check with GHC.

#### Scenario: Examples are real
- **WHEN** the book examples are checked
- **THEN** each passes the in-game doc test and GHC
