# Proposal

## Why
M7 closes the vertical slice: what you build on the KITE-16 now comes back to you. A few nights after the lightning, a magic storm drags the enemies and bosses of your published games into the village, and you fix them with the Patch Wand. With basic WebXR and polished touch controls, the whole loop (code → publish → enter → storm → boss) can be played on every target, and v0.1 is released.

## What Changes
- A procedural first village district (street, houses, park, pond, lamps) that you reach through the bedroom door, with a peaceful walk by day.
- The magic storm: aurora lightning, rain, rifts, a colourful sky and fog.
- The storm director builds the night from your published games (popular ones more often) and the built-in carts, with every design normalized to a difficulty budget.
- Glitchlings chase you, bump for one heart, get fixed by the Patch Wand and fly home as confetti. The boss summons helpers. Fainting only sends you back to the start of the street.
- Story: on day 4 (after the lightning) bedtime becomes the storm night, and once it is won it never comes back.
- WebXR: an "Enter VR" button when a headset is present; stereo rendering of the same scene; controllers mapped to the gamepad (stick to move and turn, trigger for the wand).
- Touch: the Use button is labelled "Wand" in the 3D game modes.
- Web fix: post-processing bound a shadow texture to a colour sampler. WebGL reported this as GL_INVALID_OPERATION, and the smoke test now fails on it.
- Release: a `release.yml` workflow builds desktop zips on `v*` tags; tag `v0.1.0`.

## Capabilities
### New Capabilities
- `village`: the outdoor world next to the bedroom.
- `storm`: the storm night, its director and the Glitchlings.
- `webxr`: playing in a VR headset on the web.

### Modified Capabilities
- `story-campaign`: adds the storm night.
- `input-controls`: adds context labels for touch buttons.

## Impact
`scripts/world/village.lua`, `scripts/storm/*`, `story.lua`, `main.lua`, `touch.lua`, `world/bedroom.lua` (door), `src/render/render.[ch]` (per-eye rendering), `src/main.c` + `web/webxr.js` (platform glue), `web/shell.html`, `tests/web/smoke.mjs`, `.github/workflows/release.yml`.
