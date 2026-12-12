# Dhaka Velocity — Three Macro-Region World Layout

Status: active prototype layout. Current connector-road and rendering improvements are implemented in the Godot branch; this is not a claim that the full world is built.

## World design target

Build three large, connected, fictional country-scale territories. The current Godot prototype is a small procedural seed map; it is not yet a GTA V-sized world. The final layout should expand through streamed regions rather than loading every asset and NPC at once.

## Macro-region A — Metro Core

**Identity:** dense modern South Asian metropolis.

**Planned districts and landmarks**
- Central high-rise and mixed residential/commercial blocks.
- Grand City Mall, Starlight Cinema and Metro City Stadium.
- Police, fire and hospital services.
- Car dealerships, repair shops, fuel stations and public transport hubs.
- Dense street network, flyovers, markets, parks and waterfront promenades.

**Prototype seeds already present:** central 260 m street grid, procedural apartments/shops, service stations, bus shelters, traffic lights, six pedestrians and the first blockout pass for mall, stadium and cinema. City roads now use a shared procedural asphalt shader; five collidable connector roads link Metro Core to the airport, defence, river-port, industrial and lakeside districts. Regression checks cover the connector nodes.

## Macro-region B — Airport & Defence Corridor

**Identity:** airport logistics, aviation and restricted government/defence facilities.

**Planned districts and landmarks**
- International airport terminal, runway, taxiways, hangars and passenger/cargo aprons.
- Aircraft service and cargo logistics areas.
- Fictional defence base, training grounds, perimeter roads and controlled gates.
- Outer suburbs and highway links back to Metro Core.

**Prototype seeds already present:** east airport blockout with runway/terminal/parked aircraft; west fictional defence installation. The airport and defence access roads now physically meet the Metro Core street grid.

## Macro-region C — River-Coast & Green Belt

**Identity:** river port, industry, countryside and natural landscapes.

**Planned districts and landmarks**
- River freight terminal, container yards and warehouses.
- Industrial estate and worker housing.
- Lakeside park, countryside settlements, forests, hills and coastal roads.
- Future ferry/bridge links and scenic routes.

**Prototype seeds already present:** south river-port blockout, north industrial-estate blockout and east lakeside-park blockout. The river and industrial arterials bridge the outer blockouts to the central street grid; a parkway links the airport and lakeside park. The river port now has a shader-animated water plane, a moored cargo launch and a container gantry crane; these are visual landmarks, not yet boat-driving or cargo-job systems.

## World connectivity and scale

- Connect the three macro-regions with long highways and secondary roads; avoid disconnected showcase islands.
- Expand the playable footprint in measured tiles. Use a world-coordinate layout and region streaming before increasing map density.
- Reserve clear space for future bridges, tunnels, rail/metro corridors and mission routes.
- Keep a consistent road-width, building-scale and landmark-navigation standard.
- Current road surfacing uses a shared procedural asphalt shader rather than per-segment textures.
- City facade/crosswalk MultiMesh details use graphics-preset distance visibility ranges (110 m / 175 m / 245 m); this is a rendering optimization, not proof of a 3 GB device frame-rate target.

## Graphics production rule

Create one representative quality benchmark in Metro Core first: one street segment, one detailed vehicle, a small group of buildings, vegetation, street furniture, lighting and shadows. Approve its visual target and mobile frame-time budget before propagating the same asset/material rules to all regions.

Do not simply increase polygon counts or APK size. Prioritize reusable meshes/materials, texture atlases, LODs, occlusion/distance culling, baked/static lighting where practical, and quality tiers for low-memory Android devices.

## Functional-world rule

Treat every major destination in stages:
1. Recognizable exterior blockout.
2. Collision and reliable approach/entry.
3. Functional interior or gameplay interaction.
4. NPC/service/mission integration.
5. Performance and device testing.

A visual landmark is not considered fully functional until its interactions are implemented and tested.

## Production order

1. Stabilize vehicle handling, camera and mobile controls.
2. Lock the three-region macro layout and road connections.
3. Build and review the Metro Core graphics benchmark.
4. Improve the existing airport, defence, port, industrial and park blockouts.
5. Add major city landmarks and functional interiors in priority order.
6. Stream and optimize regions for the 3 GB RAM target.
7. Test on actual Android hardware and package release candidates.

## Honest milestone definition

The 31 December target is a playable, clearly scoped itch.io prototype/release candidate if testing and packaging succeed. Full three-territory, GTA V-scale content is a long-term expansion target; do not label the entire game complete based on a limited prototype.


