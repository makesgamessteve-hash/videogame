# Spec Delta

## ADDED Requirements

### Requirement: Running KITE-32 carts
KITE OS SHALL show KITE-32 carts scaled to its screen, pass the mouse in KITE pixels and the buttons C (key C), D (key V) and START (Enter), and SHALL not treat mouse clicks as the A button on the KITE-32.

#### Scenario: Mouse
- **WHEN** the player clicks in the middle of a running KITE-32 cart
- **THEN** mouse_x() is about 160 and btn(A) stays false

### Requirement: Cart pages
A click on the cartridge list SHALL only pick carts shown on the current page.

#### Scenario: Below the list
- **WHEN** the player clicks below the last row shown
- **THEN** no cart is opened
