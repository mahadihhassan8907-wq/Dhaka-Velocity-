# Vehicle model assets

The runtime supports the recovered sport sedan model at any of these exact paths:

- `Assets/DhakaVelocity_Super3D_SportSedan_Optimized.glb` (preferred)
- `Assets/DhakaVelocity_Super3D_SportSedan.glb`
- `Assets/DhakaVelocity_Super3D_SportSedan(1).glb`

The optimized model is a valid glTF 2.0 binary with 33 nodes, 90 mesh resources and 5,452 triangles. It is used at its source scale of 1.0 and a local offset of (0.0, -0.53, 0.05), matching the sedan's real-world body and tyre ground plane. The import hook duplicates the supplied wheel mesh set to four independent pivots so the tyres spin and the front wheels steer. Imported headlights, brake lamps, reverse lamps and turn signals are connected to the existing driving controls.

When a supported model file is present, the runtime loads it as the sport sedan and keeps the alternate SUV and physics collider. Otherwise, it uses the procedural sport sedan fallback. The GLB file itself is not yet committed to this folder; add the optimized file here to activate the import path. The CI smoke test includes conditional hierarchy checks that run when the asset is present.
