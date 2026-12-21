# Dhaka Velocity — GTA V feature inventory and GTA VI-inspired production roadmap

Last reviewed: 21 December 2026
Target branch: `story-android-release-hardening`
Scope: single-player Story Roam / open world first. GTA Online multiplayer-only systems are tracked separately and are not silently counted as Story Mode requirements.

## Reference basis
This inventory is based primarily on Rockstar's GTAV announcement and previews, the official GTAV game manual, Rockstar's official GTAVI site and launch announcement, plus the current Dhaka Velocity source tree. It is a feature-completeness map, not a claim that Rockstar's proprietary implementation or source code is available.
- Rockstar GTAV overview: https://www.rockstargames.com/newswire/article/o349k552518949/grand-theft-auto-v-now-available.html
- Rockstar GTAV world / activity preview: https://www.rockstargames.com/newswire/article/o349k552514927/worldwide-grand-theft-auto-v-previews.html
- GTAV official game manual (Xbox-hosted): https://dlassets-ssl.xboxlive.com/public/content/4f0a3089-ba2c-4f3d-9e38-102a41cbd885/GameManual/bffef18e-3f19-4190-a9b1-75402359b13b/en-US/index.html
- Rockstar GTAVI official site: https://www.rockstargames.com/VI
- Rockstar GTAVI launch announcement: https://www.rockstargames.com/newswire/article/39akk424a9oo53/grand-theft-auto-vi-now-available

## Status key
- [x] Existing implementation found in source and/or passed automated checks; not necessarily GTA V/VI fidelity.
- [~] Partial, prototype, or system exists but needs production-grade content, art, integration or device validation.
- [ ] Not found or not yet implemented.

## A. World, geography and streaming
- [x] Main urban district, rural outskirts, coastline, sea, river/wetlands, hills and irregular mainland.
- [x] Day/night clock, dynamic rain, wet terrain/road/water response and atmospheric haze.
- [~] District-specific landmarks, distinct neighbourhood identity, bespoke skyline silhouettes and landmark interiors.
- [ ] Dense district-by-district art direction, local signage/decal libraries, clutter sets, street vendors, construction sites and believable wear/damage.
- [ ] Streaming/LOD/occlusion system with measured budgets for a large map.
- [ ] Underwater world with seabed points of interest, aquatic vegetation, fish schools, diving routes and underwater audio.
- [ ] Weather variety beyond rain: fog banks, storms, wind gusts, heat haze, puddle accumulation and weather transitions.
- [ ] Seasonal/time-of-day population density and district activity variation.

## B. Population, wildlife and emergent world events
- [x] Pedestrian routines, dialogue, crossings, injury/emergency response and simple social relationships.
- [x] Two non-player protagonists run lightweight daily schedules and retain world positions.
- [~] Ambient wildlife first pass: quality-scaled procedural bird silhouettes (crow/kite/egret-inspired) with flock orbits and wing motion; these are not final rigged wildlife assets.
  - [x] Live WildlifeDirector integrated into Main world and follows the active player/vehicle.
  - [x] Three species silhouettes, procedural body/wings/tail, animated wing flaps and orbiting flight.
  - [x] Graphics preset population scaling: 6 / 9 / 15 birds; regression test verifies all three tiers.
  - [ ] Replace placeholder meshes with bespoke high-detail rigged wildlife GLBs and animation clips.
- [ ] Bespoke high-detail rigged birds, dogs, cats, cattle, goats, water birds, fish and locally appropriate species; species-specific locomotion, feeding, fleeing, flocking, resting and habitat logic.
- [ ] Roadside random events: breakdowns, flat tyres, stalled vehicles, traffic collisions, lost travellers, roadside vendors and stranded commuters.
- [ ] Human random encounters: hitchhikers, arguments, street performances, lost people, small emergencies, assistance requests and branching outcomes.
- [ ] Police / ambulance / fire spontaneous incidents with dispatch, scene response, traffic reactions and aftermath.
- [ ] Event director with cooldowns, district/time/weather weighting, persistence, anti-repeat logic and save-state.
- [ ] Crowd density tiers, group behaviours, pedestrian avoidance, reactions to horns, weather, traffic and player presence.
- [ ] NPC schedule commutes using actual road graph, workplace destinations and activity-specific animation.

