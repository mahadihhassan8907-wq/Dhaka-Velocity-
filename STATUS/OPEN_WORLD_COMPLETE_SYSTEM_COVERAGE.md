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
- [~] Ambient wildlife: quality-scaled procedural crow/kite/egret-inspired bird silhouettes with orbit flight and wing-flap animation (Godot 4.4.1 runtime validation passed on commit `4de42c2c431dd4489c454bb66accd71a671e50cf`); bespoke rigged wildlife assets, ground/aquatic species, animal AI and wildlife photography remain open.
- [x] Vehicle damage, deformation, doors, lighting, fuel and repair loops
- [x] Four-corner spring travel for cars, front/rear spring travel for motorcycles, tire lateral-slip response, wet-surface grip, traction-control torque reduction and ABS brake modulation in the player vehicle controller
- [x] Spatial 3D engine, exhaust and horn audio attached to the player vehicle with distance attenuation
- [x] Six-ratio speed-band transmission state and RPM-linked engine/exhaust pitch response
- [x] Smooth same-lane traffic following and braking behind slower vehicles
- [~] Distance-weighted road-graph route planner is integrated and unit-tested; authored lane-node coverage and traffic-mover consumption remain open. Production-grade rigid-body tire/contact physics, recorded multi-layer engine/transmission/exhaust audio, deeper vehicle interior animation and expanded pedestrian animation library remain open
- [~] Protagonist activity/commute-state telemetry and social meetup behavior are integrated; vehicle commutes, full pedestrian citywide schedules, activity-specific interactions and deeper persistence remain open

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
- [~] Geometry occlusion, interior filtering and smoothed filter transitions are integrated; authored field recordings, reverb-zone propagation, radio mix and full spatial mix remain open
- [~] Runtime profiler now reports FPS, frame-time p95, static memory, node/geometry/physics/audio counts; physical Android thermal/battery/input-latency profiling remains open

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

## GTA V feature-scope cross-check — production backlog
This is a feature-family checklist based on Rockstar's public GTAV feature descriptions and the game's completion/activity guides. It is a scope reference, not a promise to reproduce proprietary GTA assets or every GTA Online service.

### Open-world activities and encounters
- [~] First playable roadside rescue encounter (proximity prompt, stranded motorist visual, help outcome, one-time reward and repeat-reward protection); branching ignore/decline, breakdown variety, police incidents, richer NPC reactions and bespoke encounter assets remain open
- [ ] Strangers-and-Freaks-style multi-step character side stories
- [ ] Sports: golf, tennis, darts, yoga and arm-wrestling-style activities
- [ ] Races: street, off-road, water, triathlon and time-trial events
- [ ] Flight school, stunt flying, parachute/base jumps and aerial challenges
- [ ] Hunting, wildlife photography, animal ecology and water-life encounters
- [ ] Tow truck, taxi fares, bail/recovery, delivery and property-management jobs
- [ ] Collectibles, hidden caches, stunt jumps, bridge/flight challenges and exploration rewards
- [ ] Public leisure venues, cinema/arcade/fairground activities and social hangouts

### Character, story and progression
- [x] Three switchable protagonists and individual story arcs
- [ ] Character-specific side activities, schedules, commutes, social relationships and contextual dialogue
- [ ] Expanded wardrobe, hair, tattoos, accessories and outfit presets
- [ ] Heist-style planning board, crew selection, approach choices, prep tasks and branching execution
- [ ] Character skills/stats, reputation and activity progression
- [ ] In-world phone, contacts, messages, internet-like services and activity discovery
- [ ] Economy depth: dynamic market/investment simulation, recurring income, expenses and business management

### Vehicles, transport and customization
- [x] Road vehicles, motorcycle, public transport, passenger trip and basic garage upgrades
- [ ] Vehicle classes expanded across utility, emergency, heavy, off-road, aircraft and watercraft
- [ ] Full visual customization: paint/liveries, rims, tint, body kits, bumpers, spoilers, lights and interior trim
- [ ] Performance tuning: engine, gearbox, brakes, suspension, tires, turbo and handling setup
- [ ] Functional garages, vehicle ownership/collections, storage, retrieval and damage persistence
- [ ] Aircraft flight model, boats/watercraft handling, parachute deployment and vehicle-specific camera/audio
- [ ] Road-graph traffic, lane changes, junction negotiation, overtaking, parking and incident avoidance

