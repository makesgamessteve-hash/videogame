# Spec Delta

## Purpose
Defines the KITE-16 virtual CPU.

## ADDED Requirements

### Requirement: Lazy values
The VM SHALL support lazy values that run their computation the first time they are forced, remember the result, and report a value that needs itself as an endless loop.

#### Scenario: Forced once
- **WHEN** a lazy value is forced twice
- **THEN** its computation runs once

#### Scenario: Self-reference
- **WHEN** a lazy value needs itself to be computed
- **THEN** the KITE stops with a friendly endless-loop message
