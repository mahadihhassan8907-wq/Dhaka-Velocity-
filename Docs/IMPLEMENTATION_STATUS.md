# Dhaka Velocity — Implementation Status

**Working branch:** godot-cloud-build  
**Engine:** Godot 4.4.1  
**Scope:** Android-first, free-only development; no APK export is part of the current work.

## Verified existing systems
- Procedural Metro Core scene and city landmarks.
- Three selectable protagonists, on-foot movement and camera modes.
- Sport sedan and SUV visual/garage options.
- Touch steering, accelerator, brake, reverse, nitro, drift and horn.
- Ambient traffic vehicles, traffic lights, protected pedestrian crossing routines.
- Ambient pedestrian patrol, avoidance and dialogue.
- Day/night, graphics presets, shop/service interactions, wallet/reputation and personal missions.
- ConfigFile save/load for settings, player progress, fuel and vehicle condition.

## New systems added in this work
| System | Code status | Current scope |
|---|---|---|
| Realism & Interaction Specification | Added | Architecture, priorities, event contract, performance budgets and acceptance tests |
| VehicleDamageModel | Expanded; latest CI pending | Contact-zone classification, severity-scaled chassis/engine health, separate component health, cumulative zone deformation data, collision feedback metadata, component repair quotes and paid repair/reset, cooldown and save/load |
| Vehicle collision integration | Added | Relative-velocity evaluation, local contact point, persistent damage, immobilized wreck state |
| Vehicle damage presentation | First-pass visuals integrated; expanded model metadata CI pending | Zone-based scrape meshes, hide-on-break component visuals, wreck fire and blast particles; collision model now emits spark/debris feedback metadata and stores deformation values; these are not yet rendered as physical sparks, glass shards or bent body meshes |
| Wreck recovery | Added | Service action can tow a wreck to the nearest service point for a fixed recovery fee |
| PedestrianImpactModel | Added | Speed-scaled startled/injured/seriously-injured/unconscious/fatal classification; fatal NPC state is non-graphic and shown as WASTED |
| Pedestrian collision integration | Added | Injury states pause NPC movement; fatal NPCs are hidden and returned to their spawn after the response timer; WASTED feedback persists briefly |
| EmergencyResponseSystem | Added on feature branch; pending main-branch CI | Lightweight ambulance with alternating beacons, bounded dispatch queue, up to two active units, direct approach/onscene/return phases; arrival assists non-fatal NPCs |
| Automated tests | Added | Damage zone, impact cooldown, persistence, total-wreck, scrape/fire/blast presentation, pedestrian severity/WASTED classification and ambulance dispatch movement |

## Not yet implemented (do not mark complete)
- True mesh deformation and physical glass shards; per-part health and repair state exist, but deformation is currently stored as damage data rather than deforming the rendered body mesh. Door detachment is still a visual hide/jam simulation, not a separate rigid-body door.
- Real-time open-door impact detection and door-jam states.
- Rendered spark showers and spawned glass debris; collision feedback is currently emitted as deterministic metadata for the presentation layer. Explosion impulse, nearby-object damage and secondary-fire propagation are not implemented; current blast is a bounded particle presentation only.
- Road-aware ambulance pathfinding, siren audio, police dispatch, traffic yielding and full emergency mission/recovery completion; current ambulance follows a direct approach/return path.
- Player-character death/WASTED and respawn system; current WASTED state applies to NPC fatal incidents only.
- Component repair pricing and model-level repair/reset are implemented; the in-game garage still lacks a component selection and itemized repair UI.
- Physical Android device validation and performance profiling.

## Phase 20 — localized vehicle body damage presentation

- Added ten dedicated low-poly recessed dent patches for the vehicle impact zones (front, rear, both sides, four corners, roof and underbody).
- Each patch uses a subdivided surface with an inward-bowed center and paired fold creases; its visibility and footprint are driven by the persistent panel-deformation value from VehicleDamageModel.
- The dent meshes are presentation overlays, not destructive edits to the authored GLB source mesh. They are intentionally lightweight and reset with the existing paid repair/recovery flow.
- Added regression checks for all ten zones, hidden pristine panels, and a deformation-driven front-corner dent.
- This improves visible crash feedback but does not yet provide full soft-body deformation, physically detached doors or persistent individual glass shards.

