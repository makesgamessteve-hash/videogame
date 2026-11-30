# Spec Delta

## ADDED Requirements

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
