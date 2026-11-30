# build-and-delivery Specification

## Purpose

Defines how Byte Storm is built for every target platform and how it is shipped with its moddable data folder.

## Requirements

### Requirement: Cross-platform build
The project SHALL build from one build description for Windows, Linux, macOS and the web (WebAssembly).

#### Scenario: Desktop build
- **WHEN** the desktop preset is configured and built on Windows, Linux or macOS
- **THEN** an executable is produced together with a `data/` folder next to it

#### Scenario: Web build
- **WHEN** the web preset is built with emscripten
- **THEN** an HTML page, a JavaScript loader, a WebAssembly module and a separate data package are produced

### Requirement: Assets live outside the binary
Game assets (scripts, shaders, art, audio, text) SHALL be loaded at runtime from the `data/` folder beside the executable and SHALL NOT be compiled into the executable.

#### Scenario: Script change without rebuild
- **WHEN** a Lua script in `data/` is edited and the game is restarted
- **THEN** the edited behavior is used without recompiling the executable

#### Scenario: Mod overlay
- **WHEN** a file exists both in `data/` and in a folder under `mods/`
- **THEN** the mod's version is loaded

### Requirement: Web deployment
Every successful build of `main` SHALL publish the web build to the repository's GitHub Page, and the README SHALL link to that page on its first lines.

#### Scenario: Push to main
- **WHEN** a commit on `main` passes CI
- **THEN** the GitHub Page serves the web build of that commit
