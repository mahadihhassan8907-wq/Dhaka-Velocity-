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
- [x] Protagonist activity state machine, individual 3D phone props, short autonomous phone-use breaks, proximity-based social encounters, and lightweight autonomous commuter-car visuals with on-foot/vehicle commute states
- [x] Cinematic overhead-to-follow-camera protagonist switching with a transition lock and independent AI handoff
- [x] Pedestrian/NPC routines and interaction dialogue
- [x] Vehicle damage, deformation, doors, lighting, fuel and repair loops
- [ ] Deeper vehicle animation, additional vehicle interior detail and expanded pedestrian animation library
- [ ] Add traffic-aware road navigation and collision-safe autonomous driving, activity-specific animations/props (work, meals, calls), persistent relationship scores and deeper schedule save/load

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
