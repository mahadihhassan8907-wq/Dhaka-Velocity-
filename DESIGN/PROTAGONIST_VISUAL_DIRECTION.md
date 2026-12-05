# Dhaka Velocity — Three Protagonist Visual Direction

Status: visual direction approved for implementation. Current in-game models are original procedural 3D blockout meshes; final rigged production models remain pending.

## Reference mapping

The player has explicitly requested these broad Grand Theft Auto V character archetype references:
- Marcus → Michael
- Felix → Franklin
- Damian → Trevor

These are visual-direction references, not permission to copy Rockstar character meshes, textures, facial scans, outfits, logos, or other game assets. Dhaka Velocity characters must be original people with their own faces, proportions, clothing details, biographies, and Bangladesh-based context.

## Marcus — mature, composed family man

- Direction: mature adult, medium/average build, upright posture, composed and observant expression.
- Face: short dark hair with a little grey at the temples, subtle stubble, defined but not exaggerated features.
- Clothing direction: dark charcoal jacket over a muted shirt, dark jeans and understated trainers/shoes.
- Personality read: controlled, practical, responsible; avoid making him a direct likeness of Michael.
- Existing gameplay palette alignment: dark jacket and dark trousers.

## Felix — young, athletic street-racing enthusiast

- Direction: young adult, lean athletic build, confident relaxed stance.
- Face: close-cropped dark hair, neat facial hair or clean-shaven, alert expression.
- Clothing direction: blue streetwear jacket/hoodie, light neutral inner shirt, dark jeans/cargo trousers and sporty shoes.
- Personality read: ambitious, energetic, street-aware; avoid making him a direct likeness of Franklin.
- Existing gameplay palette alignment: blue upper clothing and dark trousers.

## Damian — rugged independent with old connections

- Direction: adult, lean/wiry build, slightly weathered appearance and restless posture.
- Face: messy dark hair, rough stubble, tired/intense eyes; keep features original and avoid caricature.
- Clothing direction: worn olive overshirt/jacket, faded grey shirt, dark worn trousers and boots.
- Personality read: independent, volatile-looking but grounded, carries history; avoid making him a direct likeness of Trevor.
- Existing gameplay palette alignment: olive upper clothing and dark trousers.

## Preview approval gate

The user approved the latest visual direction for implementation. The approved concept image is not itself a game-ready model or rig. Production requirements:
1. Show clear front, side and back body views and a close face view for each character.
2. Confirm body proportions, facial direction, hair, outfit and palette with the player.
3. Create three distinct optimized 3D characters; the first original procedural 3D visual models are now built in the active Godot script.
4. Verify skeleton, materials, LODs, collision capsules, locomotion and enter/exit vehicle animation before enabling them in gameplay.

No final character model is to be integrated before approval.

## Wardrobe prototype status

The on-foot wardrobe control now cycles four selectable color/style presets per protagonist: Original, City Casual, Street and Smart. Outfit recoloring is explicitly restricted to tagged jacket, shirt and trouser meshes, so skin, face, hair, shoes and accessories are not unintentionally recolored. Automated regression checks cover the tagged clothing groups and verify that changing an outfit leaves the face material unchanged. This is a working palette prototype, not yet a full clothing inventory or separate swappable garment meshes; saving outfit selections and adding actual garment variants remain future work.

## Current production status

The active Godot branch now instantiates three separately built original procedural 3D protagonist visuals (Marcus, Felix, Damian), with distinct proportions, hairstyles, face landmarks and color palettes. These are an early in-engine mesh blockout, not final sculpted, textured or rigged human assets. A production-quality skeleton, skin weights, facial detail textures, LODs and animation set are still required. The sport-sedan GLB import hook exists in the vehicle builder, but the GLB asset itself is not present in the active repository tree; the current vehicle remains the procedural fallback until the actual model file is added and validated.


## 2026-12-05 geometry refinement pass

The latest in-engine refinement adds separate jaw, cheek, ear, nose-bridge and neck meshes to each original protagonist, plus layered shirt collars, jacket cuffs, trouser seam lines and shoe soles. These additions improve facial/body readability but remain procedural low-detail geometry; they do not replace sculpted high-resolution heads, UV textures, skinning or facial animation.

The sport sedan and alternate SUV now receive additional curved wheel-arch fender volumes, front grille slats, wing side markers and shaped lower side sills. The sport sedan also receives front-fender vents and hood heat extractors; the SUV receives roof rails. These are genuine additional 3D mesh parts in the Godot scene, not a bundled production vehicle asset. The dedicated GLB import hook remains ready for a validated source model when one is added.


## 2026-12-05 character detail pass

A second lightweight geometry pass adds separate iris and pupil meshes, lower eyelid forms, individual brow ridges, ear lobes, nose wings and lower lips. Hands now have individually modelled fingers and thumbs; jackets gain pocket flaps and shirt buttons; shoes gain laces and toe caps. Marcus, Felix and Damian also receive distinct small wrist/cuff accessories. The added clothing pieces that belong to the jacket are tagged for the existing wardrobe palette system.

These remain low-poly procedural details intended to improve silhouette and close-range readability. They are not a substitute for a professionally sculpted head/body, UV texture sets, a humanoid skeleton, facial blend shapes or motion-captured animation.


## 2026-12-05 vehicle cabin detail pass

Both selectable vehicle bodies now include a visible cabin interior: dashboard, instrument cluster, infotainment screen, steering column and wheel, centre console and gear selector, two front bucket seats with headrests and bolsters, seat belts, rear passenger bench and headrests, plus inner door cards and arm rests. The SUV also has a rear cargo-floor panel. The meshes are lightweight procedural geometry and are intended to be seen through the existing glazing.