### World simulation, interiors and services
- [ ] Bespoke enterable multi-storey interiors with unique layouts, lighting, props and interactions
- [ ] District-specific architecture, signage, storefronts, clutter, construction and environmental storytelling
- [ ] Emergency services with dispatch, response routes, scene behavior and recovery
- [ ] Wildlife ecosystem with species-specific movement, feeding, fleeing, habitat and day/night activity
- [ ] Dynamic ambient events and NPC schedules beyond fixed patrol/walk loops
- [ ] More complete weather effects: puddle accumulation, runoff, wind response, visibility and surface transitions
- [ ] Layered pedestrian animation, contextual reactions, crowds, conversations and crosswalk behavior
- [ ] Spatial audio: district ambience, interiors/exteriors, occlusion, vehicle layers, radio and environmental one-shots

### Presentation and technical quality
- [ ] Bespoke high-detail character/vehicle/animal models, production rigs, facial animation and authored motion sets
- [ ] Cinematic camera language, cutscene transitions, motion capture-style locomotion and contextual interaction animation
- [ ] Material variation, decals, grime, wear, wetness, glass, reflections, foliage density and LODs by district
- [ ] World streaming, occlusion culling, instancing, memory budgets and scalable Android graphics profiles
- [ ] On-device FPS, thermal, memory, battery, input-latency and long-session acceptance tests

### Scope note
GTA Online-only systems (30-player sessions, adversary modes, live service businesses and rotating events) are not treated as Story Roam requirements. They may be considered later after the offline Android world is stable.


## Incremental implementation — roadside encounter slice
- Added `Scripts/RandomEncounterDirector.gd`: a deterministic stranded-motorist encounter with a disabled-car visual, human placeholder silhouette, proximity gating, help outcome and one-time reward protection.
- Integrated the encounter with the existing on-foot interaction button as **HELP MOTORIST**; the player receives the encounter result and wallet update.
- Added runtime smoke assertions for director presence, interaction range, successful rescue, reward amount and duplicate-reward prevention.
- This is the first playable encounter slice, not the complete random-event ecosystem. Decline/ignore branching, multiple event archetypes, NPC state reactions, emergency dispatch integration, bespoke rigged characters and device-side playtesting remain open pending validation.


## Incremental implementation — roadside encounter presentation polish (24 December 2026)
- Added alternating amber hazard beacons to the stranded motorist's disabled vehicle, plus a roadside warning cone for clearer approach-side hazard communication.
- Added an animated arm-wave signal to the stranded motorist while the encounter is active.
- Added runtime audit fields and regression assertions for both hazard lights, the warning cone, and the NPC signal animation.
- These changes improve one encounter presentation slice only; the broader multi-archetype random-event ecosystem, branching NPC outcomes, emergency dispatch and bespoke character assets remain open.


## Incremental implementation — wildlife species expansion (24 December 2026)
- Expanded the procedural ambient bird roster from three to four local species with a kingfisher silhouette, distinct blue-green/orange coloration, lower flight altitude, faster wing cadence and shallow searching-dive motion.
- Updated quality-scaled population caps to 8 birds (Standard), 12 (High), and 20 (Ultra), retaining bounded population scaling.
- Added runtime assertions for the fourth species, kingfisher roster entry and all three quality population caps.
- This is an incremental ambient wildlife improvement, not a complete ecosystem: bespoke rigged animal GLBs, ground/aquatic species, habitat-aware behavior, feeding, fleeing and wildlife photography remain open.


## Incremental implementation — autonomous protagonist social simulation (24 December 2026)
- During the shared evening social schedule, the two autonomous protagonists now converge on a nearby midpoint instead of independently wandering indefinitely.
- On meeting, they face one another, enter a conversation interaction/animation state, pause briefly, and gain a small relationship score with a cooldown to prevent repeated farming.
- Added relationship and meetup audit accessors and runtime regression coverage for an actual face-to-face meetup and relationship increase.
- This deepens one pair of protagonist interactions; full citywide NPC populations, persistent social graphs across all pedestrians, authored dialogue trees, work/commute destinations and mocap-quality acting remain incomplete.


