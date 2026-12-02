# Spec Delta

## ADDED Requirements

### Requirement: Cart saves keep their shape
A cart save SHALL write an empty KITE list as a JSON array, so it loads back as a list, not as a dict.

#### Scenario: Empty list
- **WHEN** a cart calls save("bag", []) and its save is written
- **THEN** the file holds "bag":[]