## Latest verified engineering pass — 2 December 2026

The following checks passed on the `godot-cloud-build` branch in GitHub Actions (Godot 4.4.1 headless):

- Project import and script parsing.
- Main scene launch for a short 120-frame smoke test.
- Gameplay regression suite, including touch controls, traffic-light phases, character/mission/economy loops, landmark presence and day/night visuals.
- Shared procedural asphalt shader on central roads and five outer-district connectors.
- Animated river-water shader, moored cargo launch and container gantry at the south port; landmark regression checks pass.
- Collision presence on each connector road.
- Shared road mesh/collision resource reuse.
- Three graphics presets changing the distance range of batched city details.

**Not yet verified:** real Android device performance, frame rate, touch feel, memory use on a 3 GB phone, and the final visual quality on hardware. The current sport sedan still uses procedural fallback geometry because the optional detailed GLB asset is not bundled.


## Metro Core skyline benchmark — 2 December 2026

- Added a Civic Plaza landmark just beyond the north edge of the starter street grid, visually tying Metro Core to the northern arterial.
- The plaza includes a paired high-rise skyline, shared emissive glass windows, a connected civic podium, landscaped planters, benches and a landmark sign.
- Both towers have collision volumes; facade windows and mullions are batched with MultiMesh instances to limit draw-call growth.
- Regression checks now require the plaza and both towers to exist. Visual appearance and frame-time still require review on a real Android device.


## Regional navigation and skyline QA — 2 December 2026

- Each of the five inter-district arterials now receives a roadside destination sign for the airport, defence area, river port, industrial estate or lakeside park.
- Signs are positioned outside the carriageway and use shared cached box meshes/materials.
- Regression coverage checks that every connector has both a collidable road and a wayfinding sign, and that both civic towers have collision plus batched facade geometry.


### Civic tower facade specification

- Both landmark towers now use four-sided glass-window batches, side-facing panes, vertical mullions and floor bands.
- A rooftop service core and emissive aviation-style beacon add skyline detail without introducing additional real-time lights.
- The smoke suite checks for five or more facade MultiMesh batches per tower, including the side glass and architectural trim.


## Airport airside benchmark — 2 December 2026

- Added runway threshold piano-key markings, a paved taxiway connected to a terminal-side aircraft apron, four stand guidance lines and a batched emissive runway-edge light strip.
- Airport lighting markers are grouped into a single MultiMesh batch; no extra real-time shadow-casting lights are introduced.
- Regression checks require the taxiway/apron and batched runway edge lighting to exist. Aircraft movement, boarding and flight gameplay remain future systems.


### Airport terminal and control tower

- Added a collidable air traffic control tower with a four-sided glazed control cab, batched window panes and roof beacon.
- The landmark complements the runway threshold markings, taxiway, apron and stand guidance lines.
- Regression coverage checks the tower's physical body and batched glazing; aircraft/ATC simulation is not implemented.


### Airport terminal facade benchmark

- Added a panoramic reflective-glass frontage, batched mullions, a sheltered canopy and a departures sign to the airport terminal.
- The terminal windows and frames use MultiMesh batches rather than one node per pane.
- Regression checks require both glazing batches; interior check-in, boarding gates and passenger flows remain future work.


## Apartment rear-facade pass — 2 December 2026

- Procedural Metro Core apartment blocks now receive rear-facing glass windows, vertical and horizontal window frames, and floor-band trim rather than leaving the back wall visually blank.
- Rear facade elements use named MultiMesh batches so regression checks can verify the windows and frame groups are present without adding one node per window.
- This pass preserves the existing front balconies, external AC units, rooftop solar panels, antennas and clotheslines.


### Apartment side-facade framing

- Both side elevations now receive vertical and horizontal window-frame batches around the existing side glazing.
- Rear and side elevations are now explicitly covered by named smoke-test batches, reducing the risk of a polished front facade hiding blank or unfinished building backs.


## Enterable shop streetfront pass — 2 December 2026

- The starter enterable shop now has a striped canopy, fascia, support posts, framed display windows and a warm entrance light.
- The shop remains a walk-in location with its existing door, counter, shelves and shopkeeper; the streetfront addition is visual and does not change its interaction flow.
- Regression checks verify the shop and its streetfront mesh group exist.


### Metro Core block variety correction

- The original block seed formula accidentally made every generated block seed divisible by 24, causing the shop-selection rules to classify nearly every building as a shop.
- The seed now includes a deterministic coordinate interaction term, producing a varied mix of shop-front and residential/commercial apartment facades across the grid.
- Generic buildings are named separately from the one true enterable starter shop, so world objects and smoke tests can distinguish them reliably.