## Current validation gate
The GitHub Actions Godot validation workflow must pass script import, scene startup and gameplay regression smoke tests after each integrated change. A headless pass is not a substitute for a real Android device test.

## Next implementation sequence
1. Pass CI for the current feature branch, then merge the verified work into godot-cloud-build.
2. Integrate the new component repair quote into the garage UI; render the collision spark/debris metadata and add true mesh deformation / physical door separation where the mobile budget allows.
3. Replace direct-line ambulance movement with road-aware routing and traffic-yield behaviour; add siren and dispatch feedback.
4. Add full component repair pricing, player WASTED/respawn rules and emergency recovery missions.
5. Improve panel deformation and secondary fire/blast consequences within Android performance budgets.
6. Run a final regression and request the user's phone-side playtest.

A row marked “Added” means code exists; it does not mean the full production feature is complete.


## Emergency response polish (latest batch)
- Ambulance siren now stops on arrival at an incident and remains silent during the return leg; the siren node is checked safely before playback changes.
- Runtime smoke coverage now exercises dispatch acceptance, duplicate-incident rejection, arrival transition, siren cutoff, return transition, cleanup and response-count integrity.
- These changes are source-committed; GitHub Actions validation is required before marking them verified on the target engine/device.


## Whole-game visual upgrade — Phase 6
- Added a procedural concrete facade shader with layered surface noise, subtle weathering, lower-wall dirt variation and physically based roughness; applied to generated city apartment/commercial building shells.
- Added a lightweight wind-animation and canopy colour-variation shader to the mainland forest MultiMesh, with wind amplitude scaled by the selected graphics preset.
- Reworked the shared asphalt shader with multi-scale aggregate, stains, fine grain and restrained animated wet-sheen glints. The effect is deliberately subtle for mobile compatibility.
- Refined shared city material roughness/specular response and added clear-coat response to the player sedan/SUV paint across the three graphics presets.
- Added regression checks for architecture shader assignment and wind-driven forest material setup.
- This is a broad material/lighting pass, not a completed replacement of all prototype geometry with high-poly authored assets; interiors, unique building meshes, full character/vehicle animation and real-device profiling remain future work.


## World lighting and atmosphere — Phase 7
- Added time-aware filmic grading that gently warms twilight, cools/darkens night, and lowers saturation/brightness in rain.
- Adjusted indirect sunlight energy under rain and tuned night emissive glow by graphics preset without enabling glow on the lowest preset.
- Added runtime regression checks for day/night grade differences and rain indirect-light response.
- These changes refine existing sky/fog/day-night systems; they do not constitute full real-time global illumination or ray tracing.


## Phase 8 — Authored world asset integration
- Added a Blender-based original asset kit for six traffic vehicle classes, a city bus, tropical tree and street kiosk.
- Integrated the GLBs into live traffic, public transport, city landscaping and selected transit stops, retaining simple collision proxies and existing animated wheels/brake lights.
- Added CI checks that generate the kit before Godot import and assert that the GLBs appear in the running scene. Android export now generates the same assets before packaging.
- A dedicated workflow commits generated GLBs to Assets/WorldKit after the phase is merged.
- This phase replaces selected generic procedural silhouettes; it does not complete every 3D asset in the open world and does not claim GTA V/VI fidelity.
- Added modular apartment and office-tower GLBs with repeated glazing, balcony/AC details, rooftop water tanks and curtain-wall elements; the city-building runtime uses these instead of generic procedural shells where available.


## Phase 9 — Street furniture and traffic infrastructure
- Added original GLB models for streetlights, traffic signals, speed cameras and bus-stop shelters/benches.
- Integrated the GLBs into live city infrastructure while retaining dynamic signal lamps, street lighting, speed-camera flash effects, transit labels and collision proxies.
- Extended runtime regression tests to verify each authored street prop is instantiated in the live world.


