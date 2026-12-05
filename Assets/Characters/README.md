# Rigged protagonist assets

The build pipeline generates these original GLB assets with free Blender:

- `Marcus_Original.glb`
- `Felix_Original.glb`
- `Damian_Original.glb`

They are created by `Tools/Characters/build_protagonists.py` during both the Godot validation workflow and Android APK workflow. Each asset contains separate character meshes, an armature skin and an `Idle_Breathing` animation. The runtime loads them when present and falls back to the lightweight procedural visuals if the files are absent.

The generated GLBs are build outputs, not committed binaries. The dedicated `Dhaka Velocity - Build Rigged Protagonists` workflow also publishes them as the `DhakaVelocity-Protagonist-GLB` artifact.
