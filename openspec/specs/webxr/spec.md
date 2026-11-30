# webxr Specification

## Purpose

Defines playing Byte Storm in a VR headset in the web build.

## Requirements

### Requirement: Enter VR
When the browser supports immersive VR, the web build SHALL show an "Enter VR" button. In a VR session the game SHALL render the same scene once per eye, and SHALL map controller sticks, trigger and buttons onto the gamepad actions, so the player can walk, enter games and fight.

#### Scenario: Headset present
- **WHEN** the browser reports immersive-vr support and the player presses Enter VR
- **THEN** the game renders stereo frames driven by the headset without errors

#### Scenario: No headset
- **WHEN** the browser has no WebXR support
- **THEN** no VR button is shown and the game runs normally