## Incremental implementation — Buriganga aquatic wildlife (24 December 2026)
- The wildlife director now discovers the authored `Buriganga_River_Water` habitat and spawns a bounded school of procedural fish within the river surface footprint.
- Fish have separate body/tail meshes, individual swimming paths and tail motion; they move deeper and steer away when the player approaches the river habitat.
- Population scales with graphics quality: 5 Standard, 8 High and 12 Ultra. Runtime checks cover habitat binding, fish count, flee-response availability and quality scaling.
- This is an initial aquatic fauna slice, not a complete ecosystem: handcrafted fish species, feeding/spawning, predator-prey behavior, water chemistry/current simulation and ground animals remain open.


## Incremental implementation — military squad tactical cover response (24 December 2026)
- Added geometry-aware cover candidate probing: guards sample nearby positions and use world-space line-of-sight ray checks to find a position with solid-world occlusion from the intruder.
- Guards with rising suspicion can move to a selected cover position, hold it while tracking the visible threat, and transition into search when line of sight is lost.
- Added cover decision/hold-state audit fields and runtime assertions.
- This is a tactical positioning layer only; full mission enemy combat behaviors, authored cover animations, coordinated combat roles, damage/health logic, and physical-device gameplay tuning remain incomplete.


## Incremental implementation — spatial audio occlusion and interior filtering (26 December 2026)
- Spatial city/traffic/river/port ambience now performs throttled world-geometry ray checks from the active player listener to each emitter.
- Occluded emitters expose audit telemetry and apply a reduced high-frequency cutoff plus attenuation; property interiors also apply low-pass filtering to spatial beds.
- Occlusion work is throttled to 4 checks per second per emitter rather than raycasting every rendered frame.
- Runtime smoke assertions now require localized 3D ambience emitters and occlusion telemetry.
- This is a lightweight occlusion approximation, not full multi-ray acoustic propagation, reverb-zone convolution, authored field recordings, or a complete spatial mix; those remain production audio tasks.


## Incremental implementation — lakeside ground wildlife (26 December 2026)
- Added a ground-fauna habitat bound to the authored `East_Lakeside_Park` district.
- The park now populates with procedural street-dog, park-cat and monitor-lizard silhouettes, each with independent roaming targets and idle pauses.
- Animals remain inside park bounds, avoid the authored lake/pavilion footprint, and flee from the player when approached.
- Population scales by graphics quality: 3 Standard, 5 High and 8 Ultra; runtime checks cover habitat binding, species roster and preset scaling.
- This is an initial ambient simulation, not bespoke photorealistic animal assets, rigged locomotion, feeding/breeding, predator-prey ecology, or full-world habitat coverage.


## Incremental implementation — three-storey property interiors (26 December 2026)
- Expanded all three existing property interiors to expose three storey roots, collision-backed upper-floor slabs and perimeter walls, floor identification signage, and an elevator core/landing on each floor.
- Added on-screen elevator up/down controls while inside a property; floor selection changes the active player's world-space position, clamps at floors 1 and 3, and preserves the original city return position.
- Added runtime regression assertions for all three interiors, their floor/elevator counts, upward/downward travel, top-floor clamping and exit restoration.
- Scope limitation: this is a three-level playable interior foundation with a functional elevator transition, not yet a fully bespoke multi-storey architecture pass with unique room plans, stair traversal, animated elevator doors/cab, furnishing density, authored NPC interactions or photorealistic materials.


## Integrated eight-system production push — 26 December 2026
- **Visual assets:** existing WorldKit library and PBR materials remain in place; this batch does not claim photoreal handcrafted AAA parity. Hero-asset sculpting, bespoke texture authoring, facial detail and artist review remain open.
- **Military AI:** squad roles now use distinct lead-intercept, left-flank, right-flank and rear-containment approach sectors; regression coverage checks the four sectors. Full mission enemy combat, animation, damage, tactics and mission scripting remain open.
- **NPC life:** inactive protagonists now expose commute-state and activity telemetry for work, errands, social visits and leisure; this is not yet citywide vehicle commuting or a full pedestrian society simulation.
- **Wildlife:** dogs, cats and monitor lizards now expose species-specific foraging, grooming and basking activity states in addition to roaming and player flee behavior. Full ecosystem coverage and bespoke rigged animals remain open.
- **Interiors:** the separately merged three-storey property foundation remains active; bespoke room layouts, stair traversal, animated elevator cabins/doors and dense authored furnishing remain open.
- **Traffic/vehicle physics:** integrated a distance-weighted Dijkstra road-graph route planner with vehicle route metadata, plus normalized four-corner tire load transfer under braking/cornering. Authored city lane graph, live traffic-mover route following and production rigid-body tire/contact physics remain open.
- **Animation/audio:** authored smile blend-shapes can now be driven by neutral/happy/reassuring emotion states, while spatial occlusion/interior filtering transitions smoothly to reduce filter pumping. This does not replace motion capture, full-body performance animation, phoneme-aligned lip sync or a production-recorded spatial mix.
- **Device profiling:** added a live runtime profiler for FPS, average/p95 frame time, static memory, node/geometry/physics/audio counts. It does not replace physical Android thermal, battery, input-latency and long-session testing.
- Validation is running on the eight-system-production-push-dec26 branch. No Android APK or real-phone acceptance test is claimed by this batch.


