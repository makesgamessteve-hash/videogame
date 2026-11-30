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

### Requirement: VR comfort
In VR, turning with the right stick SHALL happen in 30 degree steps by default, and the edges of the view SHALL darken while the player moves. Both can be switched off in Settings.

#### Scenario: Snap turn
- **WHEN** a VR player flicks the right stick to the right
- **THEN** the view turns 30 degrees once, and again only after the stick returns

### Requirement: KITE with controllers
The KITE SHALL be usable with VR controllers and gamepads: the stick moves an arrow cursor, A clicks, B goes back, and the code editor shows the on-screen keyboard.

#### Scenario: Typing in VR
- **WHEN** a VR player opens the code editor
- **THEN** the on-screen keyboard appears and keys are pressed with the cursor and A
