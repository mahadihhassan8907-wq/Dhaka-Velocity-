import bpy
import math
import os
import sys
from mathutils import Vector
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "WorldKit"))
from pbr4k_materials import apply_4k_pbr

PROJECT_ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT_DIR = os.path.join(PROJECT_ROOT, "Assets", "Characters")
os.makedirs(OUT_DIR, exist_ok=True)

def clear_scene():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    for datablocks in (bpy.data.meshes, bpy.data.curves, bpy.data.materials, bpy.data.armatures, bpy.data.actions):
        for block in list(datablocks):
            if block.users == 0:
                datablocks.remove(block)

def material(name, color, roughness=0.72, metallic=0.0):
    mat = bpy.data.materials.new(name)
    mat.diffuse_color = (*color, 1.0)
    mat.use_nodes = True
    shader = mat.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (*color, 1.0)
    shader.inputs["Roughness"].default_value = roughness
    shader.inputs["Metallic"].default_value = metallic
    if any(token in name.lower() for token in ("jacket", "shirt", "pants", "shoes", "clothing_trim", "hair", "boot")):
        nodes = mat.node_tree.nodes
        links = mat.node_tree.links
        wear_noise = nodes.new("ShaderNodeTexNoise")
        wear_noise.name = name + "_fabric_wear_noise"
        wear_noise.inputs["Scale"].default_value = 34.0
        wear_noise.inputs["Detail"].default_value = 4.0
        wear_ramp = nodes.new("ShaderNodeValToRGB")
        wear_ramp.name = name + "_fabric_age_ramp"
        wear_ramp.color_ramp.elements[0].position = 0.22
        wear_ramp.color_ramp.elements[0].color = (0.78, 0.75, 0.70, 1.0)
        wear_ramp.color_ramp.elements[1].position = 0.82
        links.new(wear_noise.outputs["Fac"], wear_ramp.inputs["Fac"])
        albedo_mix = nodes.new("ShaderNodeMixRGB")
        albedo_mix.name = name + "_fabric_dirt_layer"
        albedo_mix.blend_type = "MULTIPLY"
        albedo_mix.inputs["Fac"].default_value = 0.28
        albedo_mix.inputs["Color1"].default_value = (*color, 1.0)
        links.new(wear_ramp.outputs["Color"], albedo_mix.inputs["Color2"])
        links.new(albedo_mix.outputs["Color"], shader.inputs["Base Color"])
        shader.inputs["Roughness"].default_value = min(0.96, roughness + 0.06)
    apply_4k_pbr(mat)
    return mat

def build_rig(name):
    arm_data = bpy.data.armatures.new(name + "_Rig")
    arm = bpy.data.objects.new(name + "_Rig", arm_data)
    bpy.context.collection.objects.link(arm)
    bpy.context.view_layer.objects.active = arm
    arm.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    if arm_data.edit_bones:
        arm_data.edit_bones.remove(arm_data.edit_bones[0])

    specs = {
        "root": ((0, 0, 0.02), (0, 0, 0.96), None),
        "spine": ((0, 0, 0.96), (0, 0, 1.53), "root"),
        "neck": ((0, 0, 1.53), (0, 0, 1.68), "spine"),
        "head": ((0, 0, 1.68), (0, 0, 1.91), "neck"),
        "jaw": ((0, -0.015, 1.70), (0, -0.02, 1.57), "head"),
        "eye.L": ((-0.052, -0.12, 1.805), (-0.052, -0.20, 1.805), "head"),
        "eye.R": ((0.052, -0.12, 1.805), (0.052, -0.20, 1.805), "head"),
        "lid.L": ((-0.052, -0.14, 1.825), (-0.052, -0.18, 1.825), "head"),
        "lid.R": ((0.052, -0.14, 1.825), (0.052, -0.18, 1.825), "head"),
    }
    for side, sign in (("L", -1), ("R", 1)):
        specs["upper_arm." + side] = ((sign * 0.27, 0, 1.49), (sign * 0.40, 0, 1.19), "spine")
        specs["forearm." + side] = ((sign * 0.40, 0, 1.19), (sign * 0.43, -0.005, 0.91), "upper_arm." + side)
        specs["hand." + side] = ((sign * 0.43, -0.005, 0.91), (sign * 0.44, -0.02, 0.78), "forearm." + side)
        specs["thigh." + side] = ((sign * 0.13, 0, 0.98), (sign * 0.14, 0, 0.53), "root")
        specs["shin." + side] = ((sign * 0.14, 0, 0.53), (sign * 0.14, -0.015, 0.14), "thigh." + side)
        specs["foot." + side] = ((sign * 0.14, -0.015, 0.14), (sign * 0.14, -0.24, 0.08), "shin." + side)

    # Independent finger phalanges and toe controls give the exported rig
    # useful hand/foot articulation instead of one rigid hand block.
    for side, sign in (("L", -1), ("R", 1)):
        for digit_index, digit in enumerate(("index", "middle", "ring", "pinky")):
            x = sign * 0.43 + sign * (digit_index - 1.5) * 0.035
            start = (x, -0.045, 0.82)
            mid = (x + sign * 0.004, -0.053, 0.792)
            tip = (x + sign * 0.008, -0.060, 0.755)
            first = "finger." + digit + ".01." + side
            second = "finger." + digit + ".02." + side
            specs[first] = (start, mid, "hand." + side)
            specs[second] = (mid, tip, first)
        thumb_start = (sign * 0.355, -0.04, 0.86)
        thumb_mid = (sign * 0.325, -0.052, 0.825)
        thumb_tip = (sign * 0.315, -0.062, 0.785)
        specs["finger.thumb.01." + side] = (thumb_start, thumb_mid, "hand." + side)
        specs["finger.thumb.02." + side] = (thumb_mid, thumb_tip, "finger.thumb.01." + side)
        specs["toe." + side] = ((sign * 0.14, -0.18, 0.10), (sign * 0.14, -0.31, 0.08), "foot." + side)

    bones = {}
    for bone_name, (head, tail, parent_name) in specs.items():
        bone = arm_data.edit_bones.new(bone_name)
        bone.head = head
        bone.tail = tail
        bone.use_deform = True
        bones[bone_name] = bone
    for bone_name, (_, _, parent_name) in specs.items():
        if parent_name:
            bones[bone_name].parent = bones[parent_name]
    bpy.ops.object.mode_set(mode="OBJECT")
    arm.show_in_front = True
    arm.display_type = "WIRE"
    arm.select_set(False)
    return arm

