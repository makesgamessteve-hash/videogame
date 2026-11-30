# ui-2d Specification

## Purpose

Defines drawing of 2D images, rectangles and text on top of the 3D view, used for HUD, menus and touch controls.

## Requirements

### Requirement: Bitmap text
The engine SHALL draw UTF-8 text with a pixel font that covers all characters needed for English and German (including ä, ö, ü, Ä, Ö, Ü, ß), and SHALL report the width of a text in pixels.

#### Scenario: German umlauts
- **WHEN** the text "Größe" is drawn
- **THEN** every character is shown with its own glyph and no replacement character

#### Scenario: Unsupported character
- **WHEN** a character outside the font is drawn
- **THEN** a visible replacement glyph is shown

### Requirement: 2D layer over 3D
2D drawing SHALL appear on top of the 3D scene in the order it was submitted and SHALL use the internal resolution's pixel coordinates.

#### Scenario: HUD over scene
- **WHEN** a rectangle is drawn at the screen centre
- **THEN** it covers the 3D scene behind it