## Prototype hero asset upgrade — 27 December 2026
- Added generated PBR GLB hero assets for dog, cat, monitor lizard, river fish, crow, kite, egret, kingfisher, military guard, police officer, civilian pedestrian and vehicle cockpit interior.
- Runtime integration now uses authored dog/cat/lizard GLBs for park wildlife, a military guard GLB for patrol actors, and a police officer GLB as a pursuit-vehicle occupant. Procedural fallbacks remain so a missing imported asset does not break startup.
- Automated checks require all twelve GLBs to import as scenes with renderable child geometry and require all eight ground-animal instances to use authored GLBs.
- Asset generation is procedural PBR modeling, not photogrammetry or hand-sculpted AAA work. Civilian crowd replacement, animated animal skeletons, cockpit interaction, bespoke district architecture/interior kits, high-detail vehicle interiors and production animation remain incomplete and must not be described as finished AAA assets.


## World population and vehicle variety expansion — 27 December 2026
- Integrated a streamed population director into live world startup. Additional ambient crowd budgets: Standard 24, High 48, Ultra 72; additional traffic budgets: Standard 10, High 18, Ultra 28. These are extra to the eight interactive named pedestrians and ten core traffic vehicles.
- Crowd uses ten imported character GLBs with instance-specific material tint and available walk/idle animation. Ambient traffic cycles through sixteen catalog entries, including ten new authored vehicle GLBs.
- Added taxi sedan, sport coupe, luxury SUV, police cruiser, ambulance, city bus, delivery van, rickshaw, electric hatchback and heavy truck models.
- Wildlife budgets increased to Standard/High/Ultra: birds 16/24/40, fish 12/20/32, ground animals 12/20/32.
- Streaming keeps the additional crowd/traffic near the playable city core and hides them outside the active region. It does not simulate full population density across all distant districts. These Blender-authored procedural PBR meshes are not photogrammetry or proof of GTA VI parity; hand-sculpted AAA hero models, detailed rigged animation and district-wide population AI remain production work.


## Expanded world population and asset variety — 27 December 2026
- Added a streamed local-city ambient crowd of 24 / 48 / 72 citizens and 10 / 18 / 28 traffic vehicles for Standard / High / Ultra. These are additional to the eight interactive named pedestrians and ten core traffic actors.
- Crowd now rotates through ten distinct civilian character assets: eight existing named civilian NPC GLBs plus two new Blender-authored office-worker and high-visibility-worker GLBs. Protagonist meshes are not used as ambient crowd clones.
- Added ten new traffic GLBs: taxi sedan, sport coupe, luxury SUV, police cruiser, ambulance, city bus, delivery van, rickshaw, electric hatchback and heavy truck. Together with six existing road vehicle classes, ambient traffic can rotate through sixteen types.
- Wildlife counts now scale Standard / High / Ultra as birds 16 / 24 / 40, river fish 12 / 20 / 32 and ground animals 12 / 20 / 32. Bird, fish, dog, cat and monitor-lizard populations instantiate authored WorldKit GLBs.
- Population is streamed/visibility-managed around the playable city core and uses lightweight ambient movement; it is not a full simulation of every NPC across the entire map. Generated PBR models are procedural authored geometry, not photogrammetry or hand-sculpted GTA VI-equivalent AAA assets. Full citywide schedules, deep social interaction, production motion capture, and bespoke hero assets remain open.
