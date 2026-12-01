# Spec Delta

## ADDED Requirements

### Requirement: KITE-32 model
A cart with `"machine": "kite32"` SHALL run on a 320×180 screen with 64 colours and a budget of 2,000,000 instructions per frame; every other cart SHALL run exactly as before on the KITE-16.

#### Scenario: Screen size
- **WHEN** a KITE-32 cart prints SCREEN_W and SCREEN_H
- **THEN** it prints 320 and 180, and a KITE-16 cart booted afterwards prints 240

### Requirement: Saves and texts
`save(key, value)` and `load(key, default)` SHALL keep values per cart between plays, and `tr(key)` SHALL return the cart's text in the player's language, falling back to English and then to the key.

#### Scenario: High score
- **WHEN** a cart saves "best" and is started again
- **THEN** load("best") returns the saved value

### Requirement: Raycaster chip
The KITE-32 SHALL draw a map of letters in first person with textured walls, floors and ceilings, sliding doors, billboard sprites hidden behind walls, and fog, and SHALL measure distances with r3_ray.

#### Scenario: Door
- **WHEN** a door is half open and a ray passes through its open half
- **THEN** the ray continues to the wall behind it

### Requirement: Vector chip
The KITE-32 SHALL draw cart-built triangle meshes flat shaded with hidden surfaces removed, as wireframes on request, plus 3D lines and points, and SHALL report where a point lands on screen.

#### Scenario: Behind the camera
- **WHEN** a point lies behind the camera
- **THEN** v3_sx returns -1
