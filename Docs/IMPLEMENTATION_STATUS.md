# Dhaka Velocity — Implementation Status

**Branch:** godot-cloud-build  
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
| VehicleDamageModel | Added | Contact-zone classification, severity-scaled component/chassis/engine health, cooldown, save/load, total-wreck state |
| Vehicle collision integration | Added | Relative-velocity evaluation, local contact point, persistent damage, immobilized wreck state |
| Wreck recovery | Added | Service action can tow a wreck to the nearest service point for a fixed recovery fee |
| PedestrianImpactModel | Added | Speed-scaled startled/injured/seriously-injured/unconscious classification |
| Pedestrian collision integration | Added | Injury states pause NPC movement; emergency-response event records are queued |
| Automated tests | Added | Damage zone, impact cooldown, persistence, total-wreck and pedestrian severity checks |

## Not yet implemented (do not mark complete)
- Visual panel deformation, broken windows/mirrors/lights and detachable door parts.
- Real-time open-door impact detection and door-jam states.
- Sparks, scrape marks, smoke, fire and explosion presentation.
- Actual ambulance/police dispatch vehicles, navigation and response completion. The current pedestrian module only records emergency-response events and applies temporary non-graphic NPC states.
- Pedestrian death state; this remains gated by final content/rating decision.
- Full vehicle component repair pricing and component-specific garage repair UI.
- Physical Android device validation and performance profiling.

## Current validation gate
The GitHub Actions Godot validation workflow must pass script import, scene startup and gameplay regression smoke tests after each integrated change. A headless pass is not a substitute for a real Android device test.

## Next implementation sequence
1. Confirm current CI pass and fix any parser/runtime regressions.
2. Add visible vehicle damage states to existing car meshes with low-cost mesh/material variants.
3. Add door/mirror/glass/lamp component interactions and repair persistence.
4. Add emergency response actors and a bounded dispatch/recovery loop.
5. Add vehicle fire/blast presentation only after the damage-state acceptance tests are stable.
6. Run a final regression and request the user's phone-side playtest.

A row marked “Added” means code exists; it does not mean the full production feature is complete.
