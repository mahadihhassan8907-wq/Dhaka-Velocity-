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
| VehicleDamageModel | Added; CI pending for latest component patch | Contact-zone classification, severity-scaled chassis/engine health, separate door/mirror/window/lamp/bumper health, cooldown, save/load, total-wreck state |
| Vehicle collision integration | Added | Relative-velocity evaluation, local contact point, persistent damage, immobilized wreck state |
| Vehicle damage presentation | Added; component health, break visuals and door-impact regression checks CI verified | Zone-based scrape meshes plus breakable mirror/window/lamp/bumper/door visuals where separately modelled; wreck fire particles and severe-impact blast burst; repairs restore parts |
| Wreck recovery | Added | Service action can tow a wreck to the nearest service point for a fixed recovery fee |
| PedestrianImpactModel | Added | Speed-scaled startled/injured/seriously-injured/unconscious/fatal classification; fatal NPC state is non-graphic and shown as WASTED |
| Pedestrian collision integration | Added | Injury states pause NPC movement; fatal NPCs are hidden and returned to their spawn after the response timer; WASTED feedback persists briefly |
| EmergencyResponseSystem | Added on feature branch; pending main-branch CI | Lightweight ambulance with alternating beacons, bounded dispatch queue, up to two active units, direct approach/onscene/return phases; arrival assists non-fatal NPCs |
| Automated tests | Added | Damage zone, impact cooldown, persistence, total-wreck, scrape/fire/blast presentation, pedestrian severity/WASTED classification and ambulance dispatch movement |

## Not yet implemented (do not mark complete)
- True panel deformation, physical glass shards and full detachable-door physics; per-part health, break visuals, open-door obstacle detection, door-jam and door-detachment states are implemented as a lightweight first pass.
- Real-time open-door impact detection and door-jam states.
- Physical spark shower, smoke plume, explosion impulse, nearby-object damage and secondary-fire propagation; current blast is a bounded particle presentation only.
- Road-aware ambulance pathfinding, siren audio, police dispatch, traffic yielding and full emergency mission/recovery completion; current ambulance follows a direct approach/return path.
- Player-character death/WASTED and respawn system; current WASTED state applies to NPC fatal incidents only.
- Full vehicle component repair pricing and component-specific garage repair UI.
- Physical Android device validation and performance profiling.

## Current validation gate
The GitHub Actions Godot validation workflow must pass script import, scene startup and gameplay regression smoke tests after each integrated change. A headless pass is not a substitute for a real Android device test.

## Next implementation sequence
1. Pass CI for the current feature branch, then merge the verified work into godot-cloud-build.
2. Add component-specific repair pricing/UI, physical door separation and glass debris, plus impact feedback such as sparks.
3. Replace direct-line ambulance movement with road-aware routing and traffic-yield behaviour; add siren and dispatch feedback.
4. Add full component repair pricing, player WASTED/respawn rules and emergency recovery missions.
5. Improve panel deformation and secondary fire/blast consequences within Android performance budgets.
6. Run a final regression and request the user's phone-side playtest.

A row marked “Added” means code exists; it does not mean the full production feature is complete.
