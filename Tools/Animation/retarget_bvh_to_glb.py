#!/usr/bin/env python3
"""Retarget an externally captured BVH take onto a Dhaka Velocity humanoid GLB.

Usage:
  blender --background --python Tools/Animation/retarget_bvh_to_glb.py -- \
    --source-bvh capture.bvh --target-glb Assets/Characters/Marcus_Original.glb \
    --output-glb build/Marcus_Mocap.glb

This tool does not synthesize motion-capture data. It imports a real BVH take,
maps common humanoid bone aliases, bakes the retargeted pose to the target rig,
and exports an animated GLB for review.
"""
import argparse
import os
import re
import sys
import bpy

def args_after_separator():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    parser = argparse.ArgumentParser()
    parser.add_argument("--source-bvh", required=True)
    parser.add_argument("--target-glb", required=True)
    parser.add_argument("--output-glb", required=True)
    parser.add_argument("--scale", type=float, default=1.0)
    return parser.parse_args(argv)

def norm(name):
    return re.sub(r"[^a-z0-9]", "", name.lower().replace("mixamorig", ""))

ALIASES = {
    "hips": ("hips", "pelvis", "root"),
    "spine": ("spine", "spine1", "lowerback"),
    "chest": ("chest", "spine2", "upperback"),
    "neck": ("neck",),
    "head": ("head",),
    "leftshoulder": ("leftshoulder", "lshoulder"),
    "rightshoulder": ("rightshoulder", "rshoulder"),
    "leftupperarm": ("leftarm", "leftupperarm", "luparm"),
    "rightupperarm": ("rightarm", "rightupperarm", "ruparm"),
    "leftforearm": ("leftforearm", "leftlowerarm", "lforearm"),
    "rightforearm": ("rightforearm", "rightlowerarm", "rforearm"),
    "lefthand": ("lefthand", "lhand"),
    "righthand": ("righthand", "rhand"),
    "leftupleg": ("leftupleg", "leftthigh", "lupleg"),
    "rightupleg": ("rightupleg", "rightthigh", "rupleg"),
    "leftleg": ("leftleg", "leftcalf", "lleg"),
    "rightleg": ("rightleg", "rightcalf", "rleg"),
    "leftfoot": ("leftfoot", "lfoot"),
    "rightfoot": ("rightfoot", "rfoot"),
}

def find_armature(objects, label):
    found = [o for o in objects if o.type == "ARMATURE"]
    if not found:
        raise RuntimeError("No armature found for " + label)
    return max(found, key=lambda o: len(o.data.bones))

def bone_aliases(target_name):
    n = norm(target_name)
    target_map = {
        "root": ("hips",), "spine": ("lowerback", "spine"),
        "neck": ("neck",), "head": ("head",),
        "upperarml": ("leftarm",), "upperarmr": ("rightarm",),
        "forearml": ("leftforearm",), "forearmr": ("rightforearm",),
        "handl": ("lefthand",), "handr": ("righthand",),
        "thighl": ("leftupleg",), "thighr": ("rightupleg",),
        "shinl": ("leftleg",), "shinr": ("rightleg",),
        "footl": ("leftfoot",), "footr": ("rightfoot",),
    }
    if n in target_map:
        return target_map[n]
    for canonical, aliases in ALIASES.items():
        if n == norm(canonical) or any(n == norm(a) for a in aliases):
            return aliases + (canonical,)
    return (n,)

def main():
    a = args_after_separator()
    for path in (a.source_bvh, a.target_glb):
        if not os.path.isfile(path):
            raise FileNotFoundError(path)
    os.makedirs(os.path.dirname(os.path.abspath(a.output_glb)), exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=a.target_glb)
    target = find_armature(list(bpy.context.scene.objects), "target GLB")
    bvh_operator = bpy.ops.import_anim.bvh
    bvh_properties = {prop.identifier for prop in bvh_operator.get_rna_type().properties}
    bvh_kwargs = {"filepath": a.source_bvh}
    if "global_scale" in bvh_properties:
        bvh_kwargs["global_scale"] = a.scale
    elif "scale" in bvh_properties:
        bvh_kwargs["scale"] = a.scale
    if "frame_start" in bvh_properties:
        bvh_kwargs["frame_start"] = 1
    if "use_fps_scale" in bvh_properties:
        bvh_kwargs["use_fps_scale"] = True
    if "update_scene_fps" in bvh_properties:
        bvh_kwargs["update_scene_fps"] = True
    bvh_operator(**bvh_kwargs)
    source = find_armature([o for o in bpy.context.scene.objects if o != target], "BVH capture")
    source_map = {norm(b.name): b.name for b in source.pose.bones}
    mapped = []
    for bone in target.pose.bones:
        candidates = bone_aliases(bone.name)
        source_name = next((source_map[norm(c)] for c in candidates if norm(c) in source_map), None)
        if source_name:
            c = bone.constraints.new("COPY_ROTATION")
            c.name = "DHV_Mocap_" + source_name
            c.target = source
            c.subtarget = source_name
            c.owner_space = "LOCAL"
            c.target_space = "LOCAL"
            c.mix_mode = "REPLACE"
            mapped.append((bone.name, source_name))
            if norm(bone.name) == "root":
                loc = bone.constraints.new("COPY_LOCATION")
                loc.name = "DHV_Mocap_RootTranslation"
                loc.target = source
                loc.subtarget = source_name
                loc.owner_space = "LOCAL"
                loc.target_space = "LOCAL"
    if len(mapped) < 12:
        raise RuntimeError("Only %d bones mapped; refusing to export a poor retarget." % len(mapped))
    scene = bpy.context.scene
    start = int(scene.frame_start)
    end = int(scene.frame_end)
    bpy.ops.object.select_all(action="DESELECT")
    target.select_set(True)
    bpy.context.view_layer.objects.active = target
    bpy.ops.nla.bake(frame_start=start, frame_end=end, only_selected=False,
                     visual_keying=True, clear_constraints=True,
                     use_current_action=True, bake_types={"POSE"})
    for obj in list(bpy.context.scene.objects):
        if obj != target and obj.type == "ARMATURE":
            bpy.data.objects.remove(obj, do_unlink=True)
    bpy.ops.object.select_all(action="DESELECT")
    target.select_set(True)
    for child in target.children:
        child.select_set(True)
    bpy.context.view_layer.objects.active = target
    bpy.ops.export_scene.gltf(filepath=a.output_glb, export_format="GLB",
                              use_selection=True, export_animations=True,
                              export_skins=True, export_morph=True)
    print("DHV_MOCAP_RETARGET_OK", "mapped_bones=", len(mapped),
          "frames=", start, "-", end, "output=", a.output_glb)

if __name__ == "__main__":
    main()
