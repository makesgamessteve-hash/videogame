# creative-tools Specification

## Purpose

Defines the KITE-16 apps kids use to make the art, levels, sounds and music of their cartridges.

## Requirements

### Requirement: Sprite and animation editing
The Art app SHALL let the player paint 16×16 sprites of the cart's sheet with the KITE palette (pen, fill, eraser, colour picker, flip, clear), and the Anim app SHALL define animations as sprite lists with a speed in frames per second.

#### Scenario: Animated enemy
- **WHEN** a thing in cart.json names an animation
- **THEN** the Game Kit draws it cycling through that animation's frames

### Requirement: Level editing
The Level app SHALL let the player paint the cart's tile and thing characters onto a level and add new levels.

#### Scenario: New level
- **WHEN** the player adds a level
- **THEN** a walled level with a player start and an exit appears and is added to the cart's level list

### Requirement: Sound and music editing
The Sound app SHALL edit sound effects (waveform, pitch, slide, length, envelope) and synth instruments; the Music app SHALL edit songs as a piano roll with up to four tracks, tempo and instruments, and play them.

#### Scenario: Cart music
- **WHEN** a cart calls `music("theme")` while it runs
- **THEN** the song plays with the cart's instruments until the cart stops

### Requirement: Save everything
Saving SHALL write all of a cart's files to the player's own folder.

#### Scenario: Edited sample
- **WHEN** the player paints a sprite in a sample cart and saves
- **THEN** `my_<cart>` contains the new sprite sheet, levels, cart.json and code

### Requirement: Voxel editor and tracker
The KITE OS SHALL include a voxel editor (layers, preview, paint/erase/fill/mirror, frames, sizes up to 32, extrude from a sprite) and the music editor SHALL offer a tracker view next to the piano roll; the level editor SHALL let the player walk into the level in 3D.

#### Scenario: Extrude a sprite
- **WHEN** the player presses extrude with a sprite selected
- **THEN** the current frame becomes a 3D model of that sprite

#### Scenario: Peek in 3D
- **WHEN** the player presses 3D in the level editor
- **THEN** the game starts that level in first person