def assign_to_bone(obj, arm, bone_name):
    # Each low-poly part is rigidly weighted to one bone. This keeps the
    # character lightweight while allowing real skeletal animation.
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    obj.select_set(False)
    group = obj.vertex_groups.new(name=bone_name)
    if obj.data.vertices:
        group.add(list(range(len(obj.data.vertices))), 1.0, "REPLACE")
    modifier = obj.modifiers.new("Character_Skin", "ARMATURE")
    modifier.object = arm
    obj.parent = arm
    obj.matrix_parent_inverse = arm.matrix_world.inverted()
    return obj

def ellipsoid(name, location, scale, mat, arm, bone, segments=24, rings=16):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segments, ring_count=rings, radius=1.0, location=location)
    obj = bpy.context.object
    obj.name = name
    obj.scale = scale
    obj.data.materials.append(mat)
    for poly in obj.data.polygons:
        poly.use_smooth = True
    return assign_to_bone(obj, arm, bone)

def segment(name, start, end, radius, mat, arm, bone, depth_radius=None):
    a = Vector(start)
    b = Vector(end)
    direction = b - a
    midpoint = (a + b) * 0.5
    if direction.length > max(radius * 2.5, 0.16):
        # Long body parts use rounded tapered cylinders rather than isolated
        # sphere-segments. The bevel softens elbows, knees and clothing seams.
        bpy.ops.mesh.primitive_cylinder_add(
            vertices=32, radius=radius, depth=direction.length, location=midpoint
        )
        obj = bpy.context.object
        obj.name = name
        if depth_radius is not None:
            obj.scale.y = depth_radius / radius
        obj.rotation_mode = "QUATERNION"
        obj.rotation_quaternion = direction.to_track_quat("Z", "Y")
        bevel = obj.modifiers.new("Soft rounded edges", "BEVEL")
        bevel.width = min(radius * 0.38, direction.length * 0.16)
        bevel.segments = 5
        bevel.profile = 0.5
        normal = obj.modifiers.new("Weighted surface normals", "WEIGHTED_NORMAL")
        normal.keep_sharp = True
    else:
        bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=16, radius=1.0, location=midpoint)
        obj = bpy.context.object
        obj.name = name
        obj.scale = (radius, depth_radius if depth_radius is not None else radius, direction.length * 0.62)
        obj.rotation_mode = "QUATERNION"
        obj.rotation_quaternion = direction.to_track_quat("Z", "Y")
    obj.data.materials.append(mat)
    for poly in obj.data.polygons:
        poly.use_smooth = True
    return assign_to_bone(obj, arm, bone)

