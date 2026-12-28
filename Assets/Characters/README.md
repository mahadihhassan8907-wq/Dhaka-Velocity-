# Rigged protagonist assets

The build pipeline generates these original GLB assets with free Blender:

- `Marcus_Original.glb`
- `Felix_Original.glb`
- `Damian_Original.glb`

They are created by `Tools/Characters/build_protagonists.py` during both the Godot validation workflow and Android APK workflow. Each asset contains separate character meshes, an armature skin, and `Idle_Breathing`, `Walk_Cycle`, and `Run_Cycle` animations. The proportions and signature outfits are guided by the user-provided Dhaka Velocity character customization reference: Marcus (1.854 m, black button shirt), Felix (1.803 m, light zip hoodie over a dark tee), and Damian (1.778 m, olive overshirt). The runtime loads them when present and falls back to the lightweight procedural visuals if the files are absent. These are original game models, not exact photogrammetric copies of the reference image.

The generated GLBs are build outputs, not committed binaries. The dedicated `Dhaka Velocity - Build Rigged Protagonists` workflow also publishes them as the `DhakaVelocity-Protagonist-GLB` artifact.


## Protagonist daily-life simulation

`Scripts/ProtagonistLifeDirector.gd` keeps the two protagonists not currently controlled by the player active in the mainland world. They follow a lightweight world-clock routine (morning neighbourhood walk, daytime errands/work, evening recreation, night return home), walk between individual home-area destinations, pause and idle, avoid crowding the player, and retain their latest positions. Switching protagonists hands the outgoing character to the life director and restores the incoming character at their current simulated position. The system is intentionally low-cost for Android and is a first simulation layer; vehicle commutes, conversations, relationship events, and deeper activity interactions remain future expansions.


## Character rig articulation update — 28 December 2026
- Added separate proximal/distal finger bones for index, middle, ring, pinky and thumb on both hands, plus toe controls parented to the feet.
- Finger geometry is now split into independently weighted phalanges with fingernail meshes instead of one rigid segment per finger.
- Eye whites, irises and pupils are weighted to independent eye.L / eye.R bones; an Eye_Gaze NLA clip supports left/right gaze direction. Facial details now include ear concha, nostril, mouth cavity, upper/lower lips and a small teeth strip.
- Asset CI now validates the eye bones, gaze clip, finger/toe bones, jaw, eyelids, dialogue and gameplay clips for every generated character GLB.
- This improves the rig structure and facial/hand articulation foundation; it is not motion-capture data, a complete facial blendshape set, or a photorealistic handcrafted character sculpt.
