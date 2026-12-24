# Dhaka Velocity — Branch Audit (2026-12-24)

## Scope inspected
- Repository: `mahadihhassan8907-wq/Dhaka-Velocity-`
- Branch: `godot-cloud-build`
- Branch head at audit start: `83a0187193afd69fcc1a3f95e69ffe988977ad33`
- Engine target: Godot 4.4.1; Android-first; free-tooling constraint retained.
- This audit describes the committed branch and its CI evidence. It is not a claim of GTA V/VI parity or Android-device readiness.

## Current project footprint
- 133 tracked tree entries at the audited commit.
- 36 WorldKit GLB assets.
- 11 original character GLBs (three protagonists and eight named NPCs).
- Optimized sport-sedan GLB is committed; the asset generator and preview pipeline are part of CI.
- Main scene is a procedural/runtime-built world driven by `Scripts/DhakaVelocity_v8.gd`.
- Current world scale constant is `MAINLAND_SCALE := 1.8`; the reserved additional macro-regions are not part of this current build scope.

## Runtime audit from GitHub Actions run #875
Run URL: https://github.com/mahadihhassan8907-wq/Dhaka-Velocity-/actions/runs/50242538952

The headless startup audit reported:
- 6,284 scene nodes
- 4,611 MeshInstance3D nodes
- 41 MultiMeshInstance3D nodes
- 323 StaticBody3D nodes
- 12 CharacterBody3D nodes
- 6 AnimatableBody3D nodes
- 335 collision shapes
- 79 lights
- 5 particle systems
- 5 audio players
- 4 cameras
- 16 AnimationPlayer nodes
- 261 UI controls

The base gameplay scene reported zero RigidBody3D nodes. The four-wheel RigidBody vehicle exists as an isolated experimental scene and is instantiated by the regression test; it has not replaced the live player controller.

## Implemented gameplay categories
- Three selectable protagonists, on-foot movement, camera modes and touch controls.
- Nine protagonist-specific story chapters plus a shared finale.
- Sedan/SUV/motorcycle player vehicle systems; six authored traffic vehicle classes.
- Fuel, vehicle condition, collision damage, repair, garage presentation, lights and customization.
- Police pursuit, traffic laws, speed cameras and emergency response.
- Public transport/passenger trips, races, collectibles, banking, businesses, properties and institutions.
- Day/night, rain, wet-road response, river/sea shaders and three graphics quality tiers.
- Procedural mainland terrain/coastline/roads/vegetation plus authored city, rural, airport, industrial and lakeside landmarks.
- Furnished protagonist home interior kits (bedroom, living/dining); these are not a complete enterable multi-storey interior system.

## Latest vehicle work in commit 83a0187
- Added a four-corner suspension/tire-response model to the existing mobile vehicle controller.
- Added speed-band gear state and RPM-linked engine/exhaust pitch, spatial 3D engine/exhaust/horn players and traffic following/braking.
- Added localized exterior-mesh vertex deformation on collision, alongside the existing damage-state visuals.
- Added a separate four-wheel RigidBody3D ray-suspension prototype and regression checks. It remains experimental and isolated.

Important qualification: the regression suite proves localized deformation on a generated test panel and verifies the prototype scene/ray contacts. It does not establish that every imported production-car panel mesh has matching names/topology or that damage has been visually accepted on a device.

## CI evidence
Latest branch validation at audit time:
- Workflow: Dhaka Velocity - Godot Validation
- Run: #875 / ID 50242538952
- Commit: 83a0187193afd69fcc1a3f95e69ffe988977ad33
- Result: success
- All 13 job steps completed, including Blender asset generation, embedded PBR checks, Godot 4.4.1 import/script validation, main-scene smoke test and gameplay regression smoke test.
- Regression source contains 716 `_check(...)` assertions.

The successful headless run also emitted non-fatal diagnostics:
- `Parameter "t" is null.` during GLB import with the dummy/headless renderer.
- Android debug bridge connection refused (`tcp:5037`) in the runner.
- ObjectDB instances leaked and one resource remained in use at test exit.
These diagnostics did not fail the current workflow because its failure gate checks script/parse/load errors and the smoke-test success marker. They should be investigated rather than treated as clean-zero-warning validation.

## Release and device blockers
- The Android APK workflow is manual (`workflow_dispatch`); the inspected branch evidence contains no successful APK artifact/build.
- No physical Android phone test is recorded.
- FPS, frame pacing, memory, thermal behaviour, touch feel, APK size and installation success are unmeasured.
- Road-graph-aware autonomous driving, full pedestrian animation depth, detailed enterable architecture/interiors, cinematic story animation, advanced audio/occlusion, streaming/LOD and mobile profiling remain incomplete.
- Full-world visual/interaction playthrough and device-side regression remain unchecked in the coverage audit.

## Next work order
1. Keep the current main mainland scope; do not expand into the reserved additional macro-regions yet.
2. Investigate the headless resource-leak warning and texture import diagnostic; improve CI so important unexpected warnings are visible and classified.
3. Validate real production sedan panel-node coverage for localized deformation; do not assume the synthetic test panel proves every GLB panel works.
4. Continue complete-world work across NPC animation, interiors, traffic/emergency routing, vehicle physics/audio, environment and LOD/streaming—not only one showcase asset.
5. Run the Android export workflow, inspect the resulting APK artifact, then test install/launch/touch/performance on the target phone before making release claims.

## Status freshness
Some older status documents still quote the 2026-12-06 validation snapshot or say later work is pending CI. This audit records the newer 2026-12-18 branch-head validation and should be used as the current branch snapshot until a newer run supersedes it.
