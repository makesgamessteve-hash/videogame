# Spec Delta

## Purpose
Defines the KITE-16 audio: mixer, synth and sequencer.

## ADDED Requirements

### Requirement: Synth v2
Voices SHALL support 2-operator FM, vibrato, a low-pass filter, a bitcrusher and sends to shared echo and reverb effects; all options SHALL default to off.

#### Scenario: Echo
- **WHEN** a short note with an echo send is played
- **THEN** sound is still heard after the note has ended
