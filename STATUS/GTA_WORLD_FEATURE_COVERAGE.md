# GTA-Style Open-World Coverage Audit — Dhaka Velocity

Last reviewed: 2026-12-17

Status: audit baseline added to the project repository; feature rows below are not marked complete unless backed by existing implementation evidence.

This is a feature-coverage plan for the existing mainland only. It is a reference and production checklist, not a claim that every listed feature is already implemented. Dhaka Velocity must use original Dhaka-inspired designs, names, audio and story content; it must not copy Rockstar game assets or branding.

## Reference basis

- Rockstar's official GTA V page highlights high-fidelity graphics options, faster loading, immersive controls and 3D audio: https://www.rockstargames.com/gta-v
- Rockstar's official GTA VI page presents Leonida/Vice City, character-led story, soundtrack/radio and a large world: https://www.rockstargames.com/VI
- Rockstar's official GTA VI media gallery includes world, character, vehicle and location references: https://www.rockstargames.com/VI/media
- The GTA V game manual documents open-world activities, stores, armored transports, races and other free-roam events: https://dlassets-ssl.xboxlive.com/public/content/4f0a3089-ba2c-4f3d-9e38-102a41cbd885/GameManual/bffef18e-3f19-4190-a9b1-75402359b13b/en-AU/index.html

## Current implementation evidence and gaps

| Domain | Current project evidence | Remaining production work |
|---|---|---|
| Mainland geography | Existing 260m x 260m 5x5 street grid, expanded mainland scale, terrain, river/water edges and authored districts | Irregular coastline and riverbank shaping, district-specific road layouts, bridges and connected road graph across the expanded map; verify every landmark remains spaced correctly |
| Roads and traffic | Six ambient traffic vehicles, traffic signals, same-lane following/braking, bus routes and emergency response | Route-following across every road segment, lane changing, junction right-of-way, congestion propagation, obstacle avoidance, parking, vehicle spawning/despawning and traffic density scaling |
| Road graph | New deterministic 25-intersection graph and shortest-path planner | Connect graph waypoints to actual road geometry and integrate vehicle steering, lane occupancy, traffic lights, police and emergency routing |
| Vehicles | Player sport sedan, SUV and motorcycle visuals; suspension/tire response aids, wet grip, ABS/TCS, gear/RPM HUD and spatial procedural engine/exhaust/horn sounds | Full RigidBody3D wheel/tire contact solver, per-wheel ray/shape suspension, steering geometry, drivetrain/differential, traction on varied surfaces, recorded licensed audio, and full vehicle handling validation |
| Vehicle catalog | Existing sedan, SUV, motorcycle and traffic classes including CNG, microbus, MPV, pickup and bus | Bespoke high-detail original meshes, correct proportions, material sets, LODs, collision proxies, wheel rigs, interiors, lights and damage variants for each class |
| Vehicle damage | Component health, breakable parts, localized damage marks and dent presentation | Mesh/vertex or panel deformation, detach/re-attach workflows, glass fracture, wheel alignment damage, suspension failure and repair animation |
| Characters and crowds | Three protagonists, character switching, autonomous routine director, pedestrians and relationship state | More varied rigs and animation blends, crowd schedules, pedestrian avoidance, contextual reactions, shop/transport interactions and CPU-budgeted crowd streaming |
| Interiors and buildings | Protagonist homes with bedroom/living/dining furniture kits, institutions, shops, transit and authored WorldKit assets | Fully enterable multi-storey interiors, stairs/elevators, doors, room-specific lighting, usable furniture, business interiors and optimized interior streaming |
| Public transport | City buses and river cargo launch assets/systems | Complete route stops, passenger boarding/alighting, schedules, fares, traffic-aware route timing, boat steering and docks |
| Emergency and law | Police pursuit, traffic law, emergency dispatch and response | Road-graph routing, search/perimeter behavior, incident escalation, roadblocks, tow/recovery and more complete pedestrian/vehicle witness reactions |
| World activities | Story missions, races, businesses, properties, collectibles, banking, facilities and passenger trips | More authored side activities, dynamic events, delivery/taxi/bus jobs, vehicle dealership, repair/tuning, recreation, shops, sports and discoverable locations |
| World simulation | Day/night, weather controller, lighting, vegetation, street furniture, surface material/normal detail | Weather-specific road response, puddles, wind, seasonal variation, wildlife, ambient sound zones, more reactive water/foliage and district-level schedules |
| Audio | Procedural engine/exhaust/horn tones, two audio players and spatial audio nodes | Recorded multi-layer engine/transmission/exhaust recordings with appropriate licenses, tire/road/weather ambience, radio and occlusion/reverb zones |
| Rendering | Runtime PBR tuning, GLB assets, embedded albedo/normal detail, shadow policy and MultiMesh tuning | High-quality LODs, occlusion, texture streaming, impostors, baked lighting where suitable, GPU/CPU profiling and quality tiers for Android |
| Device performance | New CSV recorder samples FPS, frame time, static memory, object and node counts | Moto G67 Power 5G test sessions, input latency, thermal readings, battery draw, memory peaks, long-session stability and graphics preset acceptance |

