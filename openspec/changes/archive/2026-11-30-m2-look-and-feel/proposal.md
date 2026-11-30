# Proposal

## Why
The game's identity is "realistic, seen through a low-resolution lens". M1 has flat Lambert boxes. M2 delivers the lighting, materials, atmosphere and effects, plus sprites and voxels as 3D citizens, and the procedural asset pipeline that will produce the bedroom (and later the village and the sample library).

## What Changes
- Renderer: physically based shading (GGX), shadow-mapped sun/moon, one shadow-casting point light (cube map), depth pre-pass, SSAO, exponential height fog, volumetric light shafts, bloom, ACES tone mapping, optional ordered dither; sky with day/night cycle, sun, moon and stars.
- Materials: albedo texture, tint, roughness, metalness, emissive; alpha-tested cut-outs.
- Effects: CPU particle system (fire, smoke, sparks, rain, magic) with soft, lit/additive billboards; water planes with animated normals, refraction, fresnel and shore fade.
- Sprites: camera-facing billboards with frame animation. Voxels: MagicaVoxel `.vox` loading, greedy meshing with per-vertex ambient occlusion, multi-frame animation.
- Procedural assets: engine tool mode (`--tool <script> --out <dir>`) running Lua generators; first generators for tileable textures; procedural furniture meshes built at runtime; the bedroom rebuilt from them.
- Quality tiers (`high`, `mobile`) that disable the expensive passes.
- glTF import moves to M10 (modding), because generators build meshes directly.

## Capabilities
### New Capabilities
- `rendering`: lighting, shadows, atmosphere, effects and post-processing of the 3D view.
- `sprites-voxels`: showing sprites and voxel models (static and animated) in the 3D world.
- `asset-generators`: producing game assets procedurally from scripts.

### Modified Capabilities

## Impact
`src/render/*` grows (pipeline, particles, voxels), new shaders in `data/core/shaders/`, new Lua modules for generators and meshes, generated textures in `data/core/textures/` (CC BY 4.0).
