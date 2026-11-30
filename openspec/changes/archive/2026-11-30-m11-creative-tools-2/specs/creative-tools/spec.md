# Spec Delta

## Purpose
Defines the creative tools of the KITE OS.

## ADDED Requirements

### Requirement: Voxel editor and tracker
The KITE OS SHALL include a voxel editor (layers, preview, paint/erase/fill/mirror, frames, sizes up to 32, extrude from a sprite) and the music editor SHALL offer a tracker view next to the piano roll; the level editor SHALL let the player walk into the level in 3D.

#### Scenario: Extrude a sprite
- **WHEN** the player presses extrude with a sprite selected
- **THEN** the current frame becomes a 3D model of that sprite

#### Scenario: Peek in 3D
- **WHEN** the player presses 3D in the level editor
- **THEN** the game starts that level in first person
