# engine-runtime Specification

## Purpose

Defines how the engine starts, runs its frame loop, hands control to Lua scripts and presents a low-resolution image.

## Requirements

### Requirement: Script-driven game
The engine SHALL load `scripts/main.lua` from the data folder at startup and call its `update(dt)` function at a fixed 60 Hz and its `draw()` function once per presented frame.

#### Scenario: Fixed update rate
- **WHEN** the engine advances one simulated second
- **THEN** `update` was called exactly 60 times with `dt` equal to 1/60

#### Scenario: Missing script
- **WHEN** `scripts/main.lua` cannot be found
- **THEN** the engine reports a readable error and exits with a non-zero status

### Requirement: Low-resolution presentation
The engine SHALL render the 3D scene into an internal target of 480×270 pixels by default and scale it to the window with nearest-neighbor filtering, preserving the aspect ratio.

#### Scenario: Window larger than internal resolution
- **WHEN** the window is 1920×1080
- **THEN** each internal pixel covers a 4×4 block of window pixels

#### Scenario: Different aspect ratio
- **WHEN** the window is 1000×1000
- **THEN** the image is letterboxed to 16:9 and not stretched

### Requirement: Headless mode
The engine SHALL support a headless mode that runs a given number of frames, or a test script, without opening a visible window, and exits with status 0 only if no script error occurred.

#### Scenario: Smoke run
- **WHEN** the engine is started with `--headless --frames 120`
- **THEN** it runs 120 updates and exits with status 0
