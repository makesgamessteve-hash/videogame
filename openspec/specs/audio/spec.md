# audio Specification

## Purpose

Defines how the game plays synthesized sounds and tones, with or without an audio device.

## Requirements

### Requirement: Synthesized tones
The engine SHALL play tones with a chosen waveform (sine, square, saw, triangle, noise), frequency, volume and ADSR envelope, mixing at least 32 simultaneous voices.

#### Scenario: Beep
- **WHEN** a 440 Hz square tone of 0.1 s is played
- **THEN** a tone of that pitch sounds for about 0.1 s plus its release time

#### Scenario: Too many voices
- **WHEN** more tones are started than there are voices
- **THEN** the oldest voice is replaced and no error occurs

### Requirement: Silent without a device
The game SHALL run normally when no audio device is available.

#### Scenario: Headless test run
- **WHEN** the game runs headless on a CI machine
- **THEN** sound calls succeed and nothing is played