## C. Traffic, road users and transport
- [x] Six authored traffic vehicle classes, buses, passenger trips, traffic lights, speed cameras and traffic-law enforcement.
- [x] Same-lane following and basic braking behind slower traffic.
- [~] Road graph-aware route planning, junction priority, lane changes, overtaking, roundabouts, U-turns, congestion propagation and recovery from blocked roads.
- [ ] Diverse driver profiles: cautious, aggressive, distracted, professional, emergency and public-transport drivers.
- [ ] Motorcycles, bicycles, rickshaws/CNG, buses and trucks with distinct lane/path behaviour and passenger boarding.
- [ ] Pedestrian crossings tied to signal phases, traffic yielding, jaywalking and group crossing.
- [ ] Parking, roadside stopping, bus stops, depots, taxi stands, loading zones and traffic incidents.
- [ ] High-fidelity tire/contact/rigid-body vehicle model validated against the primary mobile controller.
- [ ] Full cockpit/interior interaction, animated steering wheel, pedals, gear selector, mirrors, dashboard and passenger reactions.

## D. Player vehicles and customization
- [x] Player car, SUV and motorcycle systems; fuel, damage, repair, doors, lights, paint selection and performance upgrades.
- [~] Vehicle deformation and four-wheel rigid-body prototype; prototype is not yet the default production vehicle.
- [ ] Vehicle catalog expansion: compact, sedan, sports, supercar, van, pickup, bus, truck, bike, boat and aircraft classes.
- [ ] Full customization: paint layers, metallic/pearlescent finishes, wheels, tyres, window tint, bumpers, spoilers, body kits, suspension height, brakes, engine, transmission and handling tuning.
- [ ] Garage ownership, stored vehicle persistence, retrieval, insurance/recovery and vehicle history.
- [ ] Damage zones for glass, lights, doors, hood, trunk, wheels, suspension, engine and body panels.
- [ ] Rain/dirt/mud accumulation, cleaning, tyre wear, brake heat and repair states.
- [ ] Vehicle-specific interior audio, transmission recordings, turbo/exhaust layers, gear shifts and surface-dependent tire sound.

## E. Character identity, switching and life simulation
- [x] Marcus, Felix and Damian protagonist models, individual home locations, character switching and personal story arcs.
- [x] Basic autonomous life schedule for two inactive protagonists.
- [~] Distinct outfits, proportions and basic animation state selection; full cinematic facial/body performance remains incomplete.
- [ ] Character-specific daily routines with vehicle commutes, work shifts, social contacts, errands, meals, rest and location-aware schedule persistence.
- [ ] Character relationship/friendship system with branching dialogue and contextual encounters.
- [ ] Outfit wardrobe, clothing layers, hair/beard styles, accessories and weather-appropriate clothing.
- [ ] Facial rig, eye focus, lip-sync, emotion states, hand gestures and cinematic dialogue performance.
- [ ] Context-sensitive movement: walk, jog, sprint, crouch, climb, vault, stumble, enter/exit vehicle, sit, use phone and interact with props.

## F. Story missions, side missions and heists
- [x] Three protagonist arcs, personal chapter tracking, shared finale gating, mission selector and dialogue presentation framework.
- [~] Mission framework and side jobs exist; a complete, polished cinematic campaign with fully authored branching missions is not yet verified.
- [ ] Multi-stage heists with planning board, crew selection, role assignment, equipment selection, approach variants, execution and aftermath.
- [ ] Mission approach choices with meaningful consequences, alternate routes and replay.
- [ ] Stranger / side-character quest chains with unique characters, dialogue, locations and outcomes.
- [ ] Random mission interruptions, timed events, world-state consequences and post-mission world changes.
- [ ] Cinematic camera grammar, motion capture-quality animation, facial acting, subtitles, skip/replay and checkpoint handling.
- [ ] Mission QA matrix for all three protagonists, character switching, save/load and failure/retry paths.