def add_character_animations(arm, name):
    arm.animation_data_create()

    def add_nla_clip(clip_name, poses, frame_end):
        action = bpy.data.actions.new(name + "_" + clip_name)
        arm.animation_data.action = action
        for frame, pose_data in poses.items():
            bpy.context.scene.frame_set(frame)
            for bone_name, rotation in pose_data.items():
                pose_bone = arm.pose.bones.get(bone_name)
                if pose_bone is None:
                    continue
                pose_bone.rotation_mode = "XYZ"
                pose_bone.rotation_euler = rotation
                pose_bone.keyframe_insert(data_path="rotation_euler", frame=frame, group=bone_name)
        track = arm.animation_data.nla_tracks.new()
        track.name = clip_name
        strip = track.strips.new(clip_name, 1, action)
        strip.blend_type = "REPLACE"
        strip.influence = 1.0
        strip.mute = False
        strip.action_frame_start = 1
        strip.action_frame_end = frame_end
        arm.animation_data.action = None

    add_nla_clip("Idle_Breathing", {
        1:  {"spine": (0, 0, 0), "neck": (0, 0, 0), "head": (0, 0, 0), "upper_arm.L": (0, 0, 0), "upper_arm.R": (0, 0, 0)},
        20: {"spine": (0.018, 0, 0), "neck": (-0.008, 0, 0), "head": (0, 0, 0.018), "upper_arm.L": (0, 0, -0.012), "upper_arm.R": (0, 0, 0.012)},
        40: {"spine": (0, 0, 0), "neck": (0, 0, 0), "head": (0, 0, 0), "upper_arm.L": (0, 0, 0), "upper_arm.R": (0, 0, 0)},
    }, 40)

    # Facial performance clips: jaw articulation for dialogue and independent eyelid closure.
    add_nla_clip("Talk_Jaw", {
        1: {"jaw": (0.0, 0.0, 0.0)},
        4: {"jaw": (0.24, 0.0, 0.0)},
        7: {"jaw": (0.04, 0.0, 0.0)},
        10: {"jaw": (0.20, 0.0, 0.0)},
        13: {"jaw": (0.0, 0.0, 0.0)},
    }, 13)
    add_nla_clip("Blink", {
        1: {"lid.L": (0.0, 0.0, 0.0), "lid.R": (0.0, 0.0, 0.0)},
        2: {"lid.L": (0.62, 0.0, 0.0), "lid.R": (0.62, 0.0, 0.0)},
        4: {"lid.L": (0.0, 0.0, 0.0), "lid.R": (0.0, 0.0, 0.0)},
    }, 4)

    add_nla_clip("Eye_Gaze", {
        1: {"eye.L": (0.0, 0.0, 0.0), "eye.R": (0.0, 0.0, 0.0)},
        8: {"eye.L": (0.0, 0.10, 0.0), "eye.R": (0.0, 0.10, 0.0)},
        16: {"eye.L": (0.0, -0.10, 0.0), "eye.R": (0.0, -0.10, 0.0)},
        24: {"eye.L": (0.0, 0.0, 0.0), "eye.R": (0.0, 0.0, 0.0)},
    }, 24)

    # Additional authored gameplay poses: social conversation, looking around,
    # crouched movement readiness and a non-violent impact recovery.
    add_nla_clip("Conversation_Gesture", {
        1: {"spine": (0.0, 0.0, 0.0), "upper_arm.L": (0.0, 0.0, -0.08), "upper_arm.R": (0.0, 0.0, 0.08), "forearm.L": (0.10, 0.0, 0.0), "forearm.R": (0.10, 0.0, 0.0)},
        10: {"spine": (-0.025, 0.0, 0.0), "upper_arm.L": (-0.22, 0.0, -0.18), "upper_arm.R": (-0.08, 0.0, 0.20), "forearm.L": (0.34, 0.0, 0.0), "forearm.R": (0.18, 0.0, 0.0)},
        20: {"spine": (0.0, 0.0, 0.0), "upper_arm.L": (0.0, 0.0, -0.08), "upper_arm.R": (0.0, 0.0, 0.08), "forearm.L": (0.10, 0.0, 0.0), "forearm.R": (0.10, 0.0, 0.0)},
    }, 20)
    add_nla_clip("Look_Around", {
        1: {"neck": (0.0, 0.0, 0.0), "head": (0.0, 0.0, 0.0)},
        12: {"neck": (0.0, 0.0, 0.28), "head": (0.0, 0.0, 0.16)},
        24: {"neck": (0.0, 0.0, -0.28), "head": (0.0, 0.0, -0.16)},
        36: {"neck": (0.0, 0.0, 0.0), "head": (0.0, 0.0, 0.0)},
    }, 36)
    add_nla_clip("Crouch_Idle", {
        1: {"root": (0.0, 0.0, 0.0), "spine": (0.20, 0.0, 0.0), "thigh.L": (0.72, 0.0, 0.0), "thigh.R": (0.72, 0.0, 0.0), "shin.L": (-1.05, 0.0, 0.0), "shin.R": (-1.05, 0.0, 0.0), "upper_arm.L": (-0.18, 0.0, -0.12), "upper_arm.R": (-0.18, 0.0, 0.12)},
        20: {"root": (0.0, 0.0, 0.0), "spine": (0.22, 0.0, 0.0), "thigh.L": (0.74, 0.0, 0.0), "thigh.R": (0.74, 0.0, 0.0), "shin.L": (-1.08, 0.0, 0.0), "shin.R": (-1.08, 0.0, 0.0), "upper_arm.L": (-0.16, 0.0, -0.12), "upper_arm.R": (-0.16, 0.0, 0.12)},
    }, 20)
    add_nla_clip("Hit_Reaction", {
        1: {"spine": (0.0, 0.0, 0.0), "head": (0.0, 0.0, 0.0), "upper_arm.L": (0.0, 0.0, 0.0), "upper_arm.R": (0.0, 0.0, 0.0)},
        4: {"spine": (-0.18, 0.0, 0.0), "head": (0.14, 0.0, 0.0), "upper_arm.L": (-0.75, 0.0, -0.35), "upper_arm.R": (-0.75, 0.0, 0.35)},
        12: {"spine": (-0.06, 0.0, 0.0), "head": (0.04, 0.0, 0.0), "upper_arm.L": (-0.25, 0.0, -0.15), "upper_arm.R": (-0.25, 0.0, 0.15)},
        22: {"spine": (0.0, 0.0, 0.0), "head": (0.0, 0.0, 0.0), "upper_arm.L": (0.0, 0.0, 0.0), "upper_arm.R": (0.0, 0.0, 0.0)},
    }, 22)

    walk_poses = {}
    for frame, swing in ((1, 0.34), (11, -0.34), (21, 0.34)):
        walk_poses[frame] = {
            "spine": (0.015, 0, 0),
            "head": (0, 0, 0),
            "thigh.L": (swing, 0, 0), "thigh.R": (-swing, 0, 0),
            "shin.L": (-max(0.0, swing) * 0.42, 0, 0), "shin.R": (-max(0.0, -swing) * 0.42, 0, 0),
            "upper_arm.L": (-swing * 0.62, 0, 0), "upper_arm.R": (swing * 0.62, 0, 0),
            "forearm.L": (0.10, 0, 0), "forearm.R": (0.10, 0, 0),
        }
    add_nla_clip("Walk_Cycle", walk_poses, 21)

    run_poses = {}
    for frame, swing in ((1, 0.62), (9, -0.62), (17, 0.62)):
        run_poses[frame] = {
            "spine": (0.065, 0, 0),
            "head": (-0.025, 0, 0),
            "thigh.L": (swing, 0, 0), "thigh.R": (-swing, 0, 0),
            "shin.L": (-max(0.0, swing) * 0.75, 0, 0), "shin.R": (-max(0.0, -swing) * 0.75, 0, 0),
            "upper_arm.L": (-swing * 0.82, 0, 0), "upper_arm.R": (swing * 0.82, 0, 0),
            "forearm.L": (0.24, 0, 0), "forearm.R": (0.24, 0, 0),
        }
    add_nla_clip("Run_Cycle", run_poses, 17)
    arm.animation_data.action = None
    bpy.context.scene.frame_start = 1
    bpy.context.scene.frame_end = 40

