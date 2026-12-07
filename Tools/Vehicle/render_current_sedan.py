import bpy
import math
import os
from mathutils import Matrix, Vector

ROOT = os.getcwd()
MODEL_PATH = os.path.join(ROOT, "Assets", "DhakaVelocity_Super3D_SportSedan_Optimized.glb")
OUTPUT_DIR = os.path.join(ROOT, "build", "vehicle-previews")
os.makedirs(OUTPUT_DIR, exist_ok=True)

if not os.path.isfile(MODEL_PATH):
    raise RuntimeError("Current in-game sedan GLB not found: " + MODEL_PATH)

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=MODEL_PATH)
meshes = [obj for obj in bpy.context.scene.objects if obj.type == "MESH"]

# The GLB stores one authored wheel assembly. Reproduce the same four-corner
# mirrored assembly that the Godot runtime builds from its measured tire bounds.
wheel_source_names = (
    "Rubber performance tire",
    "Forged alloy rim",
    "Wheel hub",
    "Forged spoke",
    "Ventilated brake rotor",
)
tire_sources = [obj for obj in meshes if obj.name.startswith("Rubber performance tire")]
if len(tire_sources) == 1:
    source_tire = tire_sources[0]
    tire_corners = [source_tire.matrix_world @ Vector(corner) for corner in source_tire.bound_box]
    tire_center = sum(tire_corners, Vector()) / len(tire_corners)
    wheel_sources = [obj for obj in meshes if any(obj.name.startswith(name) for name in wheel_source_names)]
    wheel_centers = [
        Vector((-abs(tire_center.x), -abs(tire_center.y), tire_center.z)),
        Vector(( abs(tire_center.x), -abs(tire_center.y), tire_center.z)),
        Vector((-abs(tire_center.x),  abs(tire_center.y), tire_center.z)),
        Vector(( abs(tire_center.x),  abs(tire_center.y), tire_center.z)),
    ]
    for wheel_index, target_center in enumerate(wheel_centers):
        offset = target_center - tire_center
        if offset.length < 0.001:
            continue
        for source in wheel_sources:
            duplicate = source.copy()
            duplicate.data = source.data.copy()
            duplicate.name = source.name + "_PreviewWheel_%d" % wheel_index
            bpy.context.collection.objects.link(duplicate)
            if target_center.x < 0.0:
                # Reflect the left-side wheel assembly across the axle center
                # so its alloy face points outward, matching the runtime setup.
                duplicate.matrix_world = (
                    Matrix.Translation(target_center)
                    @ Matrix.Scale(-1.0, 4, Vector((1.0, 0.0, 0.0)))
                    @ Matrix.Translation(-tire_center)
                    @ source.matrix_world
                )
            else:
                duplicate.matrix_world = Matrix.Translation(offset) @ source.matrix_world
            meshes.append(duplicate)
    print("SEDAN_PREVIEW_REBUILT_WHEELS", len(wheel_centers), "from", len(wheel_sources), "authored parts")
print("SEDAN_DIAGNOSTIC_OBJECT_COUNT", len(meshes))
for obj in meshes:
    world_corners = [obj.matrix_world @ Vector(corner) for corner in obj.bound_box]
    lo = Vector((min(v.x for v in world_corners), min(v.y for v in world_corners), min(v.z for v in world_corners)))
    hi = Vector((max(v.x for v in world_corners), max(v.y for v in world_corners), max(v.z for v in world_corners)))
    material_names = [slot.material.name if slot.material else "NONE" for slot in obj.material_slots]
    print("SEDAN_MESH", obj.name, "loc", tuple(round(v, 3) for v in obj.location), "rot", tuple(round(v, 3) for v in obj.rotation_euler), "scale", tuple(round(v, 3) for v in obj.scale), "world_bounds", tuple(round(v, 3) for v in lo), tuple(round(v, 3) for v in hi), "materials", material_names)
if not meshes:
    raise RuntimeError("No mesh objects imported from the current in-game sedan GLB")

