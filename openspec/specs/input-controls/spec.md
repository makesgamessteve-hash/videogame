# input-controls Specification

## Purpose

Defines how player input from keyboard, mouse, gamepad and touch screens reaches the game as named actions.

## Requirements

### Requirement: Named actions
The game SHALL read input through named actions (for example `forward`, `jump`, `interact`) whose bindings to keys, buttons and axes are defined in data files.

#### Scenario: Keyboard and gamepad drive the same action
- **WHEN** the player presses W on the keyboard or pushes the gamepad's left stick forward
- **THEN** the `forward` action is active

#### Scenario: Pressed only once
- **WHEN** the interact key is held down for several simulation steps
- **THEN** `interact` reports "pressed" only in the first step

### Requirement: Automatic touch mode
The game SHALL switch to on-screen touch controls when touch input is received and back to keyboard/mouse controls when keyboard, mouse or gamepad input is received.

#### Scenario: Phone browser
- **WHEN** the player touches the screen
- **THEN** a virtual movement stick, a look area and action buttons are shown and work

#### Scenario: Back to the keyboard
- **WHEN** a key is pressed while touch mode is active
- **THEN** the on-screen controls are hidden

### Requirement: Context touch labels
On touch screens, the on-screen Use button SHALL be labelled with what it does in the current mode, for example "Wand" in the 3D game modes.

#### Scenario: Wand label
- **WHEN** a touch player is inside a game or outside in the village away from the door
- **THEN** the Use button reads "Wand" (German: "Stab")

### Requirement: Accessibility settings
A Settings app SHALL offer language, softer flashes, look speed, inverted up/down and relaxed storms (more hearts, slower glitchlings). Settings are kept apart from story progress.

#### Scenario: Softer flashes
- **WHEN** "Softer flashes" is on
- **THEN** lightning, storm and damage flashes are drawn at a quarter of their strength
