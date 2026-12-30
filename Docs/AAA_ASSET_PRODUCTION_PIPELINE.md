# Dhaka Velocity — Handcrafted AAA Asset Production Pipeline

## Purpose
This pipeline defines the work required to replace procedural and generic runtime assets with genuinely artist-authored, photorealistic, game-ready assets. It is a production standard, not a claim that the assets are already complete.

## Non-negotiable definition of done
An asset is **not** labelled handcrafted or AAA-ready merely because a script generated a detailed mesh. Each approved asset must have:
- A traceable visual reference sheet and appropriate usage rights.
- An editable native Blender source file authored and reviewed by an artist.
- A high-poly sculpt/model where the asset needs it, plus a clean game-ready retopology.
- Production UVs and baked/hand-authored PBR textures. Hero assets target 4K where justified; supporting assets use 2K/1K where visual inspection and performance support it.
- Appropriate LODs, collision proxies, rigs/skin weights and animation clips when applicable.
- A final GLB imported into the actual Godot scene.
- In-engine review under day, night and rain lighting, plus CI and regression evidence.

## Production order
1. **Hero characters:** three protagonists, then named NPCs and crowd variants. Establish consistent anatomy, facial identity, hair, clothing layers, skin/hair shaders, facial rigs and animation sets.
2. **Player and mission vehicles:** player cars/motorcycles, then police/ambulance and mission-critical vehicles. Model body panels, glass, lights, wheels, interiors, underbody and damage zones as separate authored components.
3. **Aircraft and watercraft:** airliner, fighters, helicopters, cargo launch and patrol boats. Include cockpit/bridge interiors, rotors/propellers, doors, landing gear, deck hardware and correct scale.
4. **Landmarks and interiors:** signature buildings first, then residential/commercial modules, military base and service buildings. Build modular interior kits and reusable trim/material libraries.
5. **Environment:** roads, bridges, riverbanks, shorelines, terrain, vegetation, street furniture and weather-specific surface variants.
6. **Props:** mission objects, furniture, signs, street clutter and interactive objects.

## Per-asset Blender workflow
1. Reference board and scale sheet.
2. Greybox silhouette review.
3. Artist-authored high-poly sculpt/model.
4. Retopology and clean topology review.
5. UV unwrap and texel-density review.
6. Bake high-poly detail; author base-color, normal, roughness, metallic and AO maps as appropriate.
7. Rig/skin/animate where applicable.
8. LOD0/LOD1/LOD2 and collision proxy creation.
9. GLB export with embedded textures and verified transforms.
10. Godot integration and visual review at gameplay camera distance.
11. CI import, asset integrity, scene smoke test and Android profiling.
12. Mark approved only after all evidence is attached to the asset record.

## Current honest status
The existing Blender procedural generator remains useful for blockouts, layout testing and placeholder geometry. It is not a substitute for human-authored sculpting, retopology, bespoke texture painting or visual art direction. The latest craft-generator rotation bug has a source correction committed, but a subsequent successful CI run is still required. The manifest at `Tools/WorldKit/aaa_asset_manifest.json` records production groups, required deliverables, statuses and blockers.

## Production constraints and quality gates
- Keep editable `.blend` source files; do not accept only flattened exports.
- Use licensed or original references and record provenance.
- Do not apply one generic material to visually distinct assets.
- Separate hero assets from background assets and budget geometry/texture density by camera distance.
- Require consistent naming, real-world dimensions, clean pivots, correct forward/up axes and origin placement.
- Validate embedded texture payloads and GLB structure automatically.
- Validate visual quality in Godot; a successful headless import alone does not prove photorealism.
- Profile the final scene on the target Android device after the visual target is met.

## Important production dependency
True handcrafted assets require an artist to author and review the Blender source. ChatGPT can prepare references, technical specifications, asset breakdowns, scripts, integration code and automated checks, but procedural code cannot truthfully certify human sculpting or photorealistic artistic quality.