corners = [obj.matrix_world @ Vector(corner) for obj in meshes for corner in obj.bound_box]
minimum = Vector((min(v.x for v in corners), min(v.y for v in corners), min(v.z for v in corners)))
maximum = Vector((max(v.x for v in corners), max(v.y for v in corners), max(v.z for v in corners)))
center = (minimum + maximum) * 0.5
size = maximum - minimum
span = max(size.x, size.y, size.z, 1.0)

# Neutral studio floor and world; imported GLB materials/textures remain untouched.
bpy.ops.mesh.primitive_plane_add(size=span * 8.0, location=(center.x, center.y, minimum.z - span * 0.025))
floor = bpy.context.object
floor.name = "Preview_Ground"
floor_mat = bpy.data.materials.new("Preview_Ground_Material")
floor_mat.use_nodes = True
floor_shader = floor_mat.node_tree.nodes.get("Principled BSDF")
if floor_shader:
    floor_shader.inputs["Base Color"].default_value = (0.035, 0.045, 0.06, 1.0)
    floor_shader.inputs["Roughness"].default_value = 0.82
floor.data.materials.append(floor_mat)

world = bpy.data.worlds.new("Vehicle_Preview_World")
bpy.context.scene.world = world
world.use_nodes = True
world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.12, 0.15, 0.19, 1.0)
world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.5

for label, offset, energy, light_size in [
    ("Key", (span * 1.6, -span * 1.8, span * 2.4), 1800, span * 1.2),
    ("Fill", (-span * 2.0, -span * 0.7, span * 1.2), 950, span * 1.4),
    ("Rim", (span * 0.4, span * 2.0, span * 1.8), 1450, span * 1.0),
]:
    data = bpy.data.lights.new(label, type="AREA")
    data.energy = energy
    data.shape = "DISK"
    data.size = light_size
    obj = bpy.data.objects.new(label, data)
    bpy.context.collection.objects.link(obj)
    obj.location = center + Vector(offset)
    obj.rotation_euler = (center - obj.location).to_track_quat("-Z", "Y").to_euler()

camera_data = bpy.data.cameras.new("Vehicle_Preview_Camera")
camera = bpy.data.objects.new("Vehicle_Preview_Camera", camera_data)
bpy.context.collection.objects.link(camera)
camera_data.lens = 52
camera_data.clip_end = span * 30
scene = bpy.context.scene
scene.camera = camera
try:
    scene.render.engine = "BLENDER_EEVEE_NEXT"
except Exception:
    scene.render.engine = "BLENDER_EEVEE"
scene.render.resolution_x = 960
scene.render.resolution_y = 640
scene.render.resolution_percentage = 75
if hasattr(scene, "eevee") and hasattr(scene.eevee, "taa_render_samples"):
    scene.eevee.taa_render_samples = 16
if hasattr(scene, "render"):
    scene.render.use_file_extension = True
scene.render.image_settings.file_format = "PNG"
scene.view_settings.view_transform = "Standard"
scene.view_settings.look = "Medium High Contrast"


def render_view(name, offset):
    camera.location = center + Vector(offset)
    camera.rotation_euler = (center - camera.location).to_track_quat("-Z", "Y").to_euler()
    camera_data.lens = 52
    scene.render.filepath = os.path.join(OUTPUT_DIR, name + ".png")
    bpy.ops.render.render(write_still=True)
    print("RENDERED_CURRENT_SEDAN_PREVIEW", name, scene.render.filepath)


# In this GLB, the front grille is at +Y and the rear lamps are at -Y.
render_view("current_sedan_front_three_quarter", (span * 1.25, span * 1.9, span * 0.95))
render_view("current_sedan_rear_three_quarter", (-span * 1.25, -span * 1.9, span * 0.95))
render_view("current_sedan_side", (span * 2.8, 0.0, span * 0.55))
print("ALL_CURRENT_SEDAN_PREVIEWS_COMPLETED")