## GTA V free-roam feature catalogue to adapt

The official GTA V manual documents these world-facing feature families. They are reference categories to reinterpret for Dhaka, not a requirement to copy Rockstar's exact content or fictional brands.

- **Character identity and progression:** three-character switching, separate daily lives, player skills, stamina, driving and flying progression, first-person and third-person cameras.
- **Vehicle life:** vehicle entry/exit, horns, camera modes, customization garages, paint, wheels, body upgrades, car wash and varied land/air/water transport.
- **Retail and services:** clothing, barber/hair styling, tattoos, convenience stores, fuel stations, police stations, hospitals, public transport and commercial property.
- **Activities:** street/off-road/water races, flight school, parachuting, darts, golf, shooting-range challenges, tennis, triathlon, yoga, hunting, boating and underwater exploration.
- **Entertainment and media:** in-world phone/internet, radio stations, television, cinema and location-specific ambient audio.
- **Economy and dynamic events:** personal bank/cash, stock-market-like investments, purchasable businesses with recurring income, store robberies, armored transport events, heists and police escalation.
- **World variety:** dense city blocks, suburbs, industrial zones, rural settlements, coast/water, open countryside, wildlife and distinct local services.

For Dhaka Velocity, the adaptation should prioritize culturally plausible Bangladeshi equivalents: rickshaw/CNG/taxi/bus/launch transport, markets, tea stalls, repair garages, fuel stations, river terminals, local sports and festivals, police/fire/medical services, neighborhood businesses and story-linked side activities.

## Update — 2026-12-18 implementation work

The following new systems have been added to the current development branches. They remain subject to the current Godot CI runs and, where applicable, real Android testing.

- **Rigid-body physics prototype:** a separate four-wheel `RigidBody3D` scene now has independent wheel-contact raycasts, spring/damper suspension, steering, combined longitudinal/lateral tire forces, braking and a mobile-control setter. It is intentionally not the live player vehicle until handling and Android performance are accepted.
- **Vehicle models:** the Blender asset pipeline now generates an original detailed Dhaka Velocity SUV with a cabin, dashboard, seats, glass, lighting, trim and mechanical details, plus an original motorcycle with frame, engine fins, tank, seat, forks, brakes, wheels, mirrors and exhaust. Runtime animated wheel rigs are retained for the SUV.
- **Recorded audio acquisition:** a build script searches Openverse for CC0 engine-idle, gear-shift and exhaust recordings, downloads them in their original MP3/WAV/Ogg format to avoid double lossy transcoding, and writes a source/license manifest. Runtime players are wired for engine loop, gear changes and exhaust bursts, with procedural fallbacks. Actual recordings are not confirmed in the repository until the asset build workflow succeeds.
- **Body deformation:** collision impacts now call a MeshDataTool-based localized vertex deformation pass on named exterior body meshes and recalculate normals. It is visual geometry deformation; collision shapes are not reshaped and need separate validation.
- **Traffic routing:** the graph now connects the Metro Core grid to airport, defence, river-port, industrial, university and lakeside arterial nodes. Ambient traffic has route assignment, lane-offset waypoints, heading-based following/braking, junction phase handling and emergency-vehicle yielding. Neighbourhood local roads, adaptive lane changes, congestion-aware rerouting and complete citywide signal coordination remain.
- **Device profiling and APK path:** telemetry records FPS, frame time, physics time, static memory, renderer memory, object count and node count. The Android APK workflow now builds the world assets and CC0 audio before exporting an ARM64 debug APK. The Moto G67 Power 5G still needs hands-on acceptance; thermal state, touch latency, battery drain and sustained performance cannot be verified from CI.

