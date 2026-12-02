# Spec Delta

## ADDED Requirements

### Requirement: Eight arguments for SYS and CALL
SYS and CALL SHALL pass up to 8 values, and no operand SHALL be silently dropped.

#### Scenario: sspr from assembler
- **WHEN** an assembler program calls SYS sspr with 8 values
- **THEN** sspr receives all 8
