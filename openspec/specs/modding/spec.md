# modding Specification

## Purpose

Defines how mods extend the game and how they are documented.

## Requirements

### Requirement: Mod folders
Every folder in the mods directory (default `mods/`, or `--mods`) SHALL be mounted over `data/core`. Carts, books and library folders are merged, and same-named files replace the game's.

#### Scenario: Example mod
- **WHEN** the game starts with the example mod
- **THEN** its cart, its book (EN and DE) and its strings are in the game

### Requirement: String files
A mod SHALL be able to add or change texts with `i18n/<lang>-<mod>.lua`, which may only return strings; a broken file is ignored.

#### Scenario: Changed welcome
- **WHEN** a mod's German string file sets "os.welcome"
- **THEN** the German KITE shows that welcome

### Requirement: Documented API
Every function the engine gives to Lua SHALL be described in `docs/lua-api.md`; the build fails otherwise.

#### Scenario: New engine function
- **WHEN** a new `bs.` function is registered without documentation
- **THEN** `tools/check_api_docs.py` fails