## Phase 10 — Rural settlement assets
- Added a detailed single-storey rural home, open produce market stall and utility distribution pole GLBs.
- Integrated authored homes across the four existing rural settlements, a market stall in South Market Village and utility poles along rural road links.
- Preserved existing house collision proxies and extended live-scene regression tests.


## Phase 11 — Dedicated rigged pedestrian models
- Expanded the character generator to eleven unique original rigged GLBs (three protagonists and eight named NPCs).
- Pedestrian runtime now loads Rafi, Nila, Imran, Sadia, Kamal, Tania, Ayan and Mira as distinct models with their own visual silhouettes and the shared rigged walk animation system.
- Added regression checks that require eight distinct NPC model roots and working animation players.


## Phase 18 — Cinematic Main Menu, Mission Mode and Pause Menu
- Replaced the compact start panel with a full-screen, dark cinematic main menu, navigation rail, story summary and direct Mission Mode entry.
- Added a dedicated Mission Mode screen with three protagonist profile cards and all nine authored personal story chapters (three per protagonist).
- Chapter cards display AVAILABLE, IN PROGRESS, COMPLETED or LOCKED states based on each protagonist's saved story progression; only the next sequential chapter can be launched.
- Selecting an available chapter switches to that protagonist's saved on-foot location, presents the existing story briefing and starts the current mission without resetting story progress.
- Rebuilt the in-game pause overlay with a dimmed full-screen backdrop, quick-access navigation, mission mode entry, save/settings/stats/services and return-to-main-menu actions.
- Added runtime smoke checks for all nine chapter buttons, menu navigation, pause/resume state and Mission Mode screen visibility.
- Profile cards render each original protagonist GLB inside a dedicated, one-shot 3D SubViewport portrait with separate lighting and a cinematic color backdrop. Mission progress labels and chapter availability refresh from saved story state whenever Mission Mode opens and after a chapter completes. The UI is a project-original design inspired by cinematic open-world menu conventions, not a reproduction of GTA V/VI assets.
- GitHub Actions validation is the required gate before this phase is marked verified; Android touch-layout and device performance still require phone-side testing.


## Primary open-world visual expansion — Phase 19 (in progress)

- Refined the expanded mainland height profile with a second, smaller-scale rolling-relief layer while preserving the existing Metro Core elevation and starting area.
- Increased the non-urban terrain heightfield resolution from 24 m to 20 m; the visual terrain and its static collision continue to share the same generated surface.
- Added a deterministic 850-clump target grassland MultiMesh layer across open fields. It avoids the Metro Core, rural settlement footprints, the main radial road corridors and the eastern river corridor; it has no per-clump physics bodies and disables cast shadows to control mobile cost.
- Added runtime regression checks for the denser terrain grid and instanced field detail.
- This is the first visual-detail pass, not a completed GTA VI-scale world. Further district density, authored landmark assets, road-side props, biome transitions, LOD tuning, Android frame-time and memory profiling remain in progress.


### Phase 19 continued — layered natural vegetation

- Expanded deterministic forest-belt placement from 44 to 56 candidate trees per belt cluster, retaining MultiMesh instancing and the existing city-core exclusion.
- Added a 420-clump target low-shrub layer across open mainland fields, excluding the Metro Core, village compounds, radial road corridors and the river corridor.
- Added up to 300 instanced reed clumps along both banks of the eastern river to create a more legible wetland transition.
- Added smoke-test assertions for shrub and riverbank vegetation layers. These visual layers are intentionally collision-free and use distance visibility limits to reduce mobile rendering cost.


### Phase 19 continued — authored mainland destination assets

