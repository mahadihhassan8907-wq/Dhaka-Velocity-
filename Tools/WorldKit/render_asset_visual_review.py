import bpy
import json
import math
import os
from mathutils import Vector

ROOT = os.getcwd()
ASSET_ROOTS = [os.path.join(ROOT, "Assets"), os.path.join(ROOT, "Assets", "WorldKit"), os.path.join(ROOT, "Assets", "Characters"), os.path.join(ROOT, "Assets", "Train")]
SHARD_COUNT = max(1, int(os.environ.get("DHV_REVIEW_SHARD_COUNT", "1")))
SHARD_INDEX = max(0, int(os.environ.get("DHV_REVIEW_SHARD_INDEX", "0")))
OUT = os.path.join(ROOT, "build", "asset-visual-review", "shard-%d-of-%d" % (SHARD_INDEX + 1, SHARD_COUNT))
os.makedirs(OUT, exist_ok=True)
ALL_ASSETS = sorted(path for folder in ASSET_ROOTS if os.path.isdir(folder) for path in (os.path.join(folder, f) for f in os.listdir(folder) if f.lower().endswith(".glb")))
ASSETS = [path for index, path in enumerate(ALL_ASSETS) if index % SHARD_COUNT == SHARD_INDEX]
if not ASSETS:
    raise RuntimeError("No GLB assets found for visual review")

def aim(obj, target):
    obj.rotation_euler = (target - obj.location).to_track_quat("-Z", "Y").to_euler()

def clear():
    bpy.ops.wm.read_factory_settings(use_empty=True)

def render_one(path, index):
    clear()
    bpy.ops.import_scene.gltf(filepath=path)
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    if not meshes:
        raise RuntimeError("No mesh geometry in " + path)
    corners = [o.matrix_world @ Vector(c) for o in meshes for c in o.bound_box]
    lo = Vector((min(v.x for v in corners), min(v.y for v in corners), min(v.z for v in corners)))
    hi = Vector((max(v.x for v in corners), max(v.y for v in corners), max(v.z for v in corners)))
    center = (lo + hi) * 0.5
    extent = max(hi.x-lo.x, hi.y-lo.y, hi.z-lo.z, 0.25)
    bpy.ops.mesh.primitive_plane_add(size=extent*5.0, location=(center.x, center.y, lo.z - max(0.015, extent*0.008)))
    floor = bpy.context.object
    floor.name = "Review_Ground"
    fm = bpy.data.materials.new("Review_Ground_Matte")
    fm.diffuse_color = (0.055, 0.068, 0.078, 1)
    fm.use_nodes = True
    fm.node_tree.nodes.get("Principled BSDF").inputs["Base Color"].default_value = (0.055,0.068,0.078,1)
    fm.node_tree.nodes.get("Principled BSDF").inputs["Roughness"].default_value = 0.88
    floor.data.materials.append(fm)

    world = bpy.data.worlds.new("Review_Studio_World")
    bpy.context.scene.world = world
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.12,0.15,0.19,1)
    world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.42
    for name, offset, power, size in [
        ("Key", (2.8,-3.4,4.2), 1150, 4.0),
        ("Fill", (-3.5,-1.2,2.1), 620, 3.0),
        ("Rim", (0.6,3.0,3.8), 900, 2.5),
    ]:
        data = bpy.data.lights.new(name, "AREA")
        data.energy = power
        data.shape = "DISK"
        data.size = size
        light = bpy.data.objects.new(name, data)
        bpy.context.collection.objects.link(light)
        light.location = center + Vector(offset) * max(1.0, extent*0.55)
        aim(light, center + Vector((0,0,extent*0.12)))

    cam_data = bpy.data.cameras.new("Review_Camera")
    cam = bpy.data.objects.new("Review_Camera", cam_data)
    bpy.context.collection.objects.link(cam)
    cam.location = center + Vector((extent*1.6, -extent*2.6, extent*1.25))
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = extent * 1.9
    cam_data.lens = 55
    aim(cam, center)
    scene = bpy.context.scene
    scene.camera = cam
    try:
        scene.render.engine = "BLENDER_EEVEE_NEXT"
    except TypeError:
        scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = 448
    scene.render.resolution_y = 448
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.filepath = os.path.join(OUT, f"{index:03d}_{os.path.basename(path)[:-4]}.png")
    try:
        scene.view_settings.view_transform = "AgX"
    except TypeError:
        scene.view_settings.view_transform = "Standard"
    bpy.ops.render.render(write_still=True)
    return {
        "asset": os.path.relpath(path, ROOT),
        "preview": os.path.relpath(scene.render.filepath, ROOT),
        "mesh_objects": len(meshes),
        "vertices": sum(len(o.data.vertices) for o in meshes),
        "triangles": sum(sum(len(p.vertices)-2 for p in o.data.polygons) for o in meshes),
        "materials": len({m.name for o in meshes for m in o.data.materials if m}),
        "bounds_m": [round(hi.x-lo.x,3), round(hi.y-lo.y,3), round(hi.z-lo.z,3)]
    }

report=[]
for i,path in enumerate(ASSETS,1):
    try:
        item=render_one(path,i)
        report.append(item)
        print("ASSET_REVIEW_RENDERED", item["asset"], item["vertices"], item["triangles"], item["materials"])
    except Exception as exc:
        report.append({"asset":os.path.relpath(path,ROOT),"error":str(exc)})
        print("ASSET_REVIEW_FAILED", path, repr(exc))
with open(os.path.join(OUT,"asset-review-report.json"),"w",encoding="utf-8") as f:
    json.dump({"asset_count":len(ASSETS),"rendered":sum("preview" in x for x in report),"failed":sum("error" in x for x in report),"assets":report},f,indent=2)
print("ASSET_VISUAL_REVIEW_COMPLETE", "shard", SHARD_INDEX + 1, "of", SHARD_COUNT, len(ASSETS), sum("preview" in x for x in report), sum("error" in x for x in report))
