# Spec Delta

## Purpose
Defines stepping into a cartridge in first person.

## ADDED Requirements

### Requirement: Voxel things
A thing whose definition names a voxel model SHALL be drawn as that model (animated through its frames) instead of a sprite billboard.

#### Scenario: Voxel enemy
- **WHEN** a cart's enemy has a voxel model and the player enters the game
- **THEN** the enemy appears as the 3D model
