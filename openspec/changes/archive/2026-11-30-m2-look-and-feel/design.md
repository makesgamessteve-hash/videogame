# Design

## Context
M1 forward renderer: one lit shader, 8 point lights, 2D layer. WebGL2 / GL 3.3 baseline (no compute, no geometry shaders, float render targets not guaranteed).

## Goals / Non-Goals
**Goals:** the realistic low-res look, effects, sprites/voxels, generator pipeline. **Non-Goals:** glTF (M10), many shadowed point lights, GPU particles.

## Decisions
- **Forward+ prepass instead of a G-buffer.** At 480×270 a depth pre-pass + forward shading is as cheap as deferred and avoids MRT/float targets on WebGL2. Passes: sun shadow (1024², depth texture, 3×3 PCF) → point shadow (cube depth, 256²) → depth pre-pass → SSAO (depth-only, 8 taps) → opaque forward (PBR GGX, AO on ambient, height fog, ACES, sRGB) → sky → water (copy of opaque colour for refraction) → particles (soft via depth) → light shafts (16-step ray-march of the sun shadow map) + bloom (bright pass, 2 blur levels) + dither → 2D → upscale.
- **Materials** are per draw: texture, tint, roughness, metalness, emissive, alpha-test. Draw calls go through `bs.draw(mesh, opts)`.
- **Billboards** are draw items flagged `billboard`; the renderer orients them around Y toward the camera.
- **Voxels**: `.vox` parsed in C (bounds-checked: trust boundary), greedy meshing per axis/slice with AO per corner, colour via a 256×4 palette texture (row = AO level) so the vertex format stays pos/normal/uv.
- **Particles**: fixed pool (4096) in C, presets per kind, updated in the fixed step, drawn as camera-facing quads; fire/magic additive, smoke/rain alpha.
- **Generators**: `--tool name --out dir` runs `scripts/tools/name.lua` with `bs.png_write`; noise from a seeded value-noise in Lua. Furniture meshes are built at runtime by `scripts/lib/shapes.lua` through `bs.mesh_build`.
- **Tiers**: `bs.render_settings{tier=...}`; mobile disables SSAO, shafts, point shadow, halves shadow resolution.

## Testing
Pure C units (particles, voxel parsing/meshing, billboard math) without GL; renderer passes on llvmpipe with pixel assertions (shadowed vs lit, sky day vs night, fire brightness); scenario screenshots; generator determinism test (two runs → same bytes).

## Risks / Trade-offs
- Many passes on weak mobile GPUs → tier system. - llvmpipe differs between Mesa versions → assertions use coarse thresholds, not golden images (goldens later, per platform).
