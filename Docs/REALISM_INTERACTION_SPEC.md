# Dhaka Velocity — Realism & Interaction Specification

**Status:** Living production specification  
**Target:** Android-first, Godot 4.4.1, GL Compatibility  
**First release world:** One polished Dhaka-inspired district (Metro Core starter region)  
**Cost constraint:** Free tools and assets only; no paid credits or services  
**Architecture rule:** New districts/countries must be data-driven modules and must not fork core gameplay systems.

## 1. Product principles
1. Interactions must have readable causes and consequences: collision location, force, object state and context determine the result.
2. Prefer deterministic, event-driven simulation over expensive always-on physics. Detailed effects are activated near the player and simplified at distance.
3. Every system must expose clear states, save rules, failure recovery and test cases.
4. Build against the existing Godot project; do not replace working systems without a regression test.
5. Mobile performance is a release requirement, not a late optimization task.
6. Serious fictional consequences should be communicated in non-graphic, proportionate presentation.

## 2. Existing foundation confirmed in the active branch
The current project already contains a procedural Metro Core world, player walking/running/jumping, three protagonists, two player vehicle choices, touch driving controls, camera modes, traffic vehicles, pedestrian routines and dialogue, traffic/pedestrian signals, day/night, shops, service stations, wallet/reputation, personal missions, graphics presets and ConfigFile persistence.

Current vehicle collision handling is only a coarse condition decrement with a short feedback timer. Vehicle condition and fuel are persisted, and service stations restore both. The current player vehicle is not yet a panel-by-panel damage simulation. Pedestrian collision/injury states, emergency response, fire/explosion states and a vehicle wreck/recovery loop are not yet confirmed as implemented.

## 3. Vehicle damage, failure and destruction

### 3.1 Impact evaluation
Each collision event should be evaluated from relative impact speed and direction; contact point in vehicle-local coordinates; surface normal and collision class; current panel/part condition; repeat-hit cooldown; and vehicle/fuel/engine state. A low-speed scrape must not cause the same damage as a high-energy frontal impact. Apply a short event cooldown per contact pair to prevent repeated physics frames from multiplying one collision.

### 3.2 Damage zones and component states
Track separate health/state for front bumper, hood, front-left/right quarter, doors, rear quarter, trunk/rear bumper, windshield, side windows, mirrors, lamps, wheels/tyres, radiator and engine.

Component states: intact, scratched, damaged, broken, detached where applicable. Do not detach every component physically; use a small pool of reusable debris/effect objects and only near the player.

### 3.3 Functional consequences
- Steering/suspension damage: pulling, vibration or reduced control.
- Tyre damage: reduced grip and speed; severe failure may immobilize.
- Cooling/engine damage: overheating/limp mode, then engine failure.
- Glass/lamp/mirror damage: visible missing/broken parts and reduced visibility/lighting.
- Door damage: door may jam or remain open; an open door can strike nearby obstacles/vehicles and take further damage.
- Body damage: scratches, dents and deformation decals/mesh variants selected by zone and severity.
- Scraping: rate-limited sparks, scrape audio and surface marks only when speed/contact warrants them.

### 3.4 Total wreck and blast event
A vehicle becomes a total wreck only when critical systems or the overall damage threshold make it unsafe/unusable. A wreck must stop accepting normal driving input, show a clear status, preserve the wreck state for the current session and provide a recovery route (tow/recovery point, paid repair or replace/garage flow).

Fire and explosion are rare, context-dependent outcomes, not the default result of every crash. Use a staged sequence: critical damage warning → smoke/heat → fire → optional blast only under a narrowly defined severe condition. Keep the effect brief, bounded and mobile-friendly. Never make a vehicle instantly explode from a light collision. The player must understand why the vehicle failed.

### 3.5 Repair and persistence
Persist component damage and total-wreck state alongside existing fuel/condition save data. Service stations should distinguish basic repair from full body/engine repair; garage/vehicle replacement should restore a clean vehicle. Save only stable state, not transient particles or physics contacts.

## 4. People, injury and emergency response

### 4.1 Pedestrian safety and collision states
Pedestrians need simple state machines: walking, waiting, avoiding, startled, injured, unconscious, assisted, and (if enabled by the final content rating) dead. Evaluate contact speed, vehicle mass class, impact direction and whether the pedestrian was already falling/avoiding. Low-speed contact should not automatically produce a severe outcome.

### 4.2 Reactions and consequences
Nearby NPCs may stop, move away, call for help or assist. The affected NPC should transition through a bounded recovery/assistance flow. Avoid graphic injury visuals; communicate state through animation, dialogue, UI and response behaviour. Consequences may include reputation changes, mission interruption, fines or emergency response, according to the selected game mode.

### 4.3 Emergency services
Create an event-driven dispatch layer for ambulance, police and roadside recovery. Only spawn responders when relevant and within a defined active radius. Responders must navigate to a safe approach point, stop without blocking all traffic, perform a short response interaction and then leave/despawn. Provide a fallback if navigation/pathing fails.

### 4.4 Player safety and fail states
The player character can be knocked down or temporarily incapacitated where gameplay requires it, with a clear recovery/respawn choice. Keep player and NPC state separate. Do not permanently lose the player's save because of a single accident.