def add_face_blend_shapes(obj):
    # Authored facial morph targets for a small dialogue viseme set. These
    # targets are intentionally local to the mouth mesh so the head silhouette
    # remains stable while the dialogue system drives mouth articulation.
    basis = obj.shape_key_add(name="Basis")
    base_coords = [vertex.co.copy() for vertex in basis.data]
    center = sum(base_coords, Vector((0.0, 0.0, 0.0))) / max(1, len(base_coords))
    for shape_name in ("viseme_A", "viseme_E", "viseme_O", "viseme_M", "smile", "jaw_open"):
        shape = obj.shape_key_add(name=shape_name)
        for vertex_index, base in enumerate(base_coords):
            relative = base - center
            front_weight = max(0.0, min(1.0, -relative.y / 0.012))
            lower_weight = max(0.0, min(1.0, -relative.z / 0.006))
            delta = Vector((0.0, 0.0, 0.0))
            if shape_name == "viseme_A":
                delta = Vector((relative.x * 0.12, -0.0025 * front_weight, -0.005 * lower_weight))
            elif shape_name == "viseme_E":
                delta = Vector((relative.x * 0.18, -0.0015 * front_weight, 0.001 * lower_weight))
            elif shape_name == "viseme_O":
                delta = Vector((-relative.x * 0.24, -0.0035 * front_weight, relative.z * 0.18))
            elif shape_name == "viseme_M":
                delta = Vector((-relative.x * 0.10, 0.0015 * front_weight, -relative.z * 0.18))
            elif shape_name == "smile":
                delta = Vector((relative.x * 0.16, -0.001 * front_weight, abs(relative.x) * 0.12))
            elif shape_name == "jaw_open":
                delta = Vector((0.0, -0.002 * front_weight, -0.007 * lower_weight))
            shape.data[vertex_index].co = base + delta


