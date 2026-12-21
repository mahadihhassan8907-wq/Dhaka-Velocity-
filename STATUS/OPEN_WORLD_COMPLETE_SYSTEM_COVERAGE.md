# Dhaka Velocity — Open World complete-system coverage audit

This checklist defines the scope of Story Roam / Open World work. It is deliberately broader than the authored WorldKit models: the runtime also creates large areas of terrain, roads, water, vegetation, buildings, physics, gameplay and UI procedurally.

## World geometry and environment
- [x] Expanded irregular mainland coastline and open sea
- [x] Hills, valleys, terrain collision and lowland transitions
- [x] River, wetlands, river bridge and coastal sand
- [x] City streets, rural roads, markings, sidewalks and crossings
- [x] Forest belts, grassland, shrubs and authored tropical tree asset
- [x] PBR shader set for terrain, asphalt, architecture, sand, foliage, sea and river
- [x] 36 authored WorldKit GLB assets generated and import-checked

## City, rural and public infrastructure
- [x] Apartments, office tower, warehouse, townhouse and rural house
- [x] Mosque, school, clinic, community hall and rural police post
- [x] Fuel station, bus stops, street kiosk, market stall and tea stall
- [x] Streetlights, traffic signals, speed cameras, utility poles and transit street-furniture kits (bins, bollards, planters)
- [x] Lakeside pavilion, cargo launch and commercial airliner asset
- [x] Three distinct furnished protagonist home interiors with imported PBR furniture kits and collision proxies
- [ ] Full bespoke enterable multi-storey interiors and high-detail unique architecture pass
- [ ] More varied signage, decals, district-specific clutter and fully bespoke enterable architecture

## Vehicles, people and ambient life
- [x] Player vehicle, SUV and motorcycle systems
- [x] Six authored traffic vehicle classes: sedan, SUV, microbus, CNG, pickup and MPV
- [x] Three protagonist story characters and rigged character GLBs
- [x] Reference-led protagonist outfit silhouettes and individual height proportions (Marcus, Felix, Damian)
- [x] Independent daily-life simulation for the two protagonists not currently player-controlled, with world-clock routines and persistent positions
- [x] Pedestrian/NPC routines and interaction dialogue
- [~] Ambient wildlife: quality-scaled procedural crow/kite/egret-inspired bird silhouettes with orbit flight and wing-flap animation (automated runtime validation passed); bespoke rigged wildlife assets and ground/aquatic species remain open.
- [x] Vehicle damage, deformation, doors, lighting, fuel and repair loops
- [x] Four-corner spring travel for cars, front/rear spring travel for motorcycles, tire lateral-slip response, wet-surface grip, traction-control torque reduction and ABS brake modulation in the player vehicle controller
- [x] Spatial 3D engine, exhaust and horn audio attached to the player vehicle with distance attenuation
- [x] Six-ratio speed-band transmission state and RPM-linked engine/exhaust pitch response
- [x] Smooth same-lane traffic following and braking behind slower vehicles
- [ ] Road-graph-aware autonomous driving, production-grade rigid-body tire/contact physics, recorded multi-layer engine/transmission/exhaust audio, deeper vehicle interior animation and expanded pedestrian animation library
- [ ] Expand protagonist daily-life simulation with vehicle commutes, activity-specific interactions, social encounters, and deeper schedule persistence

## Open-world gameplay systems
- [x] Police pursuit and emergency response systems
- [x] Traffic-law and speed-camera systems
- [x] Public transport and passenger trip systems
- [x] Properties, business portfolio, banking and city institutions
- [x] Races, collectibles, side jobs and story progression data
- [x] Mobile controls, camera modes, menus, settings and save/load
- [ ] Full-world visual/interaction playthrough and device-side regression

## Visual, audio and performance
- [x] World-wide StandardMaterial PBR response pass
- [x] Embedded micro-albedo textures and subtle normal detail in WorldKit GLBs
- [x] MultiMesh vegetation included in visual-quality pass
- [x] Consistent quality-preset geometry shadow policy
- [x] Day/night, rain, road wetness, sea and river shader animation
- [ ] District-by-district art direction and bespoke hero assets
- [ ] Full audio ambience/occlusion and spatial mix pass
- [ ] Android profiling for FPS, memory, thermal stability, draw calls and package size

## Automated validation
- [x] Godot 4.4.1 import and script parse checks
- [x] Main scene startup smoke test
- [x] Gameplay regression smoke tests
- [x] Embedded PBR texture validation for all generated WorldKit GLBs
- [x] Runtime coverage audit for meshes, physics, lights, audio, particles, camera and UI
- [x] Asset catalogue load check for all WorldKit GLBs
- [ ] Android APK export and actual phone acceptance test

The unchecked items are intentionally visible production work, not claims that they are already complete. “GTA VI quality” remains the target direction; the project is not represented as technically equivalent to GTA VI.

## Verified update — 21 December 2026
- Rain wetness now propagates to imported GLB building surfaces as well as procedural facade shader materials, without permanently tinting shared dry materials.
- Rain-responsive facade wetness is covered by the runtime regression test.
- Godot 4.4.1 import, world startup, and gameplay regression suite passed on commit `5596dfcf2387cbe6f6f308c33bafd73c2408504b` (GitHub Actions run [50745675223](https://github.com/mahadihhassan8907-wq/Dhaka-Velocity-/actions/runs/50745675223)).
- This is a verified incremental visual improvement, not a claim of GTA V/VI parity. Remaining production work is listed in the unchecked items above, especially bespoke enterable interiors, road-graph traffic AI, deeper protagonist commutes/social encounters, district art direction, richer spatial audio, and Android device profiling.
