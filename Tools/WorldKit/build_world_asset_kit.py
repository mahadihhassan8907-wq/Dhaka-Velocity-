import bpy, math, os
from mathutils import Vector

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "Assets", "WorldKit")
os.makedirs(OUT, exist_ok=True)

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)

def mat(name, color, metallic=0.0, rough=.42, emission=None):
    m = bpy.data.materials.new(name)
    m.diffuse_color = (*color, 1)
    m.use_nodes = True
    p = m.node_tree.nodes.get("Principled BSDF")
    p.inputs["Base Color"].default_value = (*color, 1)
    p.inputs["Metallic"].default_value = metallic
    p.inputs["Roughness"].default_value = rough
    if emission:
        p.inputs["Emission Color"].default_value = (*emission, 1)
        p.inputs["Emission Strength"].default_value = 1.4
    return m

def cube(name, loc, size, material, bevel=.06):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc)
    o = bpy.context.object
    o.name = name
    o.dimensions = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if bevel:
        b = o.modifiers.new("Soft manufactured edges", "BEVEL")
        b.width = min(bevel, min(size) * .42)
        b.segments = 3
        o.modifiers.new("Weighted corner normals", "WEIGHTED_NORMAL")
    o.data.materials.append(material)
    return o

def sphere(name, loc, scale, material, segments=24, rings=16):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segments, ring_count=rings, location=loc)
    o = bpy.context.object
    o.name = name
    o.scale = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    o.data.materials.append(material)
    for p in o.data.polygons: p.use_smooth = True
    return o

def cylinder(name, loc, radius, depth, material, rotation=(0,0,0), vertices=24):
    bpy.ops.mesh.primitive_cylinder_add(vertices=vertices, radius=radius, depth=depth, location=loc, rotation=rotation)
    o = bpy.context.object
    o.name = name
    o.data.materials.append(material)
    b = o.modifiers.new("Edge chamfer", "BEVEL")
    b.width = min(.025, radius*.12)
    b.segments = 2
    o.modifiers.new("Weighted normals", "WEIGHTED_NORMAL")
    return o

def export(name):
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"),
        export_format="GLB", use_selection=True, export_apply=True)
    print("GENERATED_WORLD_ASSET", name)

