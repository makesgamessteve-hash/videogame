# asset-generators Specification

## Purpose

Defines how game assets are produced reproducibly by scripts in the repository.

## Requirements

### Requirement: Reproducible generators
Asset generators SHALL be Lua scripts run by the engine's tool mode and SHALL produce identical files for identical seeds.

#### Scenario: Regenerate
- **WHEN** the texture generator runs twice with the same seed
- **THEN** the output files are byte-identical

### Requirement: Licensed output
Every generated asset SHALL be listed in a credits manifest that states the CC BY 4.0 license.

#### Scenario: New texture
- **WHEN** a generator writes a new texture
- **THEN** the manifest lists it and the license check passes
