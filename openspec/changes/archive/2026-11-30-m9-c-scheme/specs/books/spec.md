# Spec Delta

## Purpose
Defines the in-game help books.

## ADDED Requirements

### Requirement: C and Scheme books
The bookshelf SHALL contain *KITE C* and *KITE Scheme* in English and German. Every example SHALL run on the KITE-16 and SHALL pass the real-language check.

#### Scenario: Examples are real
- **WHEN** the book examples are checked
- **THEN** C examples compile with gcc and Scheme examples load in chibi-scheme
