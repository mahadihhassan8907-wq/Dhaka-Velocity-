# Cinematic world fidelity upgrade — 2026-12-15

## Phase 1: World-wide PBR and lighting pass

This phase adds a runtime visual-fidelity director that processes the complete instantiated 3D scene, rather than upgrading only the player car or one landmark.

### Implemented
- Added `Scripts/WorldVisualFidelity.gd`, a reusable Godot runtime pass for all `MeshInstance3D` nodes in the current world.
- Duplicates source StandardMaterial3D resources before tuning, preserving imported GLB source materials and avoiding destructive edits to shared source assets.
- Applies semantic PBR response by material/object hints:
  - Glass and windows: smoother reflections and restrained clearcoat.
  - Metal, chrome, steel and alloy: stronger metallic response and tighter roughness.
  - Asphalt, pavement, concrete, brick and stone: non-metallic rough diffuse response.
  - Vegetation: matte organic response.
  - Water and wet surfaces: smoother reflective response.
  - Vehicle paint/body: metallic automotive finish and clearcoat.
- Keeps original materials in per-instance metadata so switching quality presets is reversible and does not repeatedly stack changes.
- Integrates the pass into the existing graphics preset application path after world and vehicle construction.
- Tunes filmic exposure, contrast, saturation, glow and directional shadow distance per preset.
- Adds debug reporting for the number of world meshes and materials processed.
- Adds regression assertions that verify broad world coverage and that performance/quality presets correctly toggle glow and shadows.

### Important limits
- This is a global material/lighting improvement, not a claim of GTA VI parity.
- The project remains on Godot 4.4.1 GL Compatibility for Android reach. Features requiring Forward+/Vulkan, ray tracing, hardware virtualized geometry, high-end temporal reconstruction or costly screen-space effects are not enabled here.
- The source GLBs are still mostly optimized mid-poly assets. True AAA quality requires later asset-by-asset replacement: high-resolution authored meshes, UVs, texture maps, character rigs/animation, interiors, decals, LODs, terrain detail, audio and cinematics.
- No APK size or device performance claim is made until a complete Android export and physical-device profiling are run.

## Next whole-game phases
1. World asset quality: replace repeated/simple structures with detailed modular Dhaka architecture, props, road surfaces, signs, interiors and natural terrain.
2. Character quality: detailed heads/hands/clothing, facial rigs, locomotion blending, interaction animation and cinematic staging.
3. Vehicle quality: detailed interiors, physically grounded suspension, wheel/brake detail, glass, damage deformation, dirt/wetness and vehicle audio.
4. World atmosphere: layered weather, time-of-day transitions, wetness response, fog and ambient sound zones.
5. Open-world scalability: LODs, occlusion, region streaming, collision simplification and Android memory/performance budgets.
6. Story production: cinematic mission scripting, camera blocking, animation, dialogue presentation and mission QA.
7. Android release: repeatable APK export, install-size accounting, thermal/FPS/memory profiling on the target phone.

All subsequent phases must improve the complete current mainland and every existing gameplay category, not just bridges or a small showcase area.
