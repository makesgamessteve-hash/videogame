# cart-sharing Specification

## Purpose

Defines how players share carts as files, and the gallery of shared carts.

## Requirements

### Requirement: Cart files
A cart SHALL export to one `.kitecart` file that holds all of its files, and SHALL import from such a file into the player's carts under a name that is not taken yet.

#### Scenario: Export and import
- **WHEN** a player exports a cart and imports the file again
- **THEN** a copy of the cart appears with the same code, levels and sprites under a new name

### Requirement: Checked imports
An imported file SHALL be rejected when its name or paths are unsafe, when it has more than 64 files or 4 MB, or when it is not a cart. The player SHALL see the reason in their language.

#### Scenario: Path tricks
- **WHEN** a .kitecart names a file "../evil"
- **THEN** nothing is written and the player sees "That cart has a strange file name."

### Requirement: Gallery
Carts in `gallery/` SHALL pass the same checks, use a nickname as author, install and run in the game in CI, and be listed on a static page next to the web build.

#### Scenario: New gallery entry
- **WHEN** a pull request adds a .kitecart whose author is an e-mail address
- **THEN** the gallery check fails
