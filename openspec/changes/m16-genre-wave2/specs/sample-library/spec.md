# Spec Delta

## ADDED Requirements

### Requirement: Genre games wave 2
The cartridge library SHALL include KITE-32 games for these genres, each meeting the genre game rules:
- shoot 'em up (Assembler);
- beat 'em up (C);
- racing (C);
- fighting (Python);
- puzzle (Blocks);
- tower defense (Scheme);
- city builder (Python);
- roguelike (Haskell).

#### Scenario: Every Wave 2 game is finished by its bot
- **WHEN** the genre tests run
- **THEN** each Wave 2 game's bot reaches that game's winning end