## G. Hobbies, sports and exploration activities
- [x] Race system, collectibles, side jobs and driving activities.
- [ ] Golf with playable swing/ball physics, course hazards, scorecard and opponents.
- [ ] Tennis with serve, rallies, court movement, scoring and AI opponent.
- [ ] Yoga / balance / timed pose activity with character-specific animations.
- [ ] Triathlon combining swimming, cycling and running.
- [ ] Parachuting / base jumping with deployment, steering, landing and challenges.
- [ ] Hunting / wildlife photography / animal tracking, designed around non-graphic wildlife interactions.
- [ ] Scuba diving, underwater exploration, treasure/collectible sites and breath management.
- [ ] Darts, arm wrestling, arcade/minigames and street performance activities.
- [ ] Stunt jumps, time trials, off-road, rally, boat and air races.
- [ ] Fishing, boating, jet-ski and river/coastal activities appropriate to Dhaka's geography.
- [ ] Street food, tea-stall social activities, local festivals and neighbourhood events.

## H. Economy, properties and services
- [x] Banking, cash wallet, business portfolio, property portfolio, institutions and city services.
- [~] Existing economy loops need balancing, transaction UI, persistence and meaningful world feedback.
- [ ] In-game stock market with company events, price movement, portfolio and mission-linked market effects.
- [ ] Property purchase/ownership, rent, utility costs, upgrades, furnishings, garages and safehouse amenities.
- [ ] Business management with staff, supplies, deliveries, periodic income and occasional management events.
- [ ] Shops and service interiors: clothing, barber, tattoo, repair, fuel, convenience, clinic, bank and transport services.
- [ ] Player inventory, consumables, clothing loadouts, equipment storage and contextual item use.
- [ ] Phone/in-game internet, contacts, messages, maps, activity booking and service listings.

## I. Law, crime and emergency response
- [x] Police pursuit, wanted response, traffic fines, speed cameras and emergency response framework.
- [~] Police escalation and emergency response need broader scenario coverage, search behaviour, coordination and performance tuning.
- [ ] Wanted-level stages with witness reports, evidence/visibility, search zones, roadblocks and helicopter search.
- [ ] Police vehicle tactics, foot pursuit, backup coordination, arrest/custody and recovery loops.
- [ ] Fire response, rescue calls, medical triage/ambulance transport and road incident management.
- [ ] Store hold-ups, cash-in-transit events, alarms, witness calls and law response as fictional gameplay systems.
- [ ] Faction/gang territories, rival encounters, reputation and district influence.

## J. Combat, equipment and interaction
- [~] Basic character/vehicle damage and interaction systems exist; complete combat coverage not verified.
- [ ] Melee, unarmed combos, blocking, dodging, takedowns and hit reactions.
- [ ] Weapon inventory, aiming, reload, recoil, cover, weapon wheel and equipment switching.
- [ ] Contextual cover and squad/follower commands for story missions.
- [ ] Weapon customization and safe storage, if included in the final age-rating and design scope.
- [ ] Destructible props, breakable glass, impact decals, debris and environmental reactions.
- [ ] Non-combat interaction set: doors, drawers, switches, seats, phones, shop counters, vending and service terminals.

## K. Interiors, architecture and world props
- [x] Three furnished protagonist home interiors, several architecture classes and street furniture kits.
- [~] A small set of enterable interior spaces exists; broad bespoke multi-storey interiors are not complete.
- [ ] Enterable shops, restaurants, clinics, police stations, garages, offices, schools and public buildings.
- [ ] Floor-by-floor navigation, stairs, elevators, door states, occlusion portals and interior lighting.
- [ ] Unique furniture, clutter, decals, local posters, Bengali signage, shop products and believable wear.
- [ ] Interior NPC routines, service interactions, ambient conversations and mission-specific set dressing.

