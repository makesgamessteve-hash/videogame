# sprites-voxels Specification

## Purpose

Defines how 2D sprites and voxel models appear inside the 3D world.

## Requirements

### Requirement: Sprite billboards
Sprites SHALL be drawn as lit, camera-facing quads with transparent pixels cut out, and SHALL play frame animations.

#### Scenario: Animated enemy
- **WHEN** an animated sprite with 4 frames at 8 fps is shown for one second
- **THEN** every frame has been displayed twice

### Requirement: Voxel models
The engine SHALL load MagicaVoxel `.vox` files (including multi-frame files) and draw them as solid meshes with per-vertex ambient occlusion, merging coplanar faces of equal colour.

#### Scenario: Solid cube
- **WHEN** a 2×2×2 voxel model of one colour is meshed
- **THEN** the mesh has exactly 6 faces

#### Scenario: Broken file
- **WHEN** a `.vox` file is truncated or malformed
- **THEN** loading fails with an error and the game keeps running
