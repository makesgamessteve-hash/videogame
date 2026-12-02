# Spec Delta

## ADDED Requirements

### Requirement: Conditional expressions
`a if c else b` SHALL evaluate only the chosen side.

#### Scenario: The other side is not run
- **WHEN** a program evaluates `1 if True else boom()`
- **THEN** boom is never called