## L. Audio, music, animation and cinematic presentation
- [x] Spatial engine/exhaust/horn audio, weather and day/night visuals, basic character animation state logic.
- [~] Audio assets and animation breadth are limited; production recording/mix and full animation library remain.
- [ ] District ambience layers: traffic, birds, market, mosque-area ambience, rail/river/industrial sounds and crowd beds.
- [ ] Occlusion, reverb zones, indoor/outdoor transitions, Doppler, distance filtering and dynamic mixing.
- [ ] Vehicle-specific recorded engine/exhaust/transmission/tire audio and surface response.
- [ ] Radio stations, DJ links, talk shows, ads, news bulletins and licensed/original soundtrack plan.
- [ ] Motion-captured pedestrian locomotion, gestures, work actions, sports, reactions, facial animation and cinematic acting.
- [ ] High-quality cutscenes, facial close-ups, camera transitions, depth of field and temporal presentation.

## M. Interface, accessibility, save and reliability
- [x] Android touch controls, menus, settings, camera modes, save/load and world clock.
- [~] UI polish and accessibility coverage require device testing.
- [ ] Full map, GPS route, waypoint, activity filters, mission markers and nearby-service discovery.
- [ ] Phone UI, contacts, messages, calendar, business/finance pages and media.
- [ ] Remappable controls, sensitivity, subtitles, font scaling, color/contrast settings and haptics.
- [ ] Multiple save slots, autosave recovery, corrupted-save handling and version migration.
- [ ] Full gameplay playthrough, regression suite and acceptance testing on the target Android phone.

## N. Graphics and technical quality targets
- [x] PBR materials, world visual pass, micro-albedo/normal detail in WorldKit assets, shadows, fog and weather-responsive shaders.
- [~] Existing assets and procedural scene do not yet equal AAA bespoke production quality.
- [ ] High-resolution bespoke meshes, clean topology, authored UVs, layered PBR maps, normal/roughness/metallic/AO maps and material variants.
- [ ] Rigged hero assets, skinning quality, facial rigs, animation retargeting and LOD variants.
- [ ] Real-time lighting/reflection strategy balanced for Android GPU constraints; avoid assuming desktop ray tracing.
- [ ] Occlusion culling, mesh LOD, impostors, texture streaming, shader variants and draw-call batching.
- [ ] GPU/CPU/memory/thermal profiling, sustained FPS target, battery use and crash-free session tests on the actual Moto G67 Power 5G.
- [ ] Visual QA across low/balanced/high quality settings, day/night, rain and crowded scenes.

## O. GTA Online-only / optional later scope
- [ ] Multiplayer sessions, matchmaking, synchronized world state, anti-cheat and dedicated server infrastructure.
- [ ] Shared heists, cooperative jobs, competitive modes, player-created content and persistent online economy.
- [ ] Online-only progression, crews, player properties and seasonal content.
These are explicitly deferred; the current goal is a strong offline Android Story Roam experience.