def build_character(index, config):
    clear_scene()
    name = config["name"]
    skin = material("Skin_" + name, config["skin"], 0.82)
    hair = material("Hair_" + name, config["hair"], 0.86)
    jacket = material("Jacket_" + name, config["jacket"], 0.76)
    shirt = material("Shirt_" + name, config["shirt"], 0.78)
    pants = material("Pants_" + name, config["pants"], 0.84)
    shoes = material("Shoes_" + name, config["shoes"], 0.66)
    dark = material("Face_Details_" + name, (0.035, 0.025, 0.022), 0.5)
    eye_white = material("Eye_White_" + name, (0.88, 0.82, 0.73), 0.4)
    iris = material("Iris_" + name, config["iris"], 0.35)
    beard = material("Facial_Hair_" + name, config["beard"], 0.9)
    trim = material("Clothing_Trim_" + name, config["trim"], 0.55, 0.15)
    arm = build_rig(name)
    # Match the heights from the Dhaka Velocity protagonist reference sheet.
    # The Blender character rig is approximately 1.97 m from sole to hairline.
    arm.scale.z = float(config.get("height_m", 1.82)) / 1.97

    # Pelvis, torso and layered jacket/shirt.
    ellipsoid("Body_Pelvis", (0, 0, 0.98), (0.205, 0.135, 0.19), pants, arm, "root")
    ellipsoid("Body_Torso", (0, 0, 1.31), (config["shoulders"] * 0.46, 0.165, 0.36), skin, arm, "spine")
    ellipsoid("Jacket_Torso", (0, -0.006, 1.31), (config["shoulders"] * 0.49, 0.18, 0.36), jacket, arm, "spine")
    ellipsoid("Shirt_Front_Panel", (0, -0.168, 1.31), (0.085, 0.026, 0.21), shirt, arm, "spine")
    # Reference-specific garment details: Marcus's black button shirt, Felix's
    # light zip hoodie with dark tee, and Damian's olive overshirt.
    if index == 0:
        for button_index in range(5):
            z_button = 1.48 - button_index * 0.075
            ellipsoid("Marcus_Button_" + str(button_index), (0.0, -0.207, z_button),
                      (0.009, 0.008, 0.009), trim, arm, "spine", 12, 8)
        segment("Marcus_Collar_L", (-0.10, -0.17, 1.53), (0.0, -0.205, 1.43),
                0.024, jacket, arm, "spine", 0.014)
        segment("Marcus_Collar_R", (0.10, -0.17, 1.53), (0.0, -0.205, 1.43),
                0.024, jacket, arm, "spine", 0.014)
    elif index == 1:
        segment("Felix_Hoodie_Zip", (0.0, -0.205, 1.50), (0.0, -0.205, 1.10),
                0.008, trim, arm, "spine", 0.008)
        ellipsoid("Felix_Hood", (0, 0.105, 1.48), (0.22, 0.10, 0.22), jacket, arm, "spine")
        for side, sign in (("L", -1), ("R", 1)):
            segment("Felix_Sleeve_Stripe_" + side,
                    (sign * 0.34, -0.102, 1.43), (sign * 0.40, -0.108, 1.05),
                    0.018, trim, arm, "upper_arm." + side, 0.012)
    elif index == 2:
        for button_index in range(5):
            z_button = 1.48 - button_index * 0.075
            ellipsoid("Damian_Button_" + str(button_index), (0.0, -0.207, z_button),
                      (0.009, 0.008, 0.009), trim, arm, "spine", 12, 8)
        segment("Damian_Overshirt_Panel_L", (-0.11, -0.19, 1.51), (-0.055, -0.20, 1.12),
                0.025, jacket, arm, "spine", 0.012)
        segment("Damian_Overshirt_Panel_R", (0.11, -0.19, 1.51), (0.055, -0.20, 1.12),
                0.025, jacket, arm, "spine", 0.012)
        ellipsoid("Damian_Necklace_Pendant", (0.0, -0.218, 1.20), (0.025, 0.012, 0.045),
                  trim, arm, "spine")
    else:
        for button_index in range(4):
            z_button = 1.46 - button_index * 0.082
            ellipsoid(name + "_Shirt_Button_" + str(button_index), (0.0, -0.207, z_button),
                      (0.009, 0.008, 0.009), trim, arm, "spine", 12, 8)
        ellipsoid(name + "_Chest_Pocket", (0.14, -0.19, 1.39), (0.075, 0.022, 0.08),
                  jacket, arm, "spine")
        if name == "Ayan":
            segment("Ayan_Reflective_Band_L", (-0.22, -0.19, 1.36), (-0.08, -0.20, 1.36),
                    0.025, trim, arm, "spine", 0.018)
            segment("Ayan_Reflective_Band_R", (0.08, -0.20, 1.36), (0.22, -0.19, 1.36),
                    0.025, trim, arm, "spine", 0.018)
            ellipsoid("Ayan_Uniform_Badge", (0.14, -0.22, 1.48), (0.045, 0.012, 0.05),
                      trim, arm, "spine")
    segment("Jacket_Lapel_L", (-0.14, -0.18, 1.53), (0.0, -0.205, 1.31), 0.024, jacket, arm, "spine", 0.018)
    segment("Jacket_Lapel_R", (0.14, -0.18, 1.53), (0.0, -0.205, 1.31), 0.024, jacket, arm, "spine", 0.018)
    segment("Jacket_Centre_Zip", (0.0, -0.205, 1.28), (0.0, -0.205, 1.08), 0.006, trim, arm, "spine", 0.006)
    ellipsoid("Pants_Belt", (0, -0.12, 1.005), (0.20, 0.035, 0.045), dark, arm, "root")
    ellipsoid("Pants_Belt_Buckle", (0, -0.157, 1.005), (0.038, 0.014, 0.035), trim, arm, "root")
    for side, sign in (("L", -1), ("R", 1)):
        ellipsoid("Jacket_Shoulder_" + side, (sign * config["shoulders"] * 0.44, 0, 1.50),
                  (0.13, 0.15, 0.14), jacket, arm, "spine")
        ellipsoid("Jacket_Chest_Pocket_" + side, (sign * 0.15, -0.171, 1.40),
                  (0.075, 0.022, 0.075), jacket, arm, "spine")
        segment("Jacket_Pocket_Flap_" + side, (sign * 0.15 - 0.06, -0.192, 1.45),
                (sign * 0.15 + 0.06, -0.192, 1.45), 0.012, trim, arm, "spine", 0.012)
        segment("Pants_Thigh_" + side, (sign * 0.13, 0, 0.98), (sign * 0.14, 0, 0.53),
                0.13 if index == 0 else 0.115, pants, arm, "thigh." + side, 0.13)
        segment("Pants_Shin_" + side, (sign * 0.14, 0, 0.53), (sign * 0.14, -0.015, 0.14),
                0.095, pants, arm, "shin." + side, 0.10)
        ellipsoid("Shoes_Boot_" + side, (sign * 0.14, -0.095, 0.085), (0.12, 0.235, 0.085),
                  shoes, arm, "foot." + side)
        ellipsoid("Shoes_Sole_" + side, (sign * 0.14, -0.09, 0.025), (0.125, 0.245, 0.025),
                  dark, arm, "foot." + side)
        for lace_index in range(3):
            segment("Shoes_Lace_" + side + "_" + str(lace_index),
                    (sign * 0.14 - 0.045, -0.23, 0.105 + lace_index * 0.018),
                    (sign * 0.14 + 0.045, -0.23, 0.105 + lace_index * 0.018),
                    0.007, trim, arm, "foot." + side, 0.007)

        shoulder = (sign * config["shoulders"] * 0.48, 0, 1.49)
        elbow = (sign * (config["shoulders"] * 0.64), -0.008, 1.18)
        wrist = (sign * (config["shoulders"] * 0.67), -0.02, 0.91)
        segment("Jacket_Upper_Sleeve_" + side, shoulder, elbow, 0.105, jacket, arm, "upper_arm." + side, 0.11)
        segment("Jacket_Forearm_" + side, elbow, wrist, 0.085, jacket, arm, "forearm." + side, 0.09)
        ellipsoid("Hand_Palm_" + side, (wrist[0], -0.035, 0.84), (0.075, 0.045, 0.09),
                  skin, arm, "hand." + side)
        for finger_index, digit in enumerate(("index", "middle", "ring", "pinky")):
            fx = wrist[0] + sign * (finger_index - 1.5) * 0.035
            mid = (fx + sign * 0.004, -0.053, 0.792)
            tip = (fx + sign * 0.008, -0.060, 0.755)
            segment("Hand_Finger_" + side + "_" + digit + "_Proximal",
                    (fx, -0.045, 0.82), mid, 0.015, skin, arm,
                    "finger." + digit + ".01." + side, 0.015)
            segment("Hand_Finger_" + side + "_" + digit + "_Distal",
                    mid, tip, 0.012, skin, arm,
                    "finger." + digit + ".02." + side, 0.012)
            ellipsoid("Hand_Fingernail_" + side + "_" + digit,
                      (tip[0], -0.073, tip[2] + 0.010), (0.010, 0.004, 0.016),
                      skin, arm, "finger." + digit + ".02." + side, 12, 8)
        thumb_mid = (sign * 0.325, -0.052, 0.825)
        thumb_tip = (sign * 0.315, -0.062, 0.785)
        segment("Hand_Thumb_" + side + "_Proximal", (sign * 0.355, -0.04, 0.86),
                thumb_mid, 0.020, skin, arm, "finger.thumb.01." + side, 0.020)
        segment("Hand_Thumb_" + side + "_Distal", thumb_mid, thumb_tip,
                0.016, skin, arm, "finger.thumb.02." + side, 0.016)

    # Neck and sculpted head.
    ellipsoid("Body_Neck", (0, 0, 1.63), (0.085, 0.085, 0.13), skin, arm, "neck")
    head_width = config["head_width"]
    ellipsoid("Head_Skull", (0, 0, 1.79), (head_width, 0.135, 0.19), skin, arm, "head", 32, 20)
    ellipsoid("Face_Jaw", (0, -0.015, 1.69), (head_width * 0.82, 0.12, 0.095), skin, arm, "jaw")
    for side, sign in (("L", -1), ("R", 1)):
        ellipsoid("Face_Cheek_" + side, (sign * head_width * 0.62, -0.092, 1.735),
                  (0.065, 0.06, 0.065), skin, arm, "head")
        ellipsoid("Face_Ear_" + side, (sign * head_width * 0.98, 0, 1.78),
                  (0.035, 0.055, 0.065), skin, arm, "head")
        ellipsoid("Face_Eye_White_" + side, (sign * 0.052, -0.124, 1.805),
                  (0.028, 0.018, 0.021), eye_white, arm, "eye." + side)
        ellipsoid("Face_Iris_" + side, (sign * 0.052, -0.142, 1.805),
                  (0.014, 0.009, 0.015), iris, arm, "eye." + side)
        ellipsoid("Face_Pupil_" + side, (sign * 0.052, -0.149, 1.805),
                  (0.007, 0.005, 0.009), dark, arm, "eye." + side)
        ellipsoid("Face_Ear_Concha_" + side, (sign * head_width * 1.02, -0.043, 1.78),
                  (0.014, 0.018, 0.030), beard, arm, "head", 16, 10)
        ellipsoid("Face_Nostril_" + side, (sign * 0.020, -0.193, 1.742),
                  (0.010, 0.006, 0.008), dark, arm, "head", 12, 8)
        segment("Face_Eyebrow_" + side, (sign * 0.105, -0.125, 1.845),
                (sign * 0.018, -0.135, 1.85), 0.018, hair, arm, "head", 0.014)
    ellipsoid("Face_Nose_Bridge", (0, -0.145, 1.765), (0.026, 0.04, 0.052), skin, arm, "head")
    ellipsoid("Face_Nose_Tip", (0, -0.174, 1.744), (0.033, 0.028, 0.022), skin, arm, "head")
    mouth_mesh = ellipsoid("Face_Mouth_Cavity", (0, -0.151, 1.704), (0.047, 0.010, 0.016), dark, arm, "jaw", 20, 12)
    add_face_blend_shapes(mouth_mesh)
    ellipsoid("Face_Upper_Lip", (0, -0.158, 1.713), (0.045, 0.012, 0.010), skin, arm, "jaw")
    ellipsoid("Face_Lower_Lip", (0, -0.156, 1.692), (0.043, 0.013, 0.012), skin, arm, "jaw")
    ellipsoid("Face_Upper_Teeth", (0, -0.164, 1.704), (0.031, 0.005, 0.006), eye_white, arm, "jaw", 20, 10)
    if index in (0, 2):
        ellipsoid("Face_Beard_Jaw", (0, -0.095, 1.675), (head_width * 0.77, 0.065, 0.06),
                  beard, arm, "head")
        ellipsoid("Face_Moustache", (0, -0.145, 1.712), (0.065, 0.025, 0.022),
                  beard, arm, "head")

    # Original hair silhouettes and small character-specific styling.
    ellipsoid("Hair_Cap", (0, 0.018, 1.925), (head_width * 1.02, 0.145, 0.065 if index != 2 else 0.09),
              hair, arm, "head")
    if index == 0:
        # Marcus: short dark hair brushed backward with a defined raised front.
        ellipsoid("Hair_Front_Quiff", (0, -0.065, 1.948), (0.13, 0.075, 0.060), hair, arm, "head")
        ellipsoid("Hair_Swept_Back", (0, 0.085, 1.925), (0.145, 0.10, 0.055), hair, arm, "head")
        for sign in (-1, 1):
            ellipsoid("Hair_Side_Taper_" + str(sign), (sign * 0.13, -0.005, 1.79),
                      (0.027, 0.055, 0.105), hair, arm, "head")
    elif index == 1:
        # Felix: dense wavy curls over the crown and temple line.
        for tuft in range(9):
            angle = (2.0 * math.pi * tuft) / 9.0
            ellipsoid("Hair_Curl_" + str(tuft),
                      (math.sin(angle) * 0.115, math.cos(angle) * 0.055, 1.955 + (tuft % 3) * 0.012),
                      (0.048, 0.052, 0.048), hair, arm, "head", 16, 10)
        ellipsoid("Hair_Felix_Front_Wave", (0, -0.075, 1.95), (0.12, 0.075, 0.055), hair, arm, "head")
    elif index == 2:
        # Damian's longer swept-back hair frames the sides of his face and nape.
        for sign in (-1, 1):
            ellipsoid("Hair_Long_Side_Lock_" + str(sign), (sign * 0.145, 0.025, 1.79),
                      (0.040, 0.075, 0.19), hair, arm, "head")
            ellipsoid("Hair_Front_Swept_Lock_" + str(sign), (sign * 0.095, -0.065, 1.91),
                      (0.055, 0.075, 0.11), hair, arm, "head")
        ellipsoid("Hair_Rear_Length", (0, 0.105, 1.79), (0.15, 0.11, 0.20), hair, arm, "head")
        ellipsoid("Hair_Rear_Lower_Lock", (0, 0.09, 1.67), (0.13, 0.075, 0.10), hair, arm, "head")
    elif index in (3, 5, 7, 9):
        # Male NPCs: distinct cropped, side-parted or capped silhouettes.
        ellipsoid("NPC_Short_Hair_Cap", (0, 0.018, 1.94), (head_width * 1.02, 0.145, 0.055), hair, arm, "head")
        ellipsoid("NPC_Hair_Front_Line", (0, -0.085, 1.91), (head_width * 0.90, 0.06, 0.04), hair, arm, "head")
        for sign in (-1, 1):
            ellipsoid("NPC_Hair_Taper_" + str(sign), (sign * 0.13, -0.005, 1.79),
                      (0.025, 0.052, 0.095), hair, arm, "head")
        if index == 9:
            ellipsoid("Ayan_Uniform_Cap", (0, 0.01, 1.985), (0.16, 0.16, 0.045), jacket, arm, "head")
    else:
        # Female NPCs: longer tied-back or shoulder-length hair silhouettes.
        ellipsoid("NPC_Long_Hair_Crown", (0, 0.045, 1.93), (head_width * 1.05, 0.15, 0.075), hair, arm, "head")
        for sign in (-1, 1):
            ellipsoid("NPC_Long_Hair_Lock_" + str(sign), (sign * 0.14, 0.035, 1.77),
                      (0.045, 0.075, 0.22), hair, arm, "head")
        ellipsoid("NPC_Long_Hair_Back", (0, 0.11, 1.77), (0.15, 0.11, 0.22), hair, arm, "head")
        if index in (6, 8, 10):
            ellipsoid("NPC_Hair_Bun", (0, 0.17, 1.88), (0.095, 0.10, 0.10), hair, arm, "head")

    # Distinctive small accessories; no real-world logos or copied character assets.
    if index == 0:
        ellipsoid("Marcus_Watch", (-0.30, -0.02, 0.96), (0.045, 0.05, 0.035), trim, arm, "root")
    elif index == 1:
        ellipsoid("Felix_Wrist_Band", (0.30, -0.025, 0.94), (0.045, 0.045, 0.035), dark, arm, "root")
    elif index == 2:
        ellipsoid("Damian_Cuff_Patch", (-0.34, -0.02, 1.03), (0.05, 0.045, 0.045), trim, arm, "spine")
    else:
        ellipsoid(name + "_Wrist_Accessory", (0.30, -0.025, 0.94), (0.045, 0.045, 0.035), trim, arm, "root")

    add_character_animations(arm, name)
    arm["character_name"] = name
    arm["asset_version"] = "1.1"
    bpy.context.scene.frame_set(1)
    bpy.ops.object.select_all(action="DESELECT")
    arm.select_set(True)
    bpy.context.view_layer.objects.active = arm
    output = os.path.join(OUT_DIR, name + "_Original.glb")
    bpy.ops.export_scene.gltf(
        filepath=output,
        export_format="GLB",
        export_animations=True,
        export_nla_strips=True,
        export_skins=True,
        export_apply=True,
        export_yup=True,
        export_materials="EXPORT",
        export_cameras=False,
        export_lights=False,
    )
    if not os.path.isfile(output) or os.path.getsize(output) < 10000:
        raise RuntimeError("Character GLB export failed or produced an unexpectedly small file: " + output)
    print("EXPORTED_CHARACTER", name, os.path.getsize(output), output)

