# Spec Delta

## ADDED Requirements

### Requirement: Frame-exact music steps
Music steps SHALL start on whole frames: at 60 frames a second, step s starts exactly s × 900/bpm frames after the song starts.

#### Scenario: A rhythm game's beat
- **WHEN** a song plays at a bpm where 900/bpm is a whole number
- **THEN** every step starts on the frame a chart expects
