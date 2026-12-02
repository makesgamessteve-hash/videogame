# Spec Delta

## ADDED Requirements

### Requirement: Reading KITE memory in tests
Lua tests SHALL be able to read one word of a running KITE program's memory with `m:peek(addr)`, and an address outside memory SHALL raise an error.

#### Scenario: A bot reads bullets
- **WHEN** an assembler cart stores bullet positions in RAM
- **THEN** `m:peek` returns those values to the test bot