CHARACTERS = [
    {
        "name": "Marcus", "height_m": 1.854,
        "skin": (0.66, 0.46, 0.34), "hair": (0.025, 0.018, 0.014),
        "jacket": (0.018, 0.022, 0.028), "shirt": (0.018, 0.022, 0.028),
        "pants": (0.055, 0.06, 0.07), "shoes": (0.035, 0.035, 0.04),
        "iris": (0.20, 0.11, 0.06), "beard": (0.08, 0.055, 0.04),
        "trim": (0.48, 0.40, 0.24), "shoulders": 0.72, "head_width": 0.15,
    },
    {
        "name": "Felix", "height_m": 1.803,
        "skin": (0.70, 0.53, 0.42), "hair": (0.012, 0.01, 0.009),
        "jacket": (0.72, 0.73, 0.70), "shirt": (0.018, 0.020, 0.022),
        "pants": (0.035, 0.045, 0.065), "shoes": (0.08, 0.09, 0.11),
        "iris": (0.10, 0.16, 0.12), "beard": (0.05, 0.035, 0.025),
        "trim": (0.50, 0.55, 0.58), "shoulders": 0.64, "head_width": 0.135,
    },
    {
        "name": "Damian", "height_m": 1.778,
        "skin": (0.63, 0.43, 0.32), "hair": (0.045, 0.032, 0.022),
        "jacket": (0.13, 0.16, 0.10), "shirt": (0.25, 0.26, 0.23),
        "pants": (0.075, 0.08, 0.07), "shoes": (0.06, 0.055, 0.045),
        "iris": (0.28, 0.19, 0.10), "beard": (0.12, 0.08, 0.05),
        "trim": (0.32, 0.30, 0.22), "shoulders": 0.65, "head_width": 0.14,
    },
    {
        "name": "Rafi",
        "skin": (0.53, 0.34, 0.24), "hair": (0.018, 0.012, 0.009),
        "jacket": (0.16, 0.38, 0.68), "shirt": (0.16, 0.25, 0.32),
        "pants": (0.12, 0.14, 0.18), "shoes": (0.035, 0.035, 0.04),
        "iris": (0.18, 0.10, 0.055), "beard": (0.07, 0.045, 0.03),
        "trim": (0.62, 0.52, 0.28), "shoulders": 0.66, "head_width": 0.14,
    },
    {
        "name": "Nila",
        "skin": (0.70, 0.52, 0.40), "hair": (0.025, 0.016, 0.012),
        "jacket": (0.62, 0.25, 0.16), "shirt": (0.28, 0.12, 0.12),
        "pants": (0.18, 0.19, 0.22), "shoes": (0.10, 0.08, 0.07),
        "iris": (0.12, 0.08, 0.045), "beard": (0.06, 0.04, 0.03),
        "trim": (0.76, 0.56, 0.35), "shoulders": 0.60, "head_width": 0.13,
    },
    {
        "name": "Imran",
        "skin": (0.58, 0.39, 0.28), "hair": (0.022, 0.015, 0.010),
        "jacket": (0.18, 0.48, 0.32), "shirt": (0.12, 0.25, 0.18),
        "pants": (0.14, 0.16, 0.19), "shoes": (0.045, 0.04, 0.035),
        "iris": (0.20, 0.11, 0.06), "beard": (0.09, 0.06, 0.04),
        "trim": (0.55, 0.52, 0.32), "shoulders": 0.68, "head_width": 0.145,
    },
    {
        "name": "Sadia",
        "skin": (0.72, 0.55, 0.42), "hair": (0.035, 0.022, 0.014),
        "jacket": (0.58, 0.48, 0.20), "shirt": (0.32, 0.24, 0.10),
        "pants": (0.15, 0.17, 0.20), "shoes": (0.08, 0.065, 0.05),
        "iris": (0.15, 0.09, 0.05), "beard": (0.07, 0.04, 0.03),
        "trim": (0.82, 0.70, 0.38), "shoulders": 0.59, "head_width": 0.132,
    },
    {
        "name": "Kamal",
        "skin": (0.48, 0.30, 0.22), "hair": (0.015, 0.012, 0.01),
        "jacket": (0.48, 0.24, 0.50), "shirt": (0.25, 0.12, 0.26),
        "pants": (0.13, 0.15, 0.18), "shoes": (0.035, 0.035, 0.04),
        "iris": (0.18, 0.10, 0.05), "beard": (0.08, 0.05, 0.03),
        "trim": (0.65, 0.48, 0.68), "shoulders": 0.69, "head_width": 0.15,
    },
    {
        "name": "Tania",
        "skin": (0.68, 0.48, 0.36), "hair": (0.025, 0.016, 0.012),
        "jacket": (0.20, 0.46, 0.54), "shirt": (0.10, 0.24, 0.28),
        "pants": (0.16, 0.16, 0.17), "shoes": (0.06, 0.055, 0.05),
        "iris": (0.18, 0.10, 0.06), "beard": (0.06, 0.04, 0.03),
        "trim": (0.58, 0.74, 0.76), "shoulders": 0.60, "head_width": 0.13,
    },
    {
        "name": "Ayan",
        "skin": (0.59, 0.40, 0.29), "hair": (0.018, 0.013, 0.01),
        "jacket": (0.12, 0.42, 0.72), "shirt": (0.12, 0.25, 0.42),
        "pants": (0.12, 0.14, 0.18), "shoes": (0.035, 0.035, 0.04),
        "iris": (0.18, 0.10, 0.055), "beard": (0.07, 0.045, 0.03),
        "trim": (0.92, 0.78, 0.20), "shoulders": 0.67, "head_width": 0.14,
    },
    {
        "name": "Mira",
        "skin": (0.73, 0.56, 0.45), "hair": (0.035, 0.022, 0.016),
        "jacket": (0.72, 0.30, 0.42), "shirt": (0.32, 0.12, 0.20),
        "pants": (0.16, 0.16, 0.20), "shoes": (0.07, 0.055, 0.06),
        "iris": (0.14, 0.08, 0.045), "beard": (0.06, 0.04, 0.03),
        "trim": (0.86, 0.62, 0.70), "shoulders": 0.58, "head_width": 0.13,
    },
]

for character_index, character in enumerate(CHARACTERS):
    build_character(character_index, character)

print("ALL_CHARACTER_GLB_EXPORTS_COMPLETED")