This is still not a production car asset: body panels remain procedural primitive-based geometry, and there is no imported, UV-mapped GLB vehicle model bundled in the repository yet.


## 2026-12-05 exterior lighting detail pass

Both selectable vehicle bodies now have paired LED projector elements inside the front headlamp housings, dedicated daytime-running-light strips, and three-segment rear LED signatures per side. These are separate emissive mesh elements and are covered by gameplay regression checks. Existing headlight, brake, reverse and turn-signal controls remain responsible for their corresponding dynamic lights.


## 2026-12-05 custom vehicle shell geometry

The sport sedan and SUV no longer use a single sharp-edged BoxMesh for their main painted body shell. Both now use an extruded octagonal cross-section with chamfered upper/lower side transitions, generated as a custom flat-shaded triangle mesh. The existing paint-finish system still applies to the new mesh. Regression checks verify both selectable shells use ArrayMesh geometry.


## 2026-12-05 recovered sport sedan source asset

The previously uploaded `DhakaVelocity_Super3D_SportSedan(1).glb` was recovered from the user's Library and validated as glTF 2.0: 33 nodes, 90 mesh resources, 5,452 triangles, one embedded paint texture. The texture was resized from 3072×3072 PNG to 2048×2048 JPEG, reducing the GLB from 7,440,924 bytes to 801,268 bytes while preserving the model's 2.39×1.39×4.46 m bounds and all 90 mesh resources. The optimized file is a separate artifact; the Library original is unchanged.

The runtime import hook now checks the optimized filename first, then the original filename variants. The import transform keeps the source at scale 1.0 and offsets it by (0.0, -0.53, 0.05) to align its tyre bottoms and chassis centre to the prototype ground plane. The source wheel set is duplicated into four separate pivots; the wheels now spin with vehicle speed and the front pair steer with touch input. The asset itself still needs to be added to `Assets/` in the repository before the real model can appear in the game; until then, the procedural fallback remains active.


## 2026-12-05 lightweight protagonist idle motion

All three protagonist visuals now receive a low-amplitude breathing/balance sway while on foot. The motion is deliberately subtle and resets when driving begins. It animates the whole visual root rather than a skeletal rig; it is a mobile-friendly placeholder until production character skinning and animation clips are available.


## 2026-12-05 rigged protagonist GLB pipeline

A free Blender Python build now generates three separate original GLB character assets directly into `Assets/Characters/` during CI and Android APK builds. Each character has a humanoid armature, individually weighted mesh parts, separate face/clothing geometry, and `Idle_Breathing`, `Walk` and `Run` animation clips. The runtime switches between these clips based on on-foot movement and the run input. The runtime loads these GLBs when present, plays the idle clip, and keeps the earlier procedural visuals as a safe fallback. Wardrobe presets recolor the imported jacket and trouser mesh groups without changing face materials.

Latest generated assets were approximately 1.4 MB each, with 82–83 glTF nodes, 65–66 mesh resources, one skin and three locomotion/idle animations (with 48 combined channels in the earlier idle-only build; the current three-clip build is larger). Godot 4.4.1 import, scene launch and gameplay regression checks all passed with the generated models present. This is a real rigged, smooth-shaded game-model step, but it is not yet photorealistic AAA character sculpting, facial blend-shape animation, motion-captured locomotion or final texture work.


## 2026-12-05 locomotion animation pass

The Blender rig generator now exports three named NLA clips per protagonist: idle breathing, walk and run. The Godot runtime chooses idle while standing, walk while moving, and run while the sprint input is active and stamina remains. All three clip types are checked in CI. These are procedural keyframed cycles, not motion-captured animation.


## 2026-12-05 sedan wheel rig preparation

The recovered sedan source contains a reusable wheel mesh set. The Godot import hook now creates four wheel pivots at the measured wheel centres and duplicates the tyre, rim, hub, spoke and brake-rotor meshes onto each pivot. This makes all four tyres visible, spins them with vehicle speed and steers the front pair. Conditional CI checks validate the wheel hierarchy and motion when the sedan GLB is present.


## 2026-12-05 imported sedan paint integration

The imported sport sedan's painted body panels now use a dedicated shader that tints vertex-colour shading with the selected garage paint colour while retaining metallic/roughness finish presets. The original embedded paint-detail texture is left untouched. Conditional regression tests verify the body tint and metallic finish parameters when the sedan GLB is present.


## 2026-12-05 imported sedan lighting controls

The imported sedan's front headlamp mesh and two forward spotlights now respond to the existing headlight toggle. Its rear LED mesh responds to braking; added white reverse lamps respond to reverse; four amber corner lamps respond to the selected turn signal. The imported sedan's lamp references are kept separate from the hidden procedural sedan lamps, while the alternate SUV's lighting controls remain intact. Godot smoke tests continue to pass.


## 2026-12-05 sedan import regression fixture

A CI-only Blender-generated sedan fixture now exercises the real GLB import helper path even before the recovered production sedan file is committed. It verifies wheel mesh duplication, four independent pivots, paint shader updates, headlights, braking, reverse lamps and turn signals. The fixture is generated only in the Godot validation workflow and is excluded from the Android build. When the optimized production sedan GLB is uploaded to `Assets/`, the same conditional tests switch to validating that actual file.


## 2026-12-05 sedan cockpit completion

The imported sedan now receives a steering wheel, steering column, gear selector and illuminated infotainment display in the cabin. These additions complement the source GLB's dashboard, centre console and seats and are included in the CI import fixture checks.


The imported sedan steering wheel now turns in sync with the driver's steering input. The CI fixture verifies both front wheel steering and cockpit wheel rotation.