## Current implementation batch — wildlife foundation
- [x] Add a live WildlifeDirector node to the main world.
- [x] Spawn three bird silhouettes (crow/kite/egret-inspired) around the active player/vehicle.
- [x] Animate independent wing flaps and orbit movement.
- [x] Scale ambient population by graphics preset (6 / 9 / 15 birds for performance / balanced / quality).
- [x] Godot import, startup and gameplay regression test passed on commit `4de42c2c431dd4489c454bb66accd71a671e50cf` (run [50747644300](https://github.com/mahadihhassan8907-wq/Dhaka-Velocity-/actions/runs/50747644300)).
- [ ] Replace procedural placeholders with bespoke rigged high-detail wildlife GLBs and animation clips.
- [ ] Add ground animals, river fish and species-specific behaviour.
- [ ] Add wildlife sound, habitat density and day/night/weather response.
- [ ] Validate visual appearance and sustained performance on the target phone.

## Production rule
A checkbox is only marked complete when the code/assets exist and the relevant automated or manual test supports the claim. A runtime smoke test does not prove visual parity, full content completeness, or target-device performance. GTA VI is the artistic quality direction, not a promise of technical equivalence. Build and phone acceptance remain deferred until explicitly requested.


## Vehicle class audit — 21 December 2026

Rockstar's GTAV vehicle reference spans land, sea and air transport, including bicycles, motorcycles, commercial vehicles, boats, helicopters and planes. Dhaka Velocity's current playable/traffic inventory is narrower: compact/sport sedan, SUV, motorcycle, microbus, CNG auto-rickshaw, pickup, MPV and city bus. The following classes are not yet implemented as usable player/traffic vehicles and must not be described as available:

| Priority | Missing class | Dhaka Velocity use |
|---|---|---|
| 1 | Bicycle | commuting and cycle races |
| 1 | Cargo truck | freight and industrial traffic |
| 1 | Delivery van | parcel/service jobs |
| 1 | Taxi | hire and passenger jobs |
| 1 | Ambulance | medical response |
| 1 | Fire engine | fire response |
| 2 | Police motorcycle | traffic patrol |
| 2 | Speedboat | river/coastal travel |
| 2 | Passenger ferry | river transport |
| 2 | Fishing boat | fishing activity |
| 3 | Tractor | rural utility |
| 3 | Jet ski | water recreation |
| 3 | Helicopter | air travel and emergency missions |
| 3 | Propeller plane | flight challenges |
| 4 | Passenger aircraft | distant transport/set pieces |

The runtime audit is implemented in `Scripts/VehicleExpansionCatalog.gd` and covered by `Tests/runtime_smoke.gd`. It is a coverage ledger only: it does not make these missing classes playable. Each vehicle still needs a bespoke original GLB, class-specific controller/physics, entry/exit, camera, audio, damage, traffic/mission integration and Android performance validation. Land service vehicles and bicycle come first; watercraft follow; aircraft are last because flight physics and controls are substantially more complex.

Reference: Rockstar's official GTAV manual documents land/bike, air and sea race families and customization; its official preview describes vehicle customization and activities. See links above and https://dlassets-ssl.xboxlive.com/public/content/4f0a3089-ba2c-4f3d-9e38-102a41cbd885/GameManual/bffef18e-3f19-4190-a9b1-75402359b13b/en-US/index.html .


## Ambient transport world pass — 21 December 2026

- [x] Add a dedicated runtime fleet director with a multi-car commuter train and a modeled rail corridor.
- [x] Add a moving regional aircraft with fuselage, main/tail wings, cockpit and cabin windows.
- [x] Add a moving utility helicopter with cabin glazing, tail boom, landing skids and animated main/tail rotors.
- [x] Add three distinct river craft actors: speedboat, passenger ferry and fishing boat, following a river-side route.
- [x] Add smoke-test coverage for transport node presence, class counts and key 3D assemblies.
- [ ] These six transport actors are ambient/set-piece world traffic only. They are not yet player-drivable, enterable or fully physics-controlled.
- [ ] Next vehicle production batches: bicycle/cargo truck/delivery van/taxi; emergency response fleet; then controllable watercraft and flight systems.
- [ ] Replace runtime procedural geometry with bespoke original high-detail GLB assets, UV/PBR texture sets, LODs and class-specific animation/audio. GTA VI is a visual target, not a parity claim.


## Road fleet expansion — 21 December 2026

- [x] Expand live ambient road traffic from 6 to 10 actors.
- [x] Add distinct delivery van, ambulance, fire-response engine and heavy freight truck silhouettes, including emergency light bars and class-specific body proportions.
- [x] Keep the original six authored GLB traffic actors intact; new service/freight silhouettes are procedural runtime models and are not misreported as authored GLB assets.
- [x] Update runtime smoke tests to require ten traffic actors and verify the original six continue to use their production GLB bodies.
- [ ] Emergency dispatch logic, siren/audio, fire/medical incidents and full player-driveable class implementations remain separate systems and are not implied by the traffic silhouettes.