### Building-type regression coverage

- Smoke tests now require both residential apartment blocks and non-enterable commercial buildings in the procedural street grid, in addition to the one enterable starter shop.


## Metro Stadium visual benchmark — 2 December 2026

- Added white pitch boundaries, halfway line, segmented centre circle, two goal frames with lightweight net bars, and emissive LED floodlight banks.
- Pitch lines and floodlight lamps use MultiMesh batches; the stadium lighting detail uses emissive materials instead of adding more real-time lights.
- Regression checks verify both goal frames, the centre-circle batch and all twelve floodlight fixtures.


## Grand City Mall frontage benchmark — 2 December 2026

- Replaced 21 individual front-window meshes with a shared MultiMesh glazing batch and two architectural frame batches, reducing separate scene nodes while retaining the same pane layout.
- Added a cantilevered entrance canopy, paired columns, fascia trim and nine emissive downlights.
- Regression checks verify all 21 panes, both mullion directions and the nine entrance LED fixtures.


## Starlight Cinema frontage benchmark — 2 December 2026

- Added three glass entrance doors with batched metal frames, two poster panels, a covered entry canopy and a 19-bulb emissive marquee border.
- Cinema frontage detail is grouped under one named scene node and uses MultiMesh for repeated glass doors and marquee lamps.
- Regression checks verify the three entrance panes and all nineteen marquee fixtures.


## Landmark collision pass — 2 December 2026

- Added dedicated collision-only StaticBody3D volumes for the Grand City Mall, Starlight Cinema and Metro Stadium bowl.
- These collision bodies are separate from the visual meshes so they add no duplicate rendering geometry.
- Regression tests require all three major landmarks to have physical collision shapes; they are still non-enterable buildings/venues at this stage.


### Bus shelter collision pass

- The four Metro Core bus shelters now have collision volumes on their four steel support posts and bench, preventing the player from walking through the main structural props.
- Regression tests require at least five collision shapes per shelter.


## Protected pedestrian crossings — 3 December 2026

- The central Metro Core traffic junction now has four dedicated pedestrian signal heads, each with separate WAIT and WALK lamps.
- The vehicle signal cycle adds a short all-red clearance phase after both vehicle directions have completed their green/yellow phases. Traffic cars stop during this clearance window; pedestrian WALK lamps illuminate only during that protected interval.
- The five-phase cycle returns to the original vehicle green after the 1.5-second crossing window. This is a basic timed crossing system; pedestrian NPCs are not yet routed across the marked zebra crossings.
- Regression tests verify all four pedestrian signal heads, default WAIT state, all-red phase, WALK illumination and return to WAIT when traffic resumes.
- CI scene/gameplay checks are the verification target. Real-device timing, readability and FPS remain untested.

### NPC use of protected zebra crossings — 3 December 2026

- Added two named crossing pedestrians at the central junction. They remain at the curb while vehicle traffic has a green/yellow phase and begin walking across the zebra crossing only when the pedestrian WALK lamps are active.
- The all-red pedestrian window is 6.5 seconds, sized for the prototype's 17.2 m crossing at approximately 3 m/s. Once they reach the opposite curb they wait for the next safe crossing cycle rather than walking back and forth during one WALK phase.
- The crossing state is intentionally lightweight and updates within the existing pedestrian loop; no additional per-frame scene nodes or navigation server are introduced.
- Regression coverage verifies both crossing NPCs, their wait state, movement during WALK and return to waiting when vehicle traffic resumes.
- The regression suite also positions traffic vehicles on both approaches and verifies that both remain stopped throughout the pedestrian WALK interval. NPCs reverse their crossing direction at the far curb and can use the next protected window to return across the junction.

### Player vehicle visual benchmark pass — 3 December 2026

- Both player vehicle variants now receive reusable performance brake-disc meshes, red brake calipers, five-spoke metallic alloy details and center hubs at each wheel.
- Sport and SUV body kits gain framed side glazing, door shut-lines and brighter mirror faces to improve silhouette readability and material separation.
- The details reuse shared meshes/materials within each vehicle build. No external model dependency or texture download was introduced; the car remains procedural until a properly licensed, bundled GLB is available.
- Regression checks assert four brake discs per vehicle and twenty sport-car alloy spokes. CI can validate node creation and scene launch; visual quality, draw-call cost and mobile frame time still require actual device review.


