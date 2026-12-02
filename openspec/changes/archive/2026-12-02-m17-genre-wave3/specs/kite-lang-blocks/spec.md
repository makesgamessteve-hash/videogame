# Spec Delta

## ADDED Requirements

### Requirement: Text values in Blocks
Blocks SHALL have a text block that turns words, or the value of another block, into a value that can be kept in lists and variables.

#### Scenario: Text in a list
- **WHEN** a program adds text "p1" to a list
- **THEN** the Python has list.append("p1")

#### Scenario: A number as text
- **WHEN** the text block holds a number reporter
- **THEN** the Python has str(...)