def vehicle(name, kind, paint_color, dims):
    reset()
    w, h, length = dims
    paint = mat("Automotive enamel", paint_color, .62, .24)
    glass = mat("Smoked laminated glass", (.025,.075,.095), .18, .2)
    trim = mat("Graphite polymer", (.025,.032,.04), .28, .32)
    chrome = mat("Brushed alloy", (.55,.62,.68), .82, .22)
    lamp = mat("LED headlight", (.55,.72,.92), .15, .2, (.28,.48,.8))
    tail = mat("LED tail lamp", (.55,.018,.012), .12, .22, (.8,.008,.004))
    rubber = mat("Rubber", (.012,.016,.019), 0, .8)
    # Body is a rounded, layered shell with a low bumper and sculpted shoulders.
    body_y = 0.0 if kind != "bus" else 1.85
    cube(name+"_lower_body", (0,body_y,0), (w,h,length), paint, .16 if kind!="bus" else .12)
    cube(name+"_shoulder_line", (0,body_y+h*.24,0), (w*.985,h*.22,length*.91), paint, .12)
    cube(name+"_front_bumper", (0,body_y-h*.34,-length*.49), (w*.98,.16,.16), trim, .055)
    cube(name+"_rear_bumper", (0,body_y-h*.34,length*.49), (w*.98,.16,.16), trim, .055)
    if kind == "bus":
        cabin_h = h*.50
        cabin_y = body_y+h*.39
        cube(name+"_passenger_cabin",(0,cabin_y,0),(w*.94,cabin_h,length*.92),paint,.12)
        for side in (-1,1):
            for n in range(6):
                z=-length*.39+n*length*.155
                cube(name+"_passenger_window",(side*w*.475,cabin_y+.02,z),(.045,cabin_h*.58,length*.12),glass,.025)
                cube(name+"_window_mullion",(side*w*.50,cabin_y+.02,z+length*.065),(.045,cabin_h*.64,.035),chrome,.01)
        cube(name+"_windscreen",(0,cabin_y,-length*.466),(w*.70,cabin_h*.62,.05),glass,.03)
        cube(name+"_destination_display",(0,cabin_y+cabin_h*.42,-length*.49),(w*.42,.20,.06),trim,.025)
        cube(name+"_roof_panel",(0,cabin_y+cabin_h*.52,0),(w*.86,.08,length*.82),trim,.05)
        wheel_z=[-length*.34,0,length*.34]
    elif kind == "rickshaw":
        # Open-sided three-wheeler with a driver canopy and passenger bench.
        cube(name+"_front_cowl",(0,body_y+h*.36,-length*.34),(w*.62,h*.34,length*.30),paint,.13)
        cube(name+"_passenger_floor",(0,body_y+h*.08,length*.17),(w*.92,.12,length*.55),trim,.035)
        for side in (-1,1):
            cylinder(name+"_canopy_support",(side*w*.42,body_y+h*.88,length*.14),.035,h*.85,chrome)
        cube(name+"_fabric_canopy",(0,body_y+h*1.28,length*.12),(w*1.02,.12,length*.62),paint,.09)
        cube(name+"_front_windscreen",(0,body_y+h*.70,-length*.35),(w*.58,h*.40,.035),glass,.02)
        cube(name+"_passenger_back",(0,body_y+h*.40,length*.35),(w*.82,h*.38,.10),trim,.04)
        wheel_z=[-length*.39,length*.34]
    else:
        cabin_len=length*.53 if kind=="pickup" else length*.57
        cabin_y = {"suv": .66, "microbus": .90, "mpv": .68, "pickup": .72}.get(kind, .50)
        cabin_h = {"suv": .70, "microbus": .88, "mpv": .76, "pickup": .78}.get(kind, .48)
        cabin_z=-length*.03
        cube(name+"_cabin",(0,cabin_y,cabin_z),(w*.78,cabin_h,cabin_len),paint,.16)
        cube(name+"_roof",(0,cabin_y+cabin_h*.52,cabin_z),(w*.70,.07,cabin_len*.83),paint,.07)
        # Front/rear windscreens and side windows are separate glass geometry.
        cube(name+"_windscreen",(0,cabin_y+.02,cabin_z-cabin_len*.49),(w*.65,cabin_h*.62,.045),glass,.04)
        cube(name+"_rear_glass",(0,cabin_y+.02,cabin_z+cabin_len*.49),(w*.62,cabin_h*.56,.04),glass,.035)
        for side in (-1,1):
            cube(name+"_front_side_glass",(side*w*.395,cabin_y,cabin_z-cabin_len*.23),(.04,cabin_h*.62,cabin_len*.40),glass,.025)
            cube(name+"_rear_side_glass",(side*w*.395,cabin_y,cabin_z+cabin_len*.27),(.04,cabin_h*.58,cabin_len*.34),glass,.025)
            cube(name+"_side_mirror",(side*w*.52,cabin_y-.06,-length*.30),(.12,.10,.18),trim,.035)
        if kind=="suv":
            for side in (-1,1):
                cube(name+"_roof_rail",(side*w*.31,cabin_y+cabin_h*.60,cabin_z),(.045,.045,cabin_len*.85),chrome,.018)
        if kind=="pickup":
            cube(name+"_cargo_bed",(0,body_y+h*.22,length*.34),(w*.83,.12,length*.27),trim,.04)
            for side in (-1,1):
                cube(name+"_bed_rail",(side*w*.43,body_y+h*.30,length*.34),(.09,h*.40,length*.30),paint,.035)
        wheel_z=[-length*.34,length*.34]
    # Front fascia, lighting and side protection.
    cube(name+"_front_grille",(0,body_y-h*.02,-length*.505),(w*.34,h*.20,.035),trim,.035)
    for side in (-1,1):
        cube(name+"_headlamp",(side*w*.34,body_y+h*.12,-length*.505),(w*.19,h*.13,.045),lamp,.035)
        cube(name+"_tail_lamp",(side*w*.36,body_y+h*.10,length*.505),(w*.16,h*.20,.05),tail,.03)
        cube(name+"_lower_side_sill",(side*w*.48,body_y-h*.26,0),(.08,.12,length*.72),trim,.035)
    # Wheel mesh is intentionally omitted: Godot's animated wheel pivots stay authoritative.
    if kind=="rickshaw":
        cube(name+"_front_fender",(0,body_y-h*.14,-length*.35),(w*.55,.10,.35),paint,.06)
    export(name)

