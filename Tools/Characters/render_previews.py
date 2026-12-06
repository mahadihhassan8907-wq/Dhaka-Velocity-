import bpy
import math
import os
from mathutils import Vector

ROOT = os.getcwd()
MODEL_DIR = os.path.join(ROOT, "Assets", "Characters")
OUTPUT_DIR = os.path.join(ROOT, "build", "character-previews")
os.makedirs(OUTPUT_DIR, exist_ok=True)


def aim_camera(camera, target):
    camera.rotation_euler = (target - camera.location).to_track_quat("-Z", "Y").to_euler()


def render_character(name):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    model_path = os.path.join(MODEL_DIR, name + "_Original.glb")
    bpy.ops.import_scene.gltf(filepath=model_path)
    meshes = [obj for obj in bpy.context.scene.objects if obj.type == "MESH"]
    if not meshes:
        raise RuntimeError("No mesh objects imported for " + name)

    corners = []
    for obj in meshes:
        for corner in obj.bound_box:
            corners.append(obj.matrix_world @ Vector(corner))
    minimum = Vector((min(v.x for v in corners), min(v.y for v in corners), min(v.z for v in corners)))
    maximum = Vector((max(v.x for v in corners), max(v.y for v in corners), max(v.z for v in corners)))
    height = maximum.z - minimum.z
    target = Vector(((minimum.x + maximum.x) * 0.5, (minimum.y + maximum.y) * 0.5, minimum.z + height * 0.54))

    bpy.ops.mesh.primitive_plane_add(size=8, location=(target.x, target.y, minimum.z - 0.025))
    floor = bpy.context.object
    floor.name = "Preview_Ground"
    floor_mat = bpy.data.materials.new("Preview_Ground_Material")
    floor_mat.diffuse_color = (0.035, 0.055, 0.075, 1.0)
    floor.data.materials.append(floor_mat)

    world = bpy.data.worlds.new("Preview_World")
    bpy.context.scene.world = world
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.018, 0.028, 0.045, 1.0)
    world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.45

    for label, location, energy, size in [
        ("Key", (3.5, -4.0, 5.0), 950, 4.0),
        ("Fill", (-4.0, -2.0, 2.8), 520, 3.5),
        ("Rim", (1.0, 3.0, 4.0), 800, 3.0),
    ]:
        light_data = bpy.data.lights.new(label, type="AREA")
        light_data.energy = energy
        light_data.shape = "DISK"
        light_data.size = size
        light_obj = bpy.data.objects.new(label, light_data)
        bpy.context.collection.objects.link(light_obj)
        light_obj.location = Vector(location) + target
        aim_camera(light_obj, target)

    camera_data = bpy.data.cameras.new("Preview_Camera")
    camera = bpy.data.objects.new("Preview_Camera", camera_data)
    bpy.context.collection.objects.link(camera)
    camera.location = target + Vector((height * 0.95, -height * 2.8, height * 0.48))
    camera_data.lens = 55
    camera_data.clip_end = 100
    aim_camera(camera, target)
    scene = bpy.context.scene
    scene.camera = camera
    try:
        scene.render.engine = "BLENDER_EEVEE_NEXT"
    except Exception:
        scene.render.engine = "BLENDER_EEVEE"
    if hasattr(scene, "eevee"):
        scene.eevee.taa_render_samples = 48
    scene.render.resolution_x = 900
    scene.render.resolution_y = 900
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.filepath = os.path.join(OUTPUT_DIR, name + "_three_quarter.png")
    bpy.ops.render.render(write_still=True)
    print("RENDERED_CHARACTER_PREVIEW", name, scene.render.filepath)


for character_name in ("Marcus", "Felix", "Damian"):
    render_character(character_name)

print("ALL_CHARACTER_VISUAL_PREVIEWS_COMPLETED")
