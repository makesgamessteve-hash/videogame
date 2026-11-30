# Spec Delta

## Purpose
Defines the in-game help books.

## ADDED Requirements

### Requirement: Haskell book
The bookshelf SHALL contain *KITE Haskell* in English and German, covering functions and types, patterns, guards, lists, laziness, data types, the game hooks and the game world. Every example SHALL run on the KITE-16 and type-check with GHC.

#### Scenario: Examples are real
- **WHEN** the book examples are checked
- **THEN** each passes the in-game doc test and GHC