## Moto G67 Power 5G manual acceptance procedure

The debug APK workflow produces an ARM64 APK. After a successful run, download the artifact from the corresponding GitHub Actions run on the phone, extract the APK and install it. Android may ask permission for the browser/file manager to install apps.

1. Open the game and confirm the debug overlay appears. It reports FPS, frame time, physics time, static memory, renderer memory and the latest touch-to-physics response.
2. Drive the same route for at least 10 minutes, including turns, braking, traffic junctions, weather changes and the airport/university arterials. Note average FPS and visible stutters.
3. Test throttle, brake, handbrake, steering buttons, virtual steering wheel, character switching, camera and pause/menu touch response.
4. Check the phone's battery/thermal information during the run and immediately afterward. Godot's portable performance API does not expose a reliable device temperature sensor, so temperature must be recorded from the handset's own diagnostics or a trusted device-info utility.
5. Repeat after the phone cools. Compare FPS, memory and touch response; stop if the phone becomes uncomfortably hot or the game becomes unstable.
6. Check engine idle/rev, gear shift and exhaust playback, and trigger low-speed and higher-speed body impacts to review the panel dents.

The CSV is stored at `user://device_profile.csv` inside the app's private data area. The on-screen debug overlay is the immediate phone-side readout; the CSV is available for later extraction when an authorized app-data export route is added.

## Updated remaining acceptance work

1. Godot import/parse and gameplay smoke tests must pass on the latest PR heads, including the four-wheel ray-contact and mesh-deformation tests.
2. Asset generation must produce and validate both new GLBs and all three CC0 audio recordings; verify the manifest and in-game playback.
3. Test the separate RigidBody prototype on wet/dry roads, braking, turning, collision recovery and mobile control response before considering a player-controller migration.
4. Extend the road graph from major arterials into all neighbourhood/service roads, add safe lane changes, parking, obstacle avoidance and coordinated per-junction signal states.
5. Export the ARM64 APK and run it on the Moto G67 Power 5G. Record sustained FPS, frame-time spikes, memory, battery and thermal state over a long session, plus touch-control response.
6. Review in-game screenshots and captured gameplay at the target phone resolution. Do not infer GTA VI-level visual quality from asset names, mesh counts or code alone.

## Production gates

1. **Correctness gate:** Godot import, parse, scene launch and gameplay smoke checks must pass before a change is merged.
2. **Visual gate:** review generated in-game screenshots at native resolution; do not equate a GLB filename or material count with finished visual quality.
3. **Simulation gate:** test normal, wet and low-grip driving; braking; steering; collisions; traffic junctions; police and emergency routing.
4. **Android gate:** profile on the actual Moto G67 Power 5G; record sustained FPS, frame-time spikes, memory, thermal state, controls and crash-free duration.
5. **Content gate:** confirm every added district/asset has a gameplay purpose, collision, LOD/material budget and a place in the existing map. Keep the two reserved macro-regions out of scope.

## Immediate next implementation sequence

1. Pass and merge the vehicle parse fix; then pass the stacked road-graph/telemetry checks.
2. Integrate graph routes with live traffic, lane selection, intersections and emergency/police route planning.
3. Prototype a separate four-wheel RigidBody vehicle scene and compare it against the current mobile controller before switching the player car.
4. Build original high-detail SUV, motorcycle, CNG, microbus, pickup and bus models with interiors and LODs.
5. Add licensed recorded vehicle audio and a tested panel deformation pipeline.
6. Generate Android builds and complete real-device profiling before setting performance targets or claiming acceptance.
