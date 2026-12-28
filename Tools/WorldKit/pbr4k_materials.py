"""Shared 4K detail-map layering for generated GLB materials."""
import os
import bpy

_IMAGES = None

def apply_4k_pbr(material):
    global _IMAGES
    if _IMAGES is None:
        root = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
        folder = os.path.join(root, "Assets", "PBR4K")
        names = ("DHV_4K_AlbedoDetail.png", "DHV_4K_Roughness.png", "DHV_4K_Normal.png")
        images = []
        for filename in names:
            path = os.path.join(folder, filename)
            if not os.path.isfile(path):
                raise RuntimeError("Required 4K PBR map missing: " + path)
            image = bpy.data.images.load(path, check_existing=True)
            image.pack()
            images.append(image)
        images[1].colorspace_settings.name = "Non-Color"
        images[2].colorspace_settings.name = "Non-Color"
        _IMAGES = tuple(images)
    nodes, links = material.node_tree.nodes, material.node_tree.links
    if any("4K albedo detail" in node.name for node in nodes):
        return material
    p = nodes.get("Principled BSDF")
    if p is None:
        return
    albedo_image, rough_image, normal_image = _IMAGES
    tex = nodes.new("ShaderNodeTexImage")
    tex.name = material.name + " 4K albedo detail"
    tex.label = "4096px albedo detail"
    tex.image = albedo_image
    tex.extension = "REPEAT"
    base = p.inputs["Base Color"]
    color_mix = nodes.new("ShaderNodeMixRGB")
    color_mix.blend_type = "MULTIPLY"
    color_mix.inputs["Fac"].default_value = 0.14
    if base.is_linked:
        source = base.links[0].from_socket
        links.new(source, color_mix.inputs["Color1"])
    else:
        color_mix.inputs["Color1"].default_value = base.default_value
    links.new(tex.outputs["Color"], color_mix.inputs["Color2"])
    links.new(color_mix.outputs["Color"], base)
    rough_tex = nodes.new("ShaderNodeTexImage")
    rough_tex.name = material.name + " 4K roughness detail"
    rough_tex.label = "4096px roughness response"
    rough_tex.image = rough_image
    rough_tex.extension = "REPEAT"
    rough_input = p.inputs["Roughness"]
    rough_mix = nodes.new("ShaderNodeMixRGB")
    rough_mix.blend_type = "MULTIPLY"
    rough_mix.inputs["Fac"].default_value = 0.12
    if rough_input.is_linked:
        links.new(rough_input.links[0].from_socket, rough_mix.inputs["Color1"])
    else:
        value = float(rough_input.default_value)
        rough_mix.inputs["Color1"].default_value = (value, value, value, 1.0)
    links.new(rough_tex.outputs["Color"], rough_mix.inputs["Color2"])
    links.new(rough_mix.outputs["Color"], rough_input)
    normal_tex = nodes.new("ShaderNodeTexImage")
    normal_tex.name = material.name + " 4K normal detail"
    normal_tex.label = "4096px tangent-space normal detail"
    normal_tex.image = normal_image
    normal_tex.extension = "REPEAT"
    normal_map = nodes.new("ShaderNodeNormalMap")
    normal_map.inputs["Strength"].default_value = 0.18
    links.new(normal_tex.outputs["Color"], normal_map.inputs["Color"])
    normal_input = p.inputs["Normal"]
    if normal_input.is_linked:
        previous = normal_input.links[0].from_socket
        bump = nodes.new("ShaderNodeBump")
        bump.inputs["Strength"].default_value = 0.08
        bump.inputs["Distance"].default_value = 0.008
        links.new(previous, bump.inputs["Normal"])
        links.new(normal_tex.outputs["Color"], bump.inputs["Height"])
        links.new(bump.outputs["Normal"], normal_input)
    else:
        links.new(normal_map.outputs["Normal"], normal_input)
    return material