## 5. Traffic and world interactions
Traffic vehicles should detect obstacles, brake, queue at signals, yield at crossings and react to collisions. Traffic collision response must avoid repeated damage every physics tick. Building and street props use interaction classes: static/solid, breakable cosmetic, movable, enterable or decorative/non-colliding. Doors, gates and shop entrances need explicit open/closed/blocked states.

Environmental conditions (rain, wet roads, night visibility) may modify grip, stopping distance and visibility only after the base driving model is stable and testable.

## 6. Cross-system event contract
Use a shared event vocabulary rather than hard-coding one feature into another:
- vehicle_impact
- vehicle_component_damaged
- vehicle_disabled
- vehicle_total_wreck
- vehicle_fire_started
- pedestrian_impact
- pedestrian_injured
- emergency_dispatch_requested
- emergency_response_completed
- world_object_damaged

Each event carries a source, target, position, severity, timestamp/session sequence and relevant context. Systems subscribe to events; they must not directly mutate unrelated systems' internal state.

## 7. Android performance budgets
- No full soft-body simulation or per-panel rigid-body physics on every car.
- Use deterministic damage data plus a few mesh/material variants.
- Pool sparks, smoke, debris and emergency vehicles.
- Limit detailed collision/injury simulation to the active gameplay radius.
- Use distance-based simplification and shared meshes/materials.
- Provide Performance/Balanced/Quality presets and test on the target Android device.
- Avoid unbounded arrays, per-frame scene-tree searches and repeated resource creation.

## 8. Delivery workstreams
**A — World & traffic:** district layout, roads, intersections, traffic routes, pedestrian crossings, interactable props and modular district data.

**B — Vehicles:** handling, vehicle component map, collision severity, panel damage, doors/mirrors/glass, tyre/engine failure, wreck/recovery, garage and audio/visual feedback.

**C — People & gameplay:** pedestrian state machine, injury/assistance, emergency dispatch, missions, consequences, economy and save/load.

**D — UI, audio & optimization:** HUD/status clarity, damage display, emergency prompts, sound layers, pooling, LOD/visibility, memory and frame-time budgets.

Workstreams may be designed in parallel, but integration and validation must be sequential on the shared main scene.

## 9. Quality gate for every feature
1. Specification: states, inputs, outputs, failure modes and save rules written.
2. Implementation: isolated module with clear ownership.
3. Integration: connected through documented signals/events.
4. Automated tests: normal, edge, repeated-event and recovery cases.
5. Regression: existing movement, traffic, missions, saving and mobile controls still pass.
6. Device validation: touch behaviour, thermal/performance and memory checked on a real Android phone.
7. Stable checkpoint: commit only after validation; keep a known-good revision.

No feature is called complete solely because it appears in a scene or passes a single headless startup test.

## 10. First-release priorities
**P0:** stable driving and on-foot controls; collision event correctness; basic vehicle condition and repair; traffic/pedestrian avoidance; save/load safety; performance and crash-free Android test.

**P1:** visible zone-based damage; broken glass/lights/mirrors; door interaction damage; engine/tyre failure; total-wreck and recovery loop; pedestrian injury/assistance and emergency dispatch.

**P2:** richer deformation variants, advanced weather traction, broader emergency AI, more enterable buildings and additional district interactions.

**Deferred:** additional countries/regions, full soft-body destruction, large-scale crowds and high-cost simulation. These must not compromise the first district.

## 11. Acceptance tests
- A light scrape produces limited cosmetic damage and does not destroy the vehicle.
- A high-energy impact at the front damages front components more than rear components.
- A side impact affects the contacted side; repeated collision frames do not stack duplicate damage.
- A broken mirror/window/light changes the relevant visual/functional state.
- A damaged door can jam/open and can receive a follow-up impact.
- Critical engine/tyre damage causes limp mode or immobilization; a total wreck cannot be driven.
- Fire/blast requires the defined severe conditions and never occurs for a minor bump.
- Repair/recovery restores only the components paid for and persists after save/reload.
- A pedestrian near-miss triggers avoidance; injury severity scales with impact; assistance/emergency response can complete or safely time out.
- Traffic, missions, character switching, touch controls, day/night and existing save data continue to work.
- Performance mode does not spawn expensive effects for distant incidents.

---
This document is the scope and architecture contract. It is not a claim that all listed systems are already implemented.


## 12. Incident response and WASTED presentation addendum

- Pedestrian impact classification includes a non-graphic fatal incident state at the highest impact tier. The event is communicated as a brief **WASTED** status, without gore or graphic injury assets.
- Fatal NPCs are removed from active pedestrian movement/collision after a short presentation delay, remain recorded for emergency response, and return to their authored spawn point after the response timer. This is an NPC lifecycle rule, not the player's death/respawn system.
- Emergency response uses a bounded queue and a maximum of two active ambulance units. Each unit has alternating red/blue beacons, travels to the incident, remains on scene briefly, then returns to its dispatch point. Arrival changes non-fatal NPCs to an assisted state.
- The first ambulance prototype uses a direct approach/return path. Road-aware routing, traffic yielding, siren audio, dispatch UI, police response and emergency mission scoring remain future work.
- Vehicle damage presentation shows zone-specific scrape marks, disables front headlamp meshes at critical front damage, and activates a low-cost fire effect after a total wreck. A one-shot particle burst is reserved for the most severe qualifying wrecks. The current burst is visual-only: it does not apply blast force or damage nearby objects.
- All new effects must remain local to the active incident, be cleared by service/recovery, and be tested at the lowest Android graphics preset before being promoted to a release feature.
