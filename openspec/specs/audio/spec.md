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

### Requirement: Synth v2
Voices SHALL support 2-operator FM, vibrato, a low-pass filter, a bitcrusher and sends to shared echo and reverb effects; all options SHALL default to off.

#### Scenario: Echo
- **WHEN** a short note with an echo send is played
- **THEN** sound is still heard after the note has ended

### Requirement: Frame-exact music steps
Music steps SHALL start on whole frames: at 60 frames a second, step s starts exactly s × 900/bpm frames after the song starts.

#### Scenario: A rhythm game's beat
- **WHEN** a song plays at a bpm where 900/bpm is a whole number
- **THEN** every step starts on the frame a chart expects
