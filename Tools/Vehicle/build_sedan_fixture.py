import bpy
import math
import os

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "Tests", "Fixtures", "SedanImportFixture.glb")
os.makedirs(os.path.dirname(OUT), exist_ok=True)

bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete(use_global=False)

def mat(name, color, metallic=0.0, roughness=0.65):
    material = bpy.data.materials.new(name)
    material.diffuse_color = (*color, 1.0)
    material.use_nodes = True
    shader = material.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (*color, 1.0)
    shader.inputs["Metallic"].default_value = metallic
    shader.inputs["Roughness"].default_value = roughness
    return material

paint = mat("Fixture_Paint", (0.06, 0.16, 0.36), 0.72, 0.24)
glass = mat("Fixture_Glass", (0.035, 0.09, 0.12), 0.15, 0.2)
rubber = mat("Fixture_Rubber", (0.018, 0.02, 0.024), 0.0, 0.9)
alloy = mat("Fixture_Alloy", (0.62, 0.68, 0.72), 0.88, 0.2)
red = mat("Fixture_Red", (0.8, 0.02, 0.01), 0.1, 0.3)

def cube(name, location, dimensions, material):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=location)
    obj = bpy.context.object
    obj.name = name
    obj.dimensions = dimensions
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.data.materials.append(material)
    return obj

def cylinder_x(name, location, radius, depth, material):
    bpy.ops.mesh.primitive_cylinder_add(vertices=32, radius=radius, depth=depth,
                                        location=location, rotation=(0.0, math.pi / 2.0, 0.0))
    obj = bpy.context.object
    obj.name = name
    obj.data.materials.append(material)
    for face in obj.data.polygons:
        face.use_smooth = True
    return obj

def torus_x(name, location, major, minor, material):
    bpy.ops.mesh.primitive_torus_add(major_segments=32, minor_segments=12,
                                     major_radius=major, minor_radius=minor,
                                     location=location, rotation=(0.0, math.pi / 2.0, 0.0))
    obj = bpy.context.object
    obj.name = name
    obj.data.materials.append(material)
    for face in obj.data.polygons:
        face.use_smooth = True
    return obj

# Vehicle coordinates are arranged to match the recovered GLB after Y-up export:
# front is glTF -Z, ground is Y=0, and the reusable source wheel sits at (-1,.39,-1.35).
cube("Sculpted body shell", (0.0, 0.0, 0.97), (1.96, 4.4, 0.26), paint)
cube("Hood center sculpt", (0.0, 1.45, 0.69), (0.95, 0.95, 0.05), paint)
cube("Front splitter", (0.0, 2.18, 0.30), (1.72, 0.18, 0.06), paint)
cube("Rear diffuser", (0.0, -2.12, 0.28), (1.55, 0.22, 0.07), paint)
cube("Roof", (0.0, 0.05, 1.27), (1.43, 1.12, 0.12), paint)
cube("Laminated glass", (0.0, 0.0, 1.05), (1.42, 2.2, 0.035), glass)
for side in (-1.0, 1.0):
    cube("Side skirt " + str(int(side)), (side * 0.91, 0.0, 0.40), (0.12, 2.5, 0.16), paint)
    cube("Side glass " + str(int(side)), (side * 0.79, 0.0, 1.05), (0.035, 1.1, 0.36), glass)
cube("LED headlamp", (0.0, 2.12, 0.79), (1.25, 0.06, 0.13), alloy)
cube("Rear LED lamp", (0.0, -2.12, 0.79), (1.20, 0.06, 0.12), red)
cube("Dashboard", (0.0, 0.70, 0.94), (1.45, 0.24, 0.20), rubber)
cube("Rear wing", (0.0, -2.02, 1.32), (1.8, 0.16, 0.08), paint)
cube("Wing support", (0.0, -1.98, 1.20), (0.08, 0.08, 0.20), alloy)

wheel_center = (-1.0, 1.35, 0.39)
torus_x("Rubber performance tire", wheel_center, 0.32, 0.07, rubber)
cylinder_x("Forged alloy rim", wheel_center, 0.245, 0.13, alloy)
cylinder_x("Wheel hub", wheel_center, 0.10, 0.16, alloy)
cylinder_x("Forged spoke", wheel_center, 0.20, 0.10, alloy)
cylinder_x("Ventilated brake rotor", wheel_center, 0.205, 0.035, alloy)

bpy.ops.object.select_all(action="DESELECT")
for obj in bpy.context.scene.objects:
    obj.select_set(True)
bpy.context.view_layer.objects.active = bpy.context.scene.objects[0]
bpy.ops.export_scene.gltf(
    filepath=OUT,
    export_format="GLB",
    export_yup=True,
    export_materials="EXPORT",
    export_cameras=False,
    export_lights=False,
)
if not os.path.isfile(OUT) or os.path.getsize(OUT) < 5000:
    raise RuntimeError("Sedan import fixture export failed")
print("EXPORTED_SEDAN_IMPORT_FIXTURE", os.path.getsize(OUT), OUT)
