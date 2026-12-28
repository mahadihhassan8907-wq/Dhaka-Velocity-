#!/usr/bin/env python3
"""Attach shared 4K PBR detail textures to every exported GLB in Assets/."""
import os
import glob
import sys
import bpy
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import pbr4k_materials

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
ASSETS = os.path.join(ROOT, "Assets")
paths = sorted(glob.glob(os.path.join(ASSETS, "**", "*.glb"), recursive=True))
if not paths:
    raise RuntimeError("No GLB assets found for 4K PBR integration")

for index, path in enumerate(paths, 1):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    pbr4k_materials._IMAGES = None
    bpy.ops.import_scene.gltf(filepath=path)
    applied = 0
    for material in bpy.data.materials:
        if material.use_nodes and material.node_tree and material.node_tree.nodes.get("Principled BSDF"):
            before = any("4K albedo detail" in node.name for node in material.node_tree.nodes)
            pbr4k_materials.apply_4k_pbr(material)
            after = any("4K albedo detail" in node.name for node in material.node_tree.nodes)
            if after and not before:
                applied += 1
    if applied == 0:
        print("4K_PBR_ALREADY_PRESENT_OR_NO_PBR_MATERIAL", os.path.relpath(path, ASSETS))
        continue
    temp_path = path + ".4k.tmp.glb"
    bpy.ops.object.select_all(action="SELECT")
    bpy.context.view_layer.objects.active = next((o for o in bpy.context.scene.objects if o.type == "MESH"), None)
    bpy.ops.export_scene.gltf(filepath=temp_path, export_format="GLB",
                              use_selection=True, export_animations=True,
                              export_skins=True, export_morph=True)
    if not os.path.isfile(temp_path) or os.path.getsize(temp_path) < 20:
        raise RuntimeError("Failed to export 4K PBR GLB: " + path)
    os.replace(temp_path, path)
    print("DHV_4K_PBR_APPLIED", index, len(paths), os.path.relpath(path, ASSETS), "materials=", applied)

print("DHV_ALL_ASSETS_4K_PBR_COMPLETE", len(paths))
