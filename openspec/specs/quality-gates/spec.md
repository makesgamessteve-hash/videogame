# quality-gates Specification

## Purpose

Defines the automated quality checks that guard every commit to main: tests, coverage thresholds and spec validation.

## Requirements

### Requirement: C coverage threshold
CI SHALL fail when line coverage of the C engine, excluding the documented platform-glue files, is below 95%.

#### Scenario: Under-tested C code
- **WHEN** C code is added without tests and coverage drops below 95%
- **THEN** the coverage job fails

### Requirement: Lua coverage threshold
CI SHALL fail when line coverage of the Lua scripts under `data/` is below 95%.

#### Scenario: Under-tested Lua code
- **WHEN** Lua code is added without tests and coverage drops below 95%
- **THEN** the coverage job fails

### Requirement: Headless tests
All unit and game tests SHALL run without a display or audio device.

#### Scenario: CI runner without GPU
- **WHEN** the test suite runs on a Linux CI runner without a GPU or display
- **THEN** tests that render use a software OpenGL implementation and pass

### Requirement: Multi-platform CI
CI SHALL build and run unit tests on Linux, Windows and macOS and build the web version on every push to `main`.

#### Scenario: Platform-specific breakage
- **WHEN** a change compiles on Linux but not on Windows
- **THEN** CI fails

### Requirement: Spec validation
CI SHALL run OpenSpec validation and fail on invalid specs or changes.

#### Scenario: Broken spec
- **WHEN** a spec file lacks scenarios
- **THEN** CI fails