- Extended the original Blender WorldKit with three new GLB landmarks: a detailed neighbourhood mosque, a multi-pump fuel station and a roadside tea stall.
- Integrated the mosque into the north river village, the tea stall into the south market village, and the fuel station beside the western mainland arterial. Each uses an authored GLB visual with a lightweight collision proxy where needed.
- Raised the automated WorldKit asset-count gate from 24 to 27 and added scene regression checks for all three destinations.
- The new vegetation and destination pass is still subject to the latest full Godot import and runtime regression result; Android-device frame time and memory remain unmeasured.


### Phase 19 continued — authored transport, industrial and wet-weather visuals

- Replaced the airport's block-built placeholder aircraft with an authored commercial airliner GLB including fuselage, wing surfaces, turbofan nacelles, cabin glazing, tail surfaces and landing gear; a lightweight collision proxy is used.
- Replaced the river port's block-built cargo launch with an authored vessel GLB with hull, deckhouse, containers, bridge glazing, safety rails and mooring fittings.
- Replaced the four simple industrial-estate factory blocks with four authored warehouse GLB instances featuring corrugated cladding, loading bays, roof vents, clerestory glazing and safety details.
- Enhanced the river and open-sea shaders with fine wave variation and view-angle highlights.
- Connected the shared asphalt shader's wetness parameter to the rain toggle, so the roads visibly become glossier during rain and return to the dry material state when weather clears.
- Added runtime checks for the new transport and warehouse assets and rain-driven asphalt wetness. Full validation of this accumulated pass is pending the latest CI run; Android-device profiling is still outstanding.


### Phase 19 continued — suburban residential belt

- Added an authored two-storey townhouse GLB with balcony, glazing, roof equipment, solar panel, garage frontage and garden details.
- Added four separate suburban neighbourhood pockets between Metro Core and the outer destinations. Each contains three townhouse GLBs, a short local road/sidewalk layout, tree planting and simple house collision proxies.
- Added scene regression checks for all four neighbourhoods and their twelve authored homes; the WorldKit asset gate is now 31 GLBs.
- The neighbourhood belt is intended to make the transition between dense city, outer districts and countryside feel less abruptly empty.


### Phase 19 continued — quality-tiered GLB visibility

- Imported WorldKit GLB mesh nodes now receive quality-tiered distance visibility. Major landmarks remain visible farther than small roadside props; the three presets use progressively longer visibility distances.
- The Performance preset disables imported GLB mesh shadows to reduce mobile GPU work; Balanced and Quality retain their higher visual settings.
- Added a runtime assertion that imported industrial landmark meshes retain the expected visibility distance at Balanced quality.


- Added warm authored streetlights to each suburban pocket; these are included in the existing day/night lighting cycle and use shadow-free OmniLight3D sources for mobile cost control.
- Adjusted the short neighbourhood access lane so it terminates before the townhouse frontage rather than crossing a house footprint.


### Phase 19 continued — lakeside park destination

- Added a new authored lakeside pavilion GLB with a raised stone deck, timber columns, slatted roof, built-in seating, glass screens and lantern details.
- Integrated the pavilion into the eastern lakeside park with a connecting pedestrian path, extra benches and warm street lighting tied to the day/night system.
- Added a runtime asset-presence check and raised the WorldKit CI requirement to 32 GLBs.


## Handcrafted AAA asset production — pipeline established (not asset-complete)

- Added `Docs/AAA_ASSET_PRODUCTION_PIPELINE.md` defining the artist-authored production workflow, required deliverables and acceptance gates.
- Added `Tools/WorldKit/aaa_asset_manifest.json` to track asset groups, production order, evidence requirements and blockers.
- The manifest deliberately does not mark procedural outputs as handcrafted. An asset can only be approved after an editable artist-authored Blender source, reference provenance, production UV/PBR maps, LODs, in-engine review and CI evidence are present.
- This establishes the production process; it does not mean every existing asset has been replaced. The complete asset inventory still needs artist-authored modelling, texturing, rigging/animation and in-engine approval.
- The fighter-jet/helicopter rotation API correction is committed as `26ddaec9c2231d49a3e83aeae6827375c760593d`; the associated world asset and Godot validation workflows are currently running.