## Player vehicle entry and exit interaction — 3 December 2026

- The on-foot character now receives a contextual **ENTER VEHICLE** prompt only when close to the player's car; the action button changes to **EXIT** while driving.
- Entry and exit use a hinged driver-side door with visible body panel, glazing and trim. A short tween animates the character approaching the driver door, the door opening, the character sitting/standing, and the door closing.
- The exit flow places the character beside the car, stops vehicle input/audio, then animates the character to a standing pose. The enter/exit action is locked during the animation to prevent duplicate touch activation.
- Regression checks verify the hinged door, visible panel/window and interaction button. The animation is procedural placeholder motion; a full skeletal walk/sit animation and per-vehicle door rigs remain a later character-animation pass.
- Godot headless CI validates script parsing and scene setup; actual touch feel and animation timing still require Android device review.


## User-supplied Super3D sport sedan asset — 3 December 2026

- Inspected the user-uploaded `DhakaVelocity_Super3D_SportSedan(1).glb` as a GLB 2.0 binary. It is approximately 7.1 MiB and parses successfully.
- The asset contains 90 geometry resources, 33 glTF nodes, 5,452 triangles, one embedded PNG texture, one material, and separately named wheel/tire, forged-alloy-rim, wheel-hub, ventilated-brake-rotor, body, glass/cabin, dashboard, center-console, sport-seat, lamp, grille and rear-wing parts.
- Measured overall bounds are approximately 2.39 m wide × 1.39 m high × 4.46 m long, which is already in a plausible passenger-car scale. The GLB contains no skeletal animation; wheel rotation/steering must be driven by the game.
- The vehicle builder already contains a guarded GLB integration hook for `res://Assets/DhakaVelocity_Super3D_SportSedan.glb`. It keeps the CharacterBody3D collider and alternate SUV, hides the procedural sport-car visual when the GLB is present, and falls back to the procedural model when the asset is absent.
- The uploaded file is not yet in the GitHub project tree, so it is not yet imported or active in the game. The current upload-to-repository bridge does not expose a direct binary transfer operation; do not mark the model integrated until the exact GLB is present at the expected project path and the Godot import/runtime checks pass.
- Next integration checks: normalize the model's forward/up axes and origin against the existing vehicle controller; align four wheel pivots with the model's wheel centers; connect wheel rotation and front-wheel steering; verify camera, collision, driver-door placement and vehicle paint selection; then inspect the imported scene and test on Android. No Android performance claim is made before device testing.


## Engineering update — 6 December 2026

- The optimized production Super3D sedan GLB is now committed at `Assets/DhakaVelocity_Super3D_SportSedan_Optimized.glb` and is loaded by the Godot branch; the earlier 3 December notes above describe the pre-upload state and are superseded for current asset status.
- The latest successful Godot validation run `47611278447` confirms the production asset path, script import, scene startup and gameplay regression checks.
- The regression suite now checks a separate steering-wheel mesh on both the imported sedan and alternate SUV.
- The 6 December validation does not establish real Android device performance or a completed APK build.


## Production-asset CI hardening — 6 December 2026

- The Godot validation workflow no longer generates a substitute sedan fixture during CI.
- The gameplay regression suite explicitly requires the optimized production sedan GLB at its committed project path and fails if the runtime silently falls back to a test fixture.
- The fixture builder remains available for local development, but a fixture can no longer make the production-asset regression checks pass.


## Irregular mainland, coast and reserved expansion gate — 12 December 2026

- The active world remains one connected playable mainland; no additional macro-region is instantiated in this pass.
- Replaced the visible square/rectangular ground silhouette with a triangulated, irregular landmass outline. A sand-coloured coastal band separates land from the surrounding open sea.
- Added a large subdivided sea surface with animated water shading and a procedural terrain material that varies grass, soil and sparse vegetation tones across world-space UVs.
- Preserved the existing broad ground collision underneath the new visual surfaces so current roads, landmarks, district connectors and player movement remain compatible.
- Reserved a fixed northbound expansion gate named `World_Expansion_Gateway` with slot ID `NORTH_EXPANSION_01`. It is a connection stub only; it does not create either of the deferred regions.
- Regression checks cover the triangulated land surface, sand shoreline, subdivided sea plane and stable future-region anchor.
- The landform is a first-pass procedural coastline, not a final GTA V-scale heightmap or a full real-world coastline. Terrain elevation sculpting, river branching, beach detail, biome transitions, navigation-map integration, LOD/streaming and Android device performance remain subsequent milestones.
