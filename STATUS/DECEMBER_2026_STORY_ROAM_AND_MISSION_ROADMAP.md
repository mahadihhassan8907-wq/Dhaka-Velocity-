# Dhaka Velocity — December 2026 production sequence

This plan is scoped to the existing Android-first Godot project. GTA VI is an aspirational reference, not a claim of parity.

## December 18–20: Story Roam / open-world quality pass

- [ ] Keep the existing main region; do not add the two deferred regions.
- [ ] Validate the irregular mainland, coastline, river, wetlands, roads, terrain transitions and collision coverage.
- [ ] Improve protagonist daily-life schedules, switching, persistent positions and ambient encounters.
- [ ] Improve pedestrian/traffic behaviour, public transport, police/emergency response and world interactions.
- [ ] Improve the three protagonist homes, interiors, district identity, signage, street props and environmental storytelling.
- [ ] Improve day/night, weather, wet-road response, lighting, PBR materials, vegetation and mobile quality presets.
- [ ] Audit vehicle handling, damage, doors, audio, fuel, repair, traffic and mobile touch controls.
- [ ] Run Godot import, scene startup, gameplay regression, asset-catalogue and Android ARM64 export checks.
- [ ] Record remaining gaps honestly; an automated pass is not a substitute for device-side playtesting.

## December 21–31: Mission Mode content production

- [ ] Expand mission content beyond the current nine personal chapters and shared finale.
- [ ] Add distinct mission objectives, locations, NPC interactions, driving/on-foot variety, rewards and failure/retry handling.
- [ ] Connect mission progression to saved protagonist state and the existing Mission Mode UI.
- [ ] Add regression coverage for mission unlocks, completion, save/load and character-specific progression.
- [ ] Re-run Android build and prepare a device acceptance checklist.

## Release gates

- Cloud validation must pass before calling the source build verified.
- Android APK export must produce a non-empty ARM64 APK before calling the package built.
- Actual installation, touch controls, frame rate, memory, thermal behaviour and long-session stability remain unverified until tested on a physical Android device.
- Do not describe the game as GTA V/VI-equivalent; describe specific implemented features and measured quality only.
