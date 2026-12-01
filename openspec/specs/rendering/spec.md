# rendering Specification

## Purpose

Defines how the 3D world is lit and rendered: realistic light, shadows, atmosphere and effects at a deliberately low internal resolution.

## Requirements

### Requirement: Physically based lighting with shadows
The renderer SHALL shade surfaces with roughness/metalness materials lit by a sun or moon and point lights, SHALL cast shadows from the sun/moon and from one chosen point light, and SHALL darken creases with ambient occlusion.

#### Scenario: Lamp shadow
- **WHEN** an object stands between the desk lamp and the wall
- **THEN** the wall behind it is darker than the lit wall next to it

### Requirement: Atmosphere
The renderer SHALL draw a sky that changes with time of day (including sun, moon and stars), height fog, and light shafts from the sun or moon.

#### Scenario: Night
- **WHEN** the time of day is midnight
- **THEN** the sky is dark with stars and the moon lights the scene

### Requirement: Fire, smoke, rain and water
The renderer SHALL draw particle effects for fire, smoke, sparks, rain and magic, and water surfaces that move, reflect the sky and show what is beneath them.

#### Scenario: Candle
- **WHEN** a fire emitter burns for one second
- **THEN** glowing particles rise and fade, and nearby surfaces are lit

### Requirement: Quality tiers
The renderer SHALL offer a reduced-cost tier for phones and VR that keeps the scene readable while disabling expensive passes.

#### Scenario: Mobile tier
- **WHEN** the mobile tier is selected
- **THEN** SSAO, volumetric light and point-light shadows are off and the frame still renders lit and fogged

### Requirement: Graphics choice
The player SHALL be able to choose between "Beautiful" (high tier) and "Fast" (mobile tier: no SSAO, light shafts or lamp shadows), and the choice SHALL be kept.

#### Scenario: Slow computer
- **WHEN** the player picks "Fast"
- **THEN** the game renders with the mobile tier from then on, also after a restart

### Requirement: Gore switch
Settings SHALL have a "Blood and gore" option, on by default, that carts read as GORE before drawing blood or gore.

#### Scenario: Switched off
- **WHEN** the player switches "Blood and gore" off
- **THEN** every cart started afterwards sees GORE as false