def tree():
    reset()
    bark=mat("Warm textured bark",(.19,.105,.055),0,.9)
    leaf1=mat("Deep tropical foliage",(.035,.20,.075),0,.88)
    leaf2=mat("Sunlit foliage",(.10,.31,.11),0,.82)
    cylinder("Tree_trunk",(0,2.0,0),.22,4.0,bark,vertices=16)
    for x,y,z,s in [(0,4.0,0,1.25),(-.65,4.1,.12,.9),(.68,4.15,-.08,.95),(0,4.85,.2,.86),(.12,3.85,.68,.75)]:
        sphere("Dense_leaf_cluster",(x,y,z),(s,s*.82,s),leaf1,20,12)
    for x,y,z,s in [(-.36,4.65,-.32,.46),(.42,4.52,.32,.50),(0,5.15,-.12,.42)]:
        sphere("Sunlit_leaf_cluster",(x,y,z),(s,s*.78,s),leaf2,18,10)
    export("Dhaka_Tropical_Tree")

def street_kiosk():
    reset()
    frame=mat("Painted steel",(.07,.16,.19),.65,.32)
    body=mat("Kiosk enamel",(.06,.34,.32),.22,.42)
    glass=mat("Shop glass",(.08,.22,.24),.12,.2)
    roof=mat("Corrugated roof",(.16,.20,.21),.5,.5)
    sign=mat("Warm sign panel",(.92,.52,.12),.12,.38)
    cube("Kiosk_base",(0,.65,0),(2.6,1.3,1.8),body,.12)
    cube("Kiosk_counter",(0,1.20,-.94),(2.55,.12,.10),frame,.03)
    cube("Kiosk_front_opening",(0,1.48,-.915),(2.12,.62,.035),glass,.025)
    cube("Kiosk_roof",(0,1.48,0),(2.9,.14,2.05),roof,.07)
    cube("Kiosk_sign",(0,2.0,-.98),(2.25,.38,.10),sign,.04)
    for x in (-1.22,1.22):
        cube("Kiosk_corner_post",(x,1.0,-.92),(.09,1.75,.09),frame,.025)
    export("Dhaka_Street_Kiosk")

vehicle("Traffic_Sedan","sedan",(.055,.20,.43),(1.65,.62,3.0))
vehicle("Traffic_SUV","suv",(.13,.34,.19),(1.78,.76,3.35))
vehicle("Traffic_Microbus","microbus",(.76,.76,.69),(1.82,1.02,4.35))
vehicle("Traffic_CNG","rickshaw",(.05,.40,.24),(1.42,.56,1.95))
vehicle("Traffic_Pickup","pickup",(.68,.56,.35),(1.72,.82,3.85))
vehicle("Traffic_MPV","mpv",(.15,.31,.48),(1.82,.62,3.85))
vehicle("City_Bus","bus",(.08,.34,.52),(3.0,2.7,9.6))
tree()
street_kiosk()
print("WORLD_ASSET_KIT_COMPLETE", len([f for f in os.listdir(OUT) if f.endswith(".glb")]))
