# Dhaka Velocity — Full Game Master Roadmap

## Product direction

Dhaka Velocity is intended to become a substantial Android-first, offline, single-player 3D open-world city game inspired by the breadth of features found in GTA-style and MadOut 2-style games. It is not defined as a small driving demo. The first installable builds are development milestones toward the full game, not the final scope.

Online multiplayer is not part of the current plan. Do not add online menu placeholders, networking scaffolding, or server dependencies. Reconsider online only if the owner later explicitly approves it after evaluating time, APK size, and cost.

## Core design principles

- Build real, connected gameplay systems; avoid menu entries that lead nowhere.
- Make every major system accessible through a clear main menu and in-game navigation.
- Prefer reusable, data-driven systems over one-off scripted buttons.
- Android-first: touch controls, scalable rendering, memory-aware assets, and reliable saves.
- Free tools and services only unless the owner explicitly approves spending.
- Add visual quality at the point a feature is built when it does not compromise stability; do a dedicated graphics/art polish pass after core systems are established.
- Preserve the existing playable city, vehicles, characters, and tests while expanding.

## Main menu and navigation

Planned main menu sections:
- Continue
- New Game / Story
- Missions (main story, side missions, races, driving challenges, delivery and special jobs)
- Free Roam
- Activities
- Garage / Vehicle collection
- Characters
- City Map
- Properties / Homes
- Statistics / Progress
- Settings
- Save / Load
- Credits

Only expose a section when it has a working destination. Keep navigation usable on phone screens and support returning safely to gameplay.

## Game systems

### World and exploration
- Expand the connected Dhaka-inspired districts, roads, landmarks, interiors and points of interest.
- Add useful map markers, navigation, district identity, discoverables and activity locations.
- Improve pedestrian and traffic variety, routines, crossings and reactions.
- Keep world streaming/culling and object reuse in mind as the city grows.

### Player and characters
- Multiple selectable protagonists with independent progression, money, homes and story state.
- Reliable on-foot movement, camera, interaction prompts, animation states and enter/exit transitions.
- Character progression and persistent state.

### Vehicles
- Multiple vehicle classes and a coherent vehicle collection/garage.
- Driving feel, damage/condition, fuel, service, customisation, lights, wheels and upgrades.
- Traffic vehicles and player vehicles should share maintainable handling/visual components where practical.

### Missions and activities
- Mission catalog with categories, unlock/completion states, requirements, rewards and replay rules.
- Main story arcs and optional side content.
- Racing, delivery, driving challenges and city activities.
- Clear objectives, checkpoints, mission start/finish feedback and persistent progress.

### Economy and world interaction
- Cash and rewards, shops, service stations, purchases and consumables.
- NPC dialogue/relationships and meaningful interactions.
- Homes and other properties where supported by the world.

### Settings and persistence
- Graphics quality presets, frame-rate options where supported, camera, touch controls, audio and language.
- Versioned, resilient save data for settings, characters, missions, economy, vehicles and world progress.
- Avoid corrupting old saves when fields are added.

## Graphics and audio pass

After core systems are integrated and tested:
- Improve lighting, shadows, materials, reflections and day/night transitions.
- Improve vehicle and character visual fidelity, animation and effects.
- Improve roads, buildings, vegetation, skyline, interiors and environmental detail.
- Add scalable quality tiers, sensible LOD/culling and mobile-safe effects.
- Improve engine, traffic, environment, UI and interaction audio.
- Measure actual device frame pacing, memory and thermal behaviour before choosing defaults.

## Development sequence

1. Stabilise existing gameplay and regression tests.
2. Establish robust main-menu/navigation architecture.
3. Complete mission selection/catalog and progression flows.
4. Complete core offline modes and activities as real playable systems.
5. Integrate garage, vehicle collection, character, map, economy and save/load flows.
6. Expand city/NPC/traffic interactions and mission content.
7. Run feature-completeness and save-compatibility tests.
8. Conduct the dedicated graphics/audio optimisation pass.
9. Export and test on the target Android phone; record actual APK/install size, performance, heat and memory.
10. Release progressively; early APKs are milestones, not a reduction of the full-game vision.

## Current implementation snapshot

Already present in the project: procedural Dhaka-inspired districts and landmarks, sedan/SUV vehicle systems, touch driving and on-foot controls, multiple protagonists, traffic and pedestrians, personal story missions, shop/service interactions, garage customisation, day/night, graphics presets, and basic persistent settings/progression.

Recent work improved the personal mission catalog so all missions in a protagonist's arc can be viewed with available/tracking/locked/completed states. Keep expanding and testing these foundations rather than replacing them with a smaller demo.

## Quality gates

- No dead buttons or fake menu destinations.
- Each added feature has a regression test or a documented manual test.
- No release claim without a successful build and a clearly stated validation scope.
- CI success is not the same as a real Android phone test.
- Never claim an APK size, FPS, or device performance that has not been measured.
