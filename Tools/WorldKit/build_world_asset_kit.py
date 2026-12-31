import bpy, math, os, random, zlib
from mathutils import Vector

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "Assets", "WorldKit")
ALBEDO_RESOLUTION = 256
NORMAL_RESOLUTION = 128
os.makedirs(OUT, exist_ok=True)

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)

def _micro_albedo(name, color):
    # Tiny deterministic, tileable-in-use albedo grain.  The low amplitude
    # avoids noisy distance shimmer while giving large surfaces real texture.
    seed = zlib.crc32(name.encode("utf-8"))
    rng = random.Random(seed)
    image = bpy.data.images.new(name + "_AlbedoMicro", width=ALBEDO_RESOLUTION, height=ALBEDO_RESOLUTION, alpha=False, float_buffer=False)
    pixels = []
    for _y in range(ALBEDO_RESOLUTION):
        for _x in range(ALBEDO_RESOLUTION):
            grain = rng.uniform(0.965, 1.035)
            pixels.extend((max(0.0, min(1.0, channel * grain)) for channel in color))
            pixels.append(1.0)
    image.pixels[:] = pixels
    image.pack()
    return image


def _micro_normal(name):
    # A subtle, seamless tangent-space normal texture for rough materials.
    image = bpy.data.images.new(name + "_NormalMicro", width=NORMAL_RESOLUTION, height=NORMAL_RESOLUTION, alpha=False, float_buffer=False)
    pixels = []
    for y in range(NORMAL_RESOLUTION):
        for x in range(NORMAL_RESOLUTION):
            u = (2.0 * math.pi * x) / NORMAL_RESOLUTION
            v = (2.0 * math.pi * y) / NORMAL_RESOLUTION
            nx = -0.018 * math.cos(5.0 * u) * math.sin(4.0 * v)
            ny = 0.018 * math.sin(5.0 * u) * math.cos(4.0 * v)
            length = math.sqrt(nx * nx + ny * ny + 1.0)
            pixels.extend((0.5 + nx / length * 0.5, 0.5 + ny / length * 0.5, 0.5 + 1.0 / length * 0.5, 1.0))
    image.pixels[:] = pixels
    image.colorspace_settings.name = "Non-Color"
    image.pack()
    return image


def mat(name, color, metallic=0.0, rough=.42, emission=None):
    m = bpy.data.materials.new(name)
    m.diffuse_color = (*color, 1)
    m.use_nodes = True
    nodes = m.node_tree.nodes
    links = m.node_tree.links
    p = nodes.get("Principled BSDF")
    p.inputs["Metallic"].default_value = metallic
    p.inputs["Roughness"].default_value = rough

    albedo = nodes.new("ShaderNodeTexImage")
    albedo.name = name + " embedded micro-albedo"
    albedo.label = "Embedded 256px surface grain"
    albedo.image = _micro_albedo(name, color)
    albedo.interpolation = "Linear"
    albedo.extension = "REPEAT"
    links.new(albedo.outputs["Color"], p.inputs["Base Color"])

    if rough >= 0.55 and emission is None:
        normal_tex = nodes.new("ShaderNodeTexImage")
        normal_tex.name = name + " embedded micro-normal"
        normal_tex.label = "Subtle rough-surface normal detail"
        normal_tex.image = _micro_normal(name)
        normal_tex.interpolation = "Linear"
        normal_tex.extension = "REPEAT"
        normal_map = nodes.new("ShaderNodeNormalMap")
        normal_map.inputs["Strength"].default_value = 0.32
        links.new(normal_tex.outputs["Color"], normal_map.inputs["Color"])
        links.new(normal_map.outputs["Normal"], p.inputs["Normal"])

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
    # Apply bevel/normal modifiers, then merge geometry by material to keep each
    # mobile asset to a handful of draw calls instead of hundreds of tiny objects.
    bpy.ops.object.select_all(action="DESELECT")
    mesh_objects = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    for obj in mesh_objects:
        obj.select_set(True)
    if mesh_objects:
        bpy.context.view_layer.objects.active = mesh_objects[0]
        bpy.ops.object.convert(target="MESH")
    for material in list(bpy.data.materials):
        group = [o for o in bpy.context.scene.objects
                 if o.type == "MESH" and material in list(o.data.materials)]
        if len(group) > 1:
            bpy.ops.object.select_all(action="DESELECT")
            for obj in group:
                obj.select_set(True)
            bpy.context.view_layer.objects.active = group[0]
            bpy.ops.object.join()
            bpy.context.object.name = name + "_" + material.name.replace(" ", "_")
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

def apartment_block():
    reset()
    concrete=mat("Warm weathered concrete",(.43,.40,.34),0,.86)
    accent=mat("Terracotta facade accents",(.55,.22,.12),.05,.62)
    glass=mat("Blue grey apartment glazing",(.025,.095,.14),.24,.18)
    frame=mat("Aluminium window frames",(.48,.53,.55),.72,.28)
    balcony=mat("Balcony concrete",(.34,.36,.35),.08,.7)
    dark=mat("AC vent graphite",(.055,.07,.075),.38,.42)
    # Six-storey Dhaka apartment module, origin at the sidewalk/base plane.
    cube("Apartment_main_mass",(0,9,0),(12,18,10),concrete,.12)
    cube("Apartment_ground_floor",(0,1.55,-.04),(12.08,3.1,10.08),accent,.08)
    for floor in range(6):
        y=3.65+floor*2.55
        for col,x in enumerate((-4.0,0.0,4.0)):
            cube("Apartment_window_glass",(x,y,-5.07),(2.15,1.55,.055),glass,.035)
            for dx in (-1.12,1.12):
                cube("Apartment_window_jamb",(x+dx,y,-5.13),(.09,1.72,.08),frame,.018)
            cube("Apartment_window_sill",(x,y-.84,-5.15),(2.30,.10,.12),frame,.02)
            cube("Apartment_window_lintel",(x,y+.84,-5.14),(2.30,.09,.10),frame,.02)
            cube("Apartment_balcony_slab",(x,y-.95,-5.55),(2.72,.13,.95),balcony,.035)
            for dx in (-1.28,1.28):
                cube("Apartment_balcony_post",(x+dx,y-.50,-6.00),(.065,.85,.065),frame,.015)
            cube("Apartment_balcony_rail",(x,y-.14,-6.00),(2.62,.07,.07),frame,.02)
            if (floor+col)%2==0:
                cube("Apartment_AC_unit",(x+1.38,y-.20,-5.36),(.48,.38,.34),dark,.045)
                for vent in range(4):
                    cube("Apartment_AC_vent",(x+1.38,y-.31+vent*.07,-5.55),(.34,.025,.018),frame,.006)
        cube("Apartment_floor_band",(0,y-1.30,-5.08),(12.1,.12,.16),accent,.025)
    # Side elevations carry their own windows and floor bands.
    for side in (-1,1):
        for floor in range(6):
            y=3.7+floor*2.55
            for z in (-2.6,1.0,3.9):
                cube("Apartment_side_window",(side*6.07,y,z),(.055,1.55,1.65),glass,.025)
                cube("Apartment_side_sill",(side*6.12,y-.84,z),(0.08,.09,1.8),frame,.018)
    cube("Apartment_roof_parapet",(0,18.25,0),(12.15,.5,10.15),concrete,.08)
    # Rooftop water tank, four supports and service ladder.
    for x in (-3.7,-2.0):
        for z in (1.0,2.7):
            cube("Roof_tank_support",(x,19.05,z),(.13,1.25,.13),frame,.025)
    cylinder("Rooftop_water_tank",(-2.85,19.95,1.85),.88,1.45,mat("Dark teal water tank",(.055,.20,.22),.08,.48),vertices=32)
    cylinder("Rooftop_tank_lid",(-2.85,20.70,1.85),.90,.10,frame,vertices=32)
    cube("Rooftop_service_hatch",(3.6,18.55,2.8),(1.4,.45,1.3),accent,.06)
    export("Dhaka_Apartment_Block")

def office_tower():
    reset()
    concrete=mat("Office podium stone",(.36,.40,.42),.12,.55)
    glass=mat("Reflective blue curtain wall",(.018,.085,.13),.48,.16)
    frame=mat("Brushed aluminium mullions",(.58,.64,.68),.82,.2)
    dark=mat("Podium graphite",(.055,.075,.085),.35,.32)
    crown=mat("Crown architectural metal",(.12,.22,.28),.68,.24)
    # Twelve-storey office tower with a glazed curtain-wall rhythm.
    cube("Office_tower_core",(0,15,0),(14,30,12),concrete,.10)
    cube("Office_podium",(0,2.2,-.05),(14.15,4.4,12.15),dark,.08)
    for floor in range(10):
        y=5.0+floor*2.45
        for col in range(7):
            x=-5.65+col*1.88
            cube("Office_curtain_wall_panel",(x,y,-6.07),(1.72,2.12,.06),glass,.018)
            cube("Office_vertical_mullion",(x+.90,y,-6.12),(.055,2.28,.07),frame,.012)
        cube("Office_floor_transom",(0,y-1.15,-6.12),(13.5,.07,.08),frame,.015)
        for side in (-1,1):
            for col in range(5):
                z=-4.6+col*2.25
                cube("Office_side_glazing",(side*7.07,y,z),(.06,2.12,1.95),glass,.018)
                cube("Office_side_mullion",(side*7.12,y,z+1.05),(.07,2.25,.05),frame,.012)
    cube("Office_crown",(0,30.6,0),(14.3,1.1,12.3),crown,.10)
    cube("Office_roof_sign_panel",(0,31.25,-4.0),(8.0,.75,.16),dark,.04)
    cube("Office_roof_mechanical_screen",(0,32.0,1.0),(7.0,.55,5.0),concrete,.06)
    for side in (-1,1):
        cube("Office_vertical_corner_trim",(side*6.92,15,-6.16),(.16,29.5,.12),frame,.025)
    export("Dhaka_Office_Tower")

def streetlight():
    reset()
    metal=mat("Galvanized streetlight steel",(.16,.20,.22),.78,.28)
    dark=mat("Lamp housing graphite",(.035,.045,.052),.52,.3)
    lens=mat("Warm LED diffuser",(.92,.78,.48),.08,.22,(1.0,.68,.30))
    cylinder("Streetlight_main_pole",(0,2.6,0),.105,5.2,metal,vertices=20)
    cylinder("Streetlight_base_collar",(0,.22,0),.18,.34,dark,vertices=20)
    cube("Streetlight_arm",(0.30,5.08,0),(.82,.10,.11),metal,.04)
    cube("Streetlight_luminaire",(0.70,5.02,0),(.90,.17,.44),dark,.07)
    cube("Streetlight_LED_panel",(0.70,4.92,-.01),(.72,.035,.32),lens,.06)
    cube("Streetlight_service_panel",(0,2.1,-.108),(.16,.42,.025),dark,.018)
    export("Dhaka_Streetlight")

def traffic_signal():
    reset()
    metal=mat("Traffic signal pole enamel",(.16,.20,.23),.72,.3)
    housing=mat("Signal housing",(.025,.034,.04),.22,.38)
    visor=mat("Signal visor",(.012,.016,.02),.18,.48)
    cylinder("Traffic_signal_pole",(0,2.3,0),.08,4.6,metal,vertices=20)
    cube("Traffic_signal_mount",(0,4.58,-.08),(.20,.18,.24),metal,.035)
    cube("Traffic_signal_housing",(0,4.65,-.02),(.62,1.62,.38),housing,.075)
    for y in (5.15,4.68,4.21):
        cube("Signal_lamp_recess",(0,y,-.22),(.39,.37,.08),visor,.07)
        cube("Signal_visor",(0,y+.18,-.27),(.50,.10,.22),housing,.035)
    cube("Signal_service_door",(0,1.45,-.09),(.12,.40,.025),housing,.02)
    export("Dhaka_Traffic_Signal")

def speed_camera():
    reset()
    metal=mat("Camera pole steel",(.18,.22,.25),.72,.28)
    housing=mat("Camera housing graphite",(.045,.06,.07),.48,.28)
    lens=mat("Optical camera lens",(.10,.22,.28),.4,.12,(.05,.18,.28))
    sign=mat("Speed limit sign enamel",(.82,.68,.20),.15,.35)
    cylinder("Speed_camera_pole",(0,1.9,0),.07,3.8,metal,vertices=18)
    cube("Speed_camera_body",(0,3.92,-.08),(.82,.46,.58),housing,.09)
    cylinder("Speed_camera_lens_ring",(0,3.92,-.405),.15,.07,metal,rotation=(math.pi/2,0,0),vertices=32)
    cylinder("Speed_camera_optics",(0,3.92,-.45),.095,.035,lens,rotation=(math.pi/2,0,0),vertices=32)
    cube("Speed_limit_sign",(0,2.72,-.34),(.78,.48,.08),sign,.04)
    cube("Speed_limit_number_panel",(0,2.72,-.395),(.55,.25,.025),housing,.025)
    export("Dhaka_Speed_Camera")

def bus_stop():
    reset()
    steel=mat("Bus shelter powder coat",(.16,.23,.27),.72,.3)
    roof=mat("Shelter roof composite",(.045,.15,.19),.34,.42)
    glass=mat("Shelter tempered glass",(.12,.25,.28),.12,.18)
    seat=mat("Bench slats",(.25,.29,.30),.52,.48)
    sign=mat("Transit sign teal",(.025,.22,.27),.28,.34)
    cube("Bus_stop_roof",(0,2.55,0),(3.6,.16,1.85),roof,.08)
    cube("Bus_stop_rear_glass",(0,1.35,.78),(3.35,1.45,.10),glass,.025)
    for x in (-1.62,1.62):
        for z in (-.76,.76):
            cube("Bus_stop_support",(x,1.25,z),(.10,2.45,.10),steel,.035)
    cube("Bus_stop_bench_seat",(0,.72,-.18),(2.45,.14,.48),seat,.045)
    cube("Bus_stop_bench_back",(0,1.05,.05),(2.45,.52,.10),seat,.045)
    for x in (-1.05,1.05):
        cube("Bus_stop_bench_leg",(x,.31,-.18),(.10,.58,.10),steel,.025)
    cube("Bus_stop_route_sign",(-1.0,2.05,-.84),(1.35,.62,.12),sign,.035)
    cube("Bus_stop_roof_edge",(0,2.48,-.91),(3.72,.10,.08),steel,.025)
    export("Dhaka_Bus_Stop")

def rural_house():
    reset()
    plaster=mat("Rural lime plaster",(.72,.65,.48),0,.9)
    brick=mat("Exposed red brick",(.38,.15,.09),0,.92)
    tin=mat("Weathered corrugated tin",(.20,.27,.30),.62,.56)
    wood=mat("Painted timber",(.20,.12,.075),0,.82)
    glass=mat("Village window glass",(.08,.20,.23),.12,.2)
    concrete=mat("Veranda concrete",(.42,.40,.35),0,.86)
    cube("Rural_house_main_walls",(0,2.15,0),(10,4.3,8),plaster,.08)
    cube("Rural_house_front_brick_base",(0,.72,-4.04),(9.8,1.42,.10),brick,.025)
    cube("Rural_house_door",(0,1.45,-4.11),(1.35,2.65,.10),wood,.035)
    cube("Rural_house_door_panel",(0,1.52,-4.17),(.88,1.75,.035),plaster,.02)
    for x in (-2.7,2.7):
        cube("Rural_house_window_glass",(x,2.55,-4.09),(1.55,1.15,.05),glass,.025)
        cube("Rural_house_window_frame",(x,2.55,-4.14),(1.72,1.32,.055),wood,.035)
        cube("Rural_house_window_shutter",(x,2.55,-4.18),(.08,1.25,.04),brick,.012)
        cube("Rural_house_window_sill",(x,1.88,-4.22),(1.82,.10,.12),concrete,.02)
    cube("Rural_house_veranda_floor",(0,.22,-4.9),(10.6,.24,1.8),concrete,.06)
    for x in (-4.3,-1.8,1.8,4.3):
        cube("Rural_house_veranda_post",(x,1.65,-5.55),(.14,3.0,.14),wood,.035)
    cube("Rural_house_veranda_beam",(0,3.12,-5.55),(10.8,.16,.18),wood,.04)
    # Two sloped metal roof planes form a recognisable rural gable.
    left=cube("Rural_house_left_roof",( -2.55,4.72,0),(5.8,.16,9.5),tin,.035)
    left.rotation_euler[2]=0.32
    right=cube("Rural_house_right_roof",(2.55,4.72,0),(5.8,.16,9.5),tin,.035)
    right.rotation_euler[2]=-0.32
    cube("Rural_house_roof_ridge",(0,5.62,0),(.24,.18,9.7),tin,.045)
    cube("Rural_house_roof_veranda",(0,3.52,-5.0),(10.9,.14,2.1),tin,.045)
    for z in (-2.2,1.5):
        cube("Rural_house_side_window",(5.04,2.55,z),(0.05,1.0,1.35),glass,.025)
    export("Dhaka_Rural_House")

def market_stall():
    reset()
    frame=mat("Market stall painted steel",(.12,.22,.20),.54,.4)
    roof=mat("Market stall green awning",(.035,.28,.20),.08,.72)
    wood=mat("Market counter timber",(.30,.17,.08),0,.84)
    produce_red=mat("Fresh red produce",(.72,.10,.045),0,.52)
    produce_green=mat("Fresh green produce",(.18,.42,.09),0,.56)
    produce_yellow=mat("Fresh yellow produce",(.90,.56,.06),0,.5)
    sign=mat("Market signboard",(.92,.76,.36),.05,.56)
    for x in (-1.85,1.85):
        for z in (-1.3,1.3):
            cube("Market_stall_support",(x,1.55,z),(.10,3.1,.10),frame,.025)
    cube("Market_stall_roof",(0,3.05,0),(4.25,.16,3.2),roof,.06)
    cube("Market_stall_front_valance",(0,2.75,-1.55),(4.2,.48,.10),sign,.035)
    cube("Market_stall_counter",(0,1.10,-1.12),(4.0,.22,.72),wood,.055)
    cube("Market_stall_back_shelf",(0,1.72,.95),(3.8,.12,.48),wood,.035)
    for x in (-1.35,0,1.35):
        cube("Market_stall_shelf_divider",(x,1.48,.95),(.07,.55,.55),frame,.02)
    for row,z in enumerate((-1.1,.55)):
        for col,x in enumerate((-1.35,-.45,.45,1.35)):
            color=[produce_red,produce_green,produce_yellow,produce_red][(row+col)%4]
            sphere("Market_fresh_produce",(x,1.36 if row==0 else 1.98,z),(.22,.22,.22),color,16,10)
    cube("Market_stall_side_tarps",(-2.05,2.0,0),(.06,1.55,2.3),roof,.025)
    export("Dhaka_Market_Stall")

def utility_pole():
    reset()
    wood=mat("Utility pole weathered timber",(.24,.16,.10),0,.9)
    metal=mat("Transformer galvanized steel",(.32,.37,.39),.78,.3)
    ceramic=mat("Power insulator porcelain",(.76,.80,.77),.18,.28)
    cable=mat("Overhead power cable",(.018,.025,.028),.32,.5)
    cylinder("Utility_pole_main",(0,4.0,0),.17,8.0,wood,vertices=20)
    cube("Utility_pole_crossarm",(0,7.45,0),(2.7,.16,.20),wood,.045)
    for x in (-1.0,0,1.0):
        cylinder("Utility_pole_insulator",(x,7.72,0),.11,.38,ceramic,vertices=16)
        cylinder("Utility_pole_cap",(x,7.96,0),.13,.08,metal,vertices=16)
    cube("Utility_pole_transformer",(0.48,6.35,-.28),(.88,1.05,.78),metal,.10)
    for x in (-.12,.28,.68):
        cylinder("Utility_pole_transformer_bushing",(x,7.02,-.28),.10,.22,ceramic,vertices=16)
    cylinder("Utility_pole_cable_stub",(0,7.78,-1.0),.035,2.0,cable,rotation=(0,math.pi/2,0),vertices=12)
    cube("Utility_pole_warning_plate",(0,3.0,-.18),(.32,.42,.025),metal,.02)
    export("Dhaka_Utility_Pole")

def rural_school():
    reset()
    plaster=mat("School warm ivory plaster",(.76,.70,.55),0,.88)
    brick=mat("School terracotta accent",(.48,.17,.10),0,.86)
    teal=mat("School deep teal metal",(.035,.22,.23),.42,.46)
    glass=mat("School blue tinted glazing",(.045,.16,.20),.18,.2)
    frame=mat("School aluminium frames",(.56,.60,.59),.7,.28)
    concrete=mat("School concrete plinth",(.38,.39,.36),0,.88)
    cube("School_plinth",(0,.18,0),(16,.36,12),concrete,.08)
    cube("School_main_wing",(0,3.65,0),(15,6.9,10.8),plaster,.12)
    cube("School_front_pediment",(0,6.6,-5.48),(7.2,1.4,.18),brick,.06)
    cube("School_entry_portal",(0,2.4,-5.58),(4.8,4.7,.24),teal,.06)
    cube("School_entry_glass",(0,2.25,-5.73),(3.8,3.5,.06),glass,.035)
    for side in (-1,1):
        for floor_y in (2.35,5.0):
            for x in (-5.1,-2.6,2.6,5.1):
                cube("School_classroom_window",(x,floor_y,-5.49),(1.65,1.45,.06),glass,.035)
                for dx in (-.86,.86):
                    cube("School_window_frame",(x+dx,floor_y,-5.54),(.075,1.58,.07),frame,.015)
                cube("School_window_sill",(x,floor_y-.79,-5.56),(1.82,.10,.10),frame,.02)
    cube("School_roof_parapet",(0,7.2,0),(15.3,.42,11.0),plaster,.06)
    cube("School_roof_canopy",(0,7.0,-6.1),(6.0,.16,1.4),teal,.05)
    for x in (-2.55,2.55):
        cube("School_canopy_column",(x,1.85,-6.0),(.16,3.7,.16),brick,.025)
    cube("School_signboard",(0,6.3,-5.72),(6.6,.62,.12),teal,.04)
    for x in (-6.7,6.7):
        cube("School_side_vent",(x,3.8,0),(.08,1.0,2.8),frame,.025)
    export("Dhaka_Rural_School")

def community_clinic():
    reset()
    white=mat("Clinic clean warm plaster",(.82,.82,.74),0,.84)
    teal=mat("Clinic medical teal",(.025,.30,.31),.18,.42)
    glass=mat("Clinic blue safety glass",(.055,.19,.22),.16,.2)
    red=mat("Clinic emergency red",(.72,.045,.035),.08,.38)
    frame=mat("Clinic window aluminium",(.56,.62,.61),.72,.26)
    concrete=mat("Clinic concrete base",(.39,.41,.39),0,.9)
    cube("Clinic_plinth",(0,.16,0),(15,.32,11),concrete,.07)
    cube("Clinic_main_block",(0,2.55,0),(14,4.8,10),white,.12)
    cube("Clinic_roof_band",(0,5.02,0),(14.3,.32,10.3),teal,.07)
    cube("Clinic_front_canopy",(0,3.75,-5.55),(8.0,.22,1.6),teal,.06)
    for x in (-5.0,-2.5,2.5,5.0):
        cube("Clinic_front_window",(x,2.75,-5.08),(1.7,1.65,.06),glass,.035)
        for dx in (-.88,.88):
            cube("Clinic_window_frame",(x+dx,2.75,-5.13),(.07,1.8,.07),frame,.015)
    cube("Clinic_entrance_door",(0,1.55,-5.12),(1.65,2.8,.08),glass,.035)
    cube("Clinic_emergency_cross_vertical",(0,4.55,-5.25),(.34,1.25,.08),red,.035)
    cube("Clinic_emergency_cross_horizontal",(0,4.55,-5.25),(1.25,.34,.08),red,.035)
    cube("Clinic_roof_service_room",(0,5.95,1.6),(4.0,1.5,3.0),white,.08)
    for x in (-6.2,6.2):
        cube("Clinic_side_window",(x,2.75,0),(.06,1.4,2.2),glass,.025)
    export("Dhaka_Community_Clinic")

def rural_police_post():
    reset()
    blue=mat("Police post blue grey plaster",(.35,.47,.55),.04,.72)
    dark=mat("Police post navy trim",(.035,.095,.16),.38,.4)
    glass=mat("Police post reflective glass",(.035,.12,.17),.22,.18)
    white=mat("Police post ivory trim",(.78,.80,.76),.12,.62)
    metal=mat("Police post brushed steel",(.48,.55,.59),.78,.28)
    concrete=mat("Police post concrete",(.34,.37,.37),0,.9)
    cube("Police_post_plinth",(0,.16,0),(14,.32,11),concrete,.07)
    cube("Police_post_ground_floor",(0,2.1,0),(13,3.8,10),blue,.10)
    cube("Police_post_upper_floor",(0,5.45,.35),(11.5,3.0,8.7),white,.08)
    cube("Police_post_roof_slab",(0,7.05,.35),(12,.28,9.2),dark,.06)
    cube("Police_post_front_canopy",(0,3.65,-5.35),(8.0,.20,1.3),dark,.05)
    for x in (-4.6,-2.3,2.3,4.6):
        cube("Police_post_front_window",(x,2.45,-5.08),(1.45,1.35,.06),glass,.025)
        for dx in (-.55,0,.55):
            cube("Police_post_window_bar",(x+dx,2.45,-5.15),(.045,1.42,.05),metal,.012)
    cube("Police_post_entry",(0,1.45,-5.12),(1.5,2.5,.08),dark,.035)
    for x in (-3.6,0,3.6):
        cube("Police_post_upper_window",(x,5.55,-4.08),(1.65,1.2,.06),glass,.025)
    cube("Police_post_sign_panel",(0,6.95,-5.0),(6.5,.48,.12),dark,.035)
    cylinder("Police_post_flag_pole",(5.1,8.5,2.4),.045,3.0,metal,vertices=16)
    cube("Police_post_flag",(5.55,9.55,2.4),(.9,.55,.035),white,.01)
    export("Dhaka_Rural_Police_Post")

def rural_community_hall():
    reset()
    plaster=mat("Community hall sand plaster",(.72,.62,.46),0,.88)
    green=mat("Community hall green metal roof",(.045,.24,.17),.22,.58)
    wood=mat("Community hall timber",(.25,.15,.075),0,.82)
    glass=mat("Community hall window glass",(.055,.17,.19),.12,.22)
    stone=mat("Community hall stone plinth",(.39,.38,.33),0,.9)
    cube("Hall_plinth",(0,.18,0),(16,.36,12),stone,.07)
    cube("Hall_main_mass",(0,2.9,0),(15,5.4,10.8),plaster,.10)
    cube("Hall_front_veranda_roof",(0,5.75,-6.0),(16,.18,2.0),green,.07)
    for x in (-6.8,-3.4,0,3.4,6.8):
        cube("Hall_veranda_column",(x,2.8,-6.45),(.18,5.2,.18),wood,.035)
    cube("Hall_entry_door",(0,1.55,-5.52),(1.8,2.9,.08),wood,.04)
    for x in (-5.0,-2.5,2.5,5.0):
        cube("Hall_window",(x,2.9,-5.52),(1.65,1.65,.06),glass,.03)
        cube("Hall_window_shade",(x,3.85,-5.65),(1.9,.12,.36),green,.03)
    cube("Hall_roof_parapet",(0,5.72,0),(15.3,.34,11.0),plaster,.06)
    cube("Hall_roof_ridge",(0,6.15,0),(.22,.20,11.2),green,.04)
    for side in (-1,1):
        cube("Hall_side_window",(side*7.55,2.9,0),(.06,1.55,2.0),glass,.025)
    export("Dhaka_Rural_Community_Hall")


def story_evidence_case():
    reset()
    shell=mat("Story evidence case charcoal polymer",(.055,.075,.085),.42,.28)
    lid=mat("Story case lid satin graphite",(.11,.14,.15),.56,.24)
    alloy=mat("Story case brushed titanium",(.48,.56,.60),.82,.22)
    amber=mat("Story case amber security seal",(.92,.38,.035),.18,.3,(.35,.075,.004))
    leather=mat("Story case handle leather",(.075,.045,.028),.02,.72)
    dark=mat("Story case recessed hardware",(.018,.023,.026),.3,.34)
    cube("Evidence_case_lower_shell",(0,.43,0),(1.48,.62,1.02),shell,.13)
    cube("Evidence_case_lid",(0,.79,0),(1.50,.18,1.04),lid,.11)
    cube("Evidence_case_top_inlay",(0,.89,0),(1.05,.025,.70),shell,.045)
    cube("Evidence_case_front_band",(0,.58,-.53),(1.18,.12,.035),alloy,.018)
    for x in (-.52,.52):
        cube("Evidence_case_corner_guard",(x,.43,-.49),(.16,.52,.08),alloy,.035)
        cube("Evidence_case_latch_base",(x,.72,-.56),(.18,.25,.10),dark,.025)
        cube("Evidence_case_latch_lock",(x,.69,-.62),(.10,.13,.045),amber,.018)
    cube("Evidence_case_handle_bridge",(0,1.00,0),(.48,.10,.16),alloy,.035)
    cube("Evidence_case_handle_grip",(0,1.10,0),(.34,.12,.12),leather,.045)
    for x in (-.61,.61):
        for z in (-.38,.38):
            sphere("Evidence_case_rivet",(x,.72,z),(.045,.045,.045),alloy,12,8)
    cube("Evidence_case_serial_plate",(0,.52,-.585),(.46,.14,.025),alloy,.018)
    cube("Evidence_case_serial_mark",(0,.52,-.604),(.22,.025,.012),dark,.006)
    export("Dhaka_Story_Evidence_Case")

def lakeside_pavilion():
    reset()
    stone=mat("Park pavilion pale stone",(.58,.61,.56),.02,.86)
    timber=mat("Park pavilion teak timber",(.25,.15,.075),.04,.72)
    roof=mat("Park pavilion dark green roof",(.035,.18,.14),.24,.42)
    glass=mat("Park pavilion warm glass",(.055,.17,.18),.22,.2)
    brass=mat("Park pavilion brass fittings",(.68,.48,.19),.72,.24)
    concrete=mat("Park pavilion deck concrete",(.42,.46,.43),0,.9)
    cube("Pavilion raised deck",(0,.18,0),(22,.36,15),concrete,.12)
    cube("Pavilion central floor",(0,.42,0),(18,.18,11),stone,.06)
    for x in (-8.5,-3.0,3.0,8.5):
        for z in (-5.0,5.0):
            cube("Pavilion timber column",(x,3.5,z),(.28,6.2,.28),timber,.045)
            cube("Pavilion column base",(x,.82,z),(.62,.55,.62),stone,.07)
            cube("Pavilion column capital",(x,6.5,z),(.52,.30,.52),brass,.05)
    cube("Pavilion roof fascia",(0,6.85,0),(22.5,.48,15.5),roof,.14)
    cube("Pavilion roof upper tier",(0,7.35,0),(17.0,.32,11.5),timber,.12)
    for x in range(-10,11,2):
        cube("Pavilion roof slat",(float(x),7.12,0),(.16,.18,14.7),timber,.035)
    for z in (-6.8,6.8):
        cube("Pavilion roof edge trim",(0,7.15,z),(22.2,.20,.18),brass,.035)
    cube("Pavilion rear privacy screen",(0,2.5,5.1),(15.5,3.6,.16),glass,.04)
    for x in (-6.0,6.0):
        cube("Pavilion built-in bench seat",(x,.95,2.5),(4.8,.22,1.0),timber,.08)
        cube("Pavilion built-in bench back",(x,1.75,3.0),(4.8,1.3,.16),timber,.07)
    for x in (-7.0,7.0):
        cube("Pavilion decorative side rail",(x,1.5,0),(.14,1.6,7.0),brass,.035)
    for x in (-7.5,7.5):
        cube("Pavilion hanging lantern frame",(x,5.9,0),(.28,.32,.28),brass,.04)
        sphere("Pavilion hanging lantern",(x,5.45,0),(.28,.40,.28),glass,16,10)
    for x in (-9.0,9.0):
        cube("Pavilion entrance step",(x,.28,-7.8),(3.0,.22,1.6),stone,.05)
    export("Dhaka_Lakeside_Pavilion")


def suburban_townhouse():
    reset()
    plaster=mat("Townhouse warm limestone render",(.69,.67,.60),0,.82)
    white=mat("Townhouse ivory architectural trim",(.86,.85,.78),.02,.62)
    charcoal=mat("Townhouse charcoal roof and frames",(.055,.075,.085),.35,.32)
    glass=mat("Townhouse low-e blue glass",(.035,.16,.21),.42,.16)
    wood=mat("Townhouse balcony timber",(.30,.18,.09),.04,.62)
    green=mat("Townhouse garden green",(.12,.29,.14),0,.95)
    stone=mat("Townhouse stone cladding",(.37,.39,.37),.06,.86)
    cube("Townhouse ground plinth",(0,.28,0),(13,.56,15),stone,.10)
    cube("Townhouse lower storey",(0,2.45,0),(11.8,4.2,13.8),plaster,.16)
    cube("Townhouse upper storey",(0,6.45,.3),(11.8,3.8,12.8),white,.14)
    cube("Townhouse roof slab",(0,8.48,.3),(12.4,.42,13.4),charcoal,.12)
    cube("Townhouse front stone panel",(0,3.0,-7.02),(4.0,3.2,.14),stone,.06)
    cube("Townhouse main entrance",(0,1.55,-7.12),(1.65,2.75,.12),wood,.045)
    for x in (-4.0,4.0):
        cube("Townhouse lower window frame",(x,2.9,-7.10),(2.4,2.25,.16),charcoal,.06)
        cube("Townhouse lower window glass",(x,2.9,-7.20),(2.1,1.95,.08),glass,.04)
        cube("Townhouse upper window frame",(x,6.55,-6.2),(2.7,2.2,.16),charcoal,.06)
        cube("Townhouse upper window glass",(x,6.55,-6.30),(2.4,1.9,.08),glass,.04)
    cube("Townhouse balcony slab",(0,4.75,-7.9),(10.8,.28,2.0),stone,.06)
    for x in range(-5,6,2):
        cube("Townhouse balcony railing post",(float(x),5.45,-8.72),(.10,1.25,.10),charcoal,.02)
    cube("Townhouse balcony handrail",(0,6.08,-8.72),(10.2,.12,.12),charcoal,.035)
    cube("Townhouse balcony soffit",(0,7.75,-7.5),(11.5,.16,2.4),wood,.04)
    for x in (-5.0,5.0):
        cube("Townhouse corner downpipe",(x,4.2,-7.15),(.12,7.6,.12),charcoal,.025)
    cube("Townhouse garage door",(0,1.55,7.02),(4.2,2.75,.12),charcoal,.05)
    for rib in range(1,7):
        cube("Townhouse garage horizontal ribs",(0,.35+rib*.36,7.12),(4.0,.045,.035),white,.01)
    cube("Townhouse rooftop stair core",(0,9.7,1.5),(4.4,2.1,4.2),plaster,.08)
    cube("Townhouse rooftop solar panel",(0,10.85,-1.8),(5.4,.12,3.0),glass,.05)
    for x in (-2.0,2.0):
        cube("Townhouse solar panel frame",(x,10.96,-1.8),(.08,.10,3.0),charcoal,.02)
    cylinder("Townhouse rooftop water tank",(3.7,9.45,4.1),.85,1.7,green,vertices=24)
    cube("Townhouse entrance canopy",(0,3.15,-8.2),(3.2,.20,1.5),charcoal,.06)
    for x in (-1.4,1.4):
        cylinder("Townhouse canopy support",(x,2.15,-8.75),.07,2.1,white,vertices=12)
    cube("Townhouse garden planter",(0,.52,-10.0),(9.0,.75,2.0),green,.14)
    for x in (-3.0,0.0,3.0):
        sphere("Townhouse planter shrub",(x,1.18,-10.0),(1.0,.72,.75),green,16,10)
    export("Dhaka_Suburban_Townhouse")


def industrial_warehouse():
    reset()
    concrete=mat("Warehouse reinforced concrete",(.42,.45,.44),.04,.88)
    cladding=mat("Warehouse corrugated zinc cladding",(.48,.55,.56),.42,.52)
    roof=mat("Warehouse roof coated steel",(.22,.28,.30),.48,.38)
    dark=mat("Warehouse loading door graphite",(.045,.065,.075),.22,.42)
    safety=mat("Warehouse safety yellow",(.92,.57,.08),.18,.42)
    glass=mat("Warehouse clerestory glazing",(.035,.16,.20),.38,.2)
    brick=mat("Warehouse lower brick band",(.40,.26,.19),0,.92)
    cube("Warehouse foundation",(0,.35,0),(36,.7,30),concrete,.12)
    cube("Warehouse main shell",(0,5.4,0),(34,10.0,27.5),cladding,.12)
    cube("Warehouse brick plinth",(0,1.05,-13.82),(34,.9,.18),brick,.035)
    cube("Warehouse roof",(0,10.65,0),(36,.55,29.5),roof,.12)
    for x in range(-16,17,4):
        cube("Warehouse roof standing seam",(float(x),10.96,0),(.11,.12,28.7),cladding,.025)
    for x in (-12.0,0.0,12.0):
        cube("Warehouse loading bay frame",(x,4.0,-13.95),(5.6,6.4,.32),safety,.06)
        cube("Warehouse roller shutter",(x,3.9,-14.14),(4.8,5.6,.10),dark,.04)
        for rib in range(1,8):
            cube("Warehouse shutter ribs",(x,1.35+rib*.68,-14.22),(4.6,.045,.035),cladding,.012)
        cube("Warehouse dock canopy",(x,7.55,-15.4),(7.0,.30,3.0),roof,.08)
        for support_x in (x-3.0,x+3.0):
            cube("Warehouse dock canopy support",(support_x,3.8,-15.0),(.20,7.2,.20),safety,.035)
    for x in range(-14,15,4):
        cube("Warehouse clerestory window",(float(x),8.7,-13.9),(2.4,1.15,.10),glass,.06)
    for side in (-1,1):
        for x in (-14.0,14.0):
            cube("Warehouse side rainwater pipe",(x,5.0,side*13.95),(.16,9.0,.16),safety,.035)
    for x in (-13.0,13.0):
        cube("Warehouse roof ventilation curb",(x,11.15,4.0),(2.2,.42,3.4),concrete,.08)
        cube("Warehouse roof ventilator",(x,12.1,4.0),(1.5,1.6,2.2),roof,.10)
        cylinder("Warehouse ventilator cap",(x,12.95,4.0),.95,.18,safety,vertices=20)
    cube("Warehouse side office",(0,2.1,14.05),(12,3.5,.22),concrete,.05)
    cube("Warehouse side office glazing",(0,2.4,14.20),(8,1.7,.08),glass,.035)
    cube("Warehouse corner safety stripe",(-17.1,2.0,-13.95),(.12,3.0,.08),safety,.02)
    export("Dhaka_Industrial_Warehouse")


def commercial_airliner():
    reset()
    fuselage=mat("Airliner pearl white composite",(.82,.85,.86),.18,.30)
    wing=mat("Airliner wing silver",(.62,.68,.70),.38,.34)
    dark=mat("Airliner graphite engine nacelles",(.045,.055,.065),.42,.28)
    glass=mat("Airliner panoramic cockpit glass",(.012,.055,.075),.48,.12)
    blue=mat("Airliner deep blue livery",(.025,.17,.30),.38,.26)
    red=mat("Airliner safety markings",(.82,.13,.045),.16,.34)
    rubber=mat("Airliner tyre rubber",(.018,.022,.025),.02,.86)
    metal=mat("Airliner landing gear alloy",(.42,.48,.52),.78,.25)
    cylinder("Airliner pressure fuselage",(0,0,0),1.78,35.0,fuselage,vertices=48)
    sphere("Airliner rounded nose",(0,0,-17.0),(1.72,1.55,2.35),fuselage,32,20)
    sphere("Airliner tail cap",(0,.05,17.0),(1.72,1.52,1.45),fuselage,28,18)
    cube("Airliner lower blue livery",(0,-.72,0),(2.95,.42,28.0),blue,.18)
    cube("Airliner main wing",(0,-.12,-1.0),(42.0,.52,7.2),wing,.20)
    cube("Airliner wing leading edge",(0,-.02,-4.0),(39.0,.22,1.1),fuselage,.12)
    for side in (-1,1):
        cube("Airliner winglet",(side*20.2,1.0,-1.0),(.34,2.0,4.0),blue,.12)
        cube("Airliner horizontal stabilizer",(side*4.2,.12,14.0),(8.8,.30,3.8),wing,.12)
        cube("Airliner engine pylon",(side*6.8,-.65,-2.2),(1.0,1.5,4.0),metal,.12)
        cylinder("Airliner turbofan nacelle",(side*6.8,-1.15,-2.2),1.18,8.0,dark,vertices=40)
        cylinder("Airliner nacelle intake lip",(side*6.8,-1.15,-6.25),1.23,.18,metal,vertices=40)
        cylinder("Airliner fan spinner",(side*6.8,-1.15,-6.38),.32,.18,wing,vertices=24)
        for window_index in range(13):
            z=-11.0+window_index*1.75
            cube("Airliner cabin window",(side*1.72,.48,z),(.055,.34,.60),glass,.10)
        for gear_z in (-4.5,):
            cylinder("Airliner main landing gear strut",(side*5.6,-2.2,gear_z),.16,2.0,metal,vertices=16)
            for wheel_side in (-1,1):
                cylinder("Airliner main landing tyre",(side*5.6+wheel_side*.28,-3.0,gear_z),.62,.28,rubber,(0,math.pi/2,0),24)
    cube("Airliner vertical tail fin",(0,3.2,14.0),(.52,6.5,5.2),blue,.20)
    cube("Airliner tail rudder",(0,3.4,15.6),(.58,5.0,1.3),red,.12)
    cube("Airliner cockpit glazing",(0,.82,-15.2),(2.45,.70,1.25),glass,.30)
    for x in (-.75,.75):
        cylinder("Airliner nose gear strut",(x,-2.0,-12.8),.13,1.5,metal,vertices=16)
        cylinder("Airliner nose tyre",(x,-2.8,-12.8),.42,.22,rubber,(0,math.pi/2,0),20)
    for x in (-15.0,15.0):
        cube("Airliner flap panel",(x,-.43,1.2),(8.0,.10,3.8),red,.04)
    export("Dhaka_Commercial_Airliner")


def river_cargo_launch():
    reset()
    hull=mat("Cargo launch deep navy hull",(.035,.09,.13),.34,.34)
    stripe=mat("Cargo launch waterline stripe",(.86,.29,.075),.22,.34)
    deck=mat("Cargo launch weathered deck",(.30,.34,.34),.18,.62)
    cabin=mat("Cargo launch ivory superstructure",(.76,.78,.72),.08,.5)
    glass=mat("Cargo launch bridge glazing",(.025,.13,.18),.42,.16)
    red=mat("Cargo launch cargo red",(.66,.15,.10),.12,.62)
    blue=mat("Cargo launch cargo blue",(.08,.25,.40),.18,.54)
    yellow=mat("Cargo launch cargo ochre",(.74,.50,.12),.12,.58)
    metal=mat("Cargo launch railings metal",(.45,.50,.50),.72,.32)
    rubber=mat("Cargo launch fenders",(.025,.03,.035),.04,.88)
    cube("Cargo launch hull",(0,.65,0),(29.0,2.2,6.2),hull,.48)
    sphere("Cargo launch bow",(14.1,.65,0),(2.4,1.08,3.05),hull,28,16)
    cube("Cargo launch waterline stripe",(0,.12,0),(28.0,.24,6.25),stripe,.08)
    cube("Cargo launch working deck",(0,1.85,0),(27.0,.30,5.85),deck,.08)
    cube("Cargo launch aft deckhouse",(-9.0,4.1,0),(7.0,4.4,5.1),cabin,.12)
    cube("Cargo launch bridge upper deck",(-9.0,6.8,0),(5.8,1.2,4.7),cabin,.10)
    cube("Cargo launch bridge front glazing",(-9.0,6.8,-2.42),(4.6,1.05,.08),glass,.035)
    cube("Cargo launch bridge side glazing",(-12.55,6.8,0),(.08,1.0,3.7),glass,.035)
    cube("Cargo launch funnel",(-11.4,8.0,1.2),(1.3,2.4,1.4),hull,.10)
    cube("Cargo launch funnel cap",(-11.4,9.25,1.2),(1.5,.22,1.6),stripe,.06)
    for index in range(3):
        x=-3.0+index*5.0
        colour=[red,blue,yellow][index]
        cube("Cargo launch shipping container",(x,3.25,0),(4.6,2.5,4.7),colour,.08)
        for rib in range(1,8):
            cube("Cargo container vertical corrugation",(x-2.2+rib*.55,3.25,-2.38),(.07,2.25,.06),metal,.018)
            cube("Cargo container vertical corrugation",(x-2.2+rib*.55,3.25,2.38),(.07,2.25,.06),metal,.018)
    for x in (-12.5,12.5):
        for z in (-2.8,2.8):
            cylinder("Cargo launch mooring bollard",(x,2.1,z),.20,.5,metal,vertices=16)
    for side in (-1,1):
        for x in range(-12,14,4):
            cylinder("Cargo launch safety stanchion",(float(x),2.55,side*2.85),.055,1.1,metal,vertices=12)
        cube("Cargo launch side fender",(0,1.15,side*3.08),(20.0,.5,.22),rubber,.08)
    export("Dhaka_River_Cargo_Launch")


def neighbourhood_mosque():
    reset()
    plaster=mat("Mosque warm ivory plaster",(.78,.74,.63),0,.82)
    stone=mat("Mosque pale stone",(.47,.49,.46),.04,.78)
    green=mat("Mosque deep emerald roof",(.035,.20,.15),.28,.36)
    gold=mat("Mosque brushed brass",(.68,.46,.16),.72,.25)
    glass=mat("Mosque blue green glazing",(.025,.17,.19),.34,.2)
    dark=mat("Mosque recessed doorway",(.055,.075,.065),.05,.6)
    cube("Mosque raised courtyard plinth",(0,.22,0),(22,.44,18),stone,.12)
    cube("Mosque prayer hall",(0,4.4,0),(17,8.0,13),plaster,.18)
    cube("Mosque front portico",(0,3.0,-7.5),(11,5.6,2.0),plaster,.12)
    for x in (-4.6,4.6):
        cylinder("Mosque portico column",(x,3.0,-8.3),.32,5.8,stone,vertices=20)
        cylinder("Mosque column capital",(x,5.95,-8.3),.48,.32,gold,vertices=20)
    cube("Mosque entry recess",(0,2.3,-6.62),(3.2,4.6,.12),dark,.06)
    cube("Mosque entry door",(0,1.8,-6.73),(2.0,3.6,.12),green,.05)
    for x in (-6.2,-3.5,3.5,6.2):
        cube("Mosque tall window",(x,4.2,-6.62),(1.25,3.4,.10),glass,.10)
        cube("Mosque window sill",(x,2.45,-6.76),(1.55,.16,.28),gold,.035)
    dome=sphere("Mosque central dome",(0,9.2,0),(4.0,3.2,4.0),green,32,20)
    cylinder("Mosque dome drum",(0,8.1,0),3.55,1.0,plaster,vertices=32)
    cylinder("Mosque dome finial stem",(0,12.5,0),.10,.85,gold,vertices=16)
    sphere("Mosque dome finial",(0,13.0,0),(.25,.32,.25),gold,16,10)
    for x in (-8.0,8.0):
        for z in (-5.8,5.8):
            cylinder("Mosque minaret shaft",(x,6.3,z),.72,12.2,plaster,vertices=20)
            cylinder("Mosque minaret balcony",(x,10.4,z),1.0,.32,gold,vertices=24)
            cylinder("Mosque minaret crown",(x,12.6,z),.9,1.4,green,vertices=20)
            sphere("Mosque minaret cap",(x,13.55,z),(.72,1.0,.72),green,20,12)
            cylinder("Mosque minaret finial",(x,14.55,z),.07,.7,gold,vertices=12)
    cube("Mosque roof parapet",(0,8.55,0),(17.6,.42,13.6),stone,.08)
    export("Dhaka_Neighbourhood_Mosque")


def fuel_station():
    reset()
    concrete=mat("Fuel station concrete",(.34,.37,.36),0,.9)
    white=mat("Fuel station enamel",(.83,.85,.81),.12,.34)
    teal=mat("Fuel station brand teal",(.018,.25,.27),.28,.28)
    orange=mat("Fuel station safety orange",(.94,.31,.045),.18,.32)
    glass=mat("Fuel station shop glazing",(.025,.12,.16),.3,.18)
    dark=mat("Fuel station rubber and trim",(.035,.045,.05),.1,.48)
    cube("Fuel station forecourt",(0,.12,0),(34,.24,28),concrete,.12)
    cube("Fuel station shop",(0,3.0,9.0),(15,6.0,7.0),white,.14)
    cube("Fuel station shop glazing",(0,3.2,5.42),(10.5,3.5,.08),glass,.04)
    cube("Fuel station shop fascia",(0,5.7,5.35),(15.2,.8,.38),teal,.08)
    cube("Fuel station shop roof",(0,6.2,9.0),(15.8,.42,7.8),dark,.08)
    cube("Fuel station canopy roof",(0,7.1,-3.0),(27,.72,16),white,.14)
    cube("Fuel station canopy fascia",(0,6.72,-3.0),(27,.34,16.1),teal,.08)
    cube("Fuel station orange trim",(0,6.72,-11.08),(27,.16,.18),orange,.04)
    for x in (-11.5,11.5):
        for z in (-9.0,3.0):
            cube("Fuel station canopy column",(x,3.5,z),(.55,7.0,.55),teal,.08)
    for x in (-7.0,0.0,7.0):
        cube("Fuel dispenser plinth",(x,.35,-3.0),(1.65,.7,1.35),dark,.12)
        cube("Fuel dispenser body",(x,1.75,-3.0),(1.25,2.2,.95),white,.12)
        cube("Fuel dispenser display",(x,2.1,-3.51),(.78,.52,.035),dark,.025)
        cube("Fuel dispenser screen glow",(x,2.12,-3.54),(.62,.30,.025),teal,.015)
        cylinder("Fuel dispenser hose reel",(x+.78,1.9,-2.85),.16,.12,dark,(math.pi/2,0,0),16)
        cube("Fuel dispenser hose",(x+1.0,1.3,-2.9),(.08,1.25,.08),dark,.025)
    for x in (-5.5,5.5):
        cube("Fuel station shop window frame",(x,3.1,5.30),(.16,3.8,.16),teal,.025)
    cube("Fuel station sign pylon",(17.0,4.5,-7.0),(.5,9.0,.5),dark,.06)
    cube("Fuel station sign board",(17.0,8.4,-7.0),(4.4,2.5,.5),teal,.12)
    cube("Fuel station sign accent",(17.0,8.4,-7.28),(3.6,.18,.04),orange,.02)
    export("Dhaka_Fuel_Station")


def roadside_tea_stall():
    reset()
    timber=mat("Tea stall weathered timber",(.24,.13,.065),0,.86)
    tin=mat("Tea stall corrugated zinc roof",(.34,.40,.40),.42,.48)
    green=mat("Tea stall painted green",(.045,.24,.16),.08,.7)
    brass=mat("Tea stall kettle brass",(.58,.40,.16),.65,.28)
    glass=mat("Tea stall glass jars",(.28,.48,.45),.1,.16)
    concrete=mat("Tea stall concrete pad",(.38,.39,.35),0,.92)
    cube("Tea stall concrete pad",(0,.10,0),(10,.20,7),concrete,.06)
    for x in (-4.3,4.3):
        for z in (-2.7,2.7):
            cube("Tea stall timber post",(x,2.1,z),(.18,4.2,.18),timber,.025)
    cube("Tea stall roof",(0,4.25,0),(10.5,.24,7.5),tin,.06)
    for z in (-2.9,0,2.9):
        cube("Tea stall roof rib",(0,4.4,z),(10.2,.08,.10),brass,.025)
    cube("Tea stall rear wall",(0,2.1,2.65),(8.5,4.0,.18),green,.04)
    cube("Tea stall counter",(0,1.25,-1.25),(8.8,1.0,1.4),timber,.08)
    cube("Tea stall counter top",(0,1.8,-1.25),(9.0,.16,1.55),tin,.05)
    for x in (-3.0,-1.0,1.0,3.0):
        cylinder("Tea stall stool",(x,.48,-2.55),.42,.16,timber,vertices=16)
        cylinder("Tea stall stool leg",(x,.22,-2.55),.08,.48,dark if False else timber,vertices=12)
    for x in (-2.7,0,2.7):
        cylinder("Tea stall glass jar",(x,2.28,-1.2),.28,.65,glass,vertices=20)
    cylinder("Tea stall kettle body",(-1.6,2.1,-1.1),.34,.42,brass,vertices=20)
    cube("Tea stall signboard",(0,3.45,-2.85),(5.8,.72,.12),green,.04)
    cube("Tea stall sign accent",(0,3.45,-2.93),(4.7,.08,.03),brass,.015)
    export("Dhaka_Roadside_Tea_Stall")


def rural_road_sign():
    reset()
    steel=mat("Road sign galvanized steel",(.28,.33,.35),.78,.28)
    red=mat("Road sign reflective red",(.72,.035,.025),.12,.32,(.22,.008,.004))
    yellow=mat("Road sign reflective amber",(.94,.68,.12),.08,.34,(.18,.10,.015))
    white=mat("Road sign reflective ivory",(.88,.88,.78),.08,.34)
    black=mat("Road sign dark lettering",(.025,.032,.035),.12,.42)
    cylinder("Rural_sign_post",(0,1.62,0),.065,3.24,steel,vertices=20)
    cube("Rural_sign_post_base",(0,.18,0),(.34,.28,.34),steel,.035)
    outer=cube("Rural_warning_diamond_outer",(0,2.78,-.10),(1.12,1.12,.12),red,.045)
    outer.rotation_euler[2]=math.pi/4
    inner=cube("Rural_warning_diamond_inner",(0,2.78,-.18),(.88,.88,.12),yellow,.035)
    inner.rotation_euler[2]=math.pi/4
    cube("Rural_warning_symbol",(0,2.78,-.27),(.12,.54,.055),black,.018)
    cube("Rural_warning_symbol_base",(0,2.60,-.27),(.34,.10,.055),black,.018)
    cube("Rural_speed_panel_outer",(0,1.52,-.12),(.86,.58,.12),red,.045)
    cube("Rural_speed_panel_inner",(0,1.52,-.20),(.68,.40,.08),white,.03)
    cube("Rural_speed_panel_mark",(0,1.52,-.26),(.34,.06,.04),black,.015)
    export("Dhaka_Rural_Road_Sign")


def street_furniture_kit():
    reset()
    steel = mat("Street furniture powder coated steel",(.12,.19,.22),.72,.32)
    concrete = mat("Street furniture cast concrete",(.38,.40,.38),0,.9)
    dark = mat("Street furniture dark polymer",(.025,.038,.042),.18,.52)
    teal = mat("Dhaka civic teal enamel",(.025,.27,.25),.28,.38)
    amber = mat("Reflective amber detail",(.95,.55,.10),.12,.34,(.20,.07,.008))
    cube("Street_bin_concrete_plinth",(0,.10,0),(.78,.20,.78),concrete,.06)
    cube("Street_bin_body",(0,.76,0),(.62,1.18,.62),teal,.10)
    cube("Street_bin_front_door",(0,.70,-.318),(.43,.72,.025),dark,.035)
    cube("Street_bin_rain_hood",(0,1.40,0),(.78,.14,.78),steel,.07)
    cube("Street_bin_slot",(0,1.04,-.34),(.30,.07,.025),amber,.02)
    for x in (-1.15,1.15):
        cylinder("Street_bollard_concrete_base",(x,.12,1.10),.22,.24,concrete,vertices=20)
        cylinder("Street_bollard_steel_post",(x,.62,1.10),.105,.86,steel,vertices=20)
        cylinder("Street_bollard_reflective_band",(x,.82,1.10),.112,.12,amber,vertices=20)
        sphere("Street_bollard_cap",(x,1.07,1.10),(.11,.09,.11),steel,16,10)
    cube("Street_planter_concrete_body",(0,.30,2.25),(2.35,.60,.78),concrete,.12)
    cube("Street_planter_soil",(0,.63,2.25),(2.12,.08,.58),dark,.025)
    leaf = mat("Planter shrub leaves",(.035,.22,.075),0,.88)
    for x,z,scale in [(-.72,2.22,.42),(-.30,2.30,.54),(.18,2.18,.46),(.64,2.28,.50)]:
        sphere("Street_planter_shrub",(x,.98,z),(scale,scale*.72,scale),leaf,16,10)
    export("Dhaka_Street_Furniture_Kit")


def home_interior_kit(name, style):
    reset()
    timber = mat("Interior warm timber",(.25,.13,.065),.04,.72)
    dark_wood = mat("Interior dark joinery",(.075,.045,.028),.08,.58)
    ceramic = mat("Interior ceramic and porcelain",(.68,.69,.64),.02,.32)
    steel = mat("Interior brushed steel",(.38,.43,.44),.78,.28)
    fabric = mat("Interior woven upholstery",(.34,.20,.14),0,.94)
    accent = mat("Interior accent fabric",(.10,.28,.34),0,.92)
    cream = mat("Interior warm wall fabric",(.78,.70,.56),0,.88)
    brass = mat("Interior warm brass",(.62,.42,.16),.72,.25)
    lamp = mat("Interior warm lamp diffuser",(.95,.76,.42),.05,.24,(.95,.58,.20))
    rug = mat("Interior woven rug",(.16,.22,.20),0,.98)
    screen = mat("Interior television glass",(.008,.018,.025),.24,.12)
    # Every kit fits inside the existing 10 x 8 metre open-front character homes.
    if style == "bedroom":
        cube("Bedroom rug",(0,.035,-.95),(4.4,.07,2.8),rug,.08)
        cube("Bedroom bed frame",(-2.0,.34,1.25),(2.75,.48,3.25),dark_wood,.12)
        cube("Bedroom mattress",(-2.0,.66,1.20),(2.62,.28,3.05),ceramic,.12)
        cube("Bedroom duvet",(-2.0,.84,.55),(2.55,.16,1.65),accent,.10)
        cube("Bedroom blanket fold",(-2.0,.94,1.52),(2.56,.12,.55),fabric,.06)
        cube("Bedroom headboard",(-2.0,1.08,2.82),(2.9,1.35,.18),timber,.08)
        for x in (-2.78,-1.22):
            cube("Bedroom pillow",(x,.91,2.25),(.88,.20,.62),cream,.12)
        for x in (-3.75,-.25):
            cube("Bedroom bedside cabinet",(x,.52,1.75),(.62,1.0,.68),timber,.06)
            cube("Bedroom bedside drawer",(x,.68,1.39),(.48,.22,.035),dark_wood,.02)
            sphere("Bedroom bedside lamp base",(x,.99,1.75),(.16,.10,.16),brass,16,10)
            cylinder("Bedroom bedside lamp shade",(x,1.20,1.75),.22,.28,lamp,vertices=20)
        cube("Bedroom wardrobe body",(3.55,1.18,2.05),(1.15,2.36,1.55),dark_wood,.10)
        for x in (3.27,3.83):
            cube("Bedroom wardrobe door",(x,1.18,1.255),(.52,2.18,.055),timber,.04)
            cylinder("Bedroom wardrobe handle",(x+.18,1.18,1.20),.035,.12,brass,(math.pi/2,0,0),12)
        cube("Bedroom dresser",(3.45,.58,-2.35),(1.55,1.16,.75),timber,.08)
        cube("Bedroom dresser mirror",(3.45,1.65,-2.70),(1.05,.95,.08),steel,.04)
    elif style == "living":
        cube("Living room rug",(-1.65,.035,.25),(4.6,.07,3.0),rug,.08)
        cube("Living room sofa base",(-1.9,.42,1.55),(3.55,.78,1.18),dark_wood,.16)
        cube("Living room sofa back",(-1.9,1.03,2.02),(3.55,1.18,.32),fabric,.12)
        for x in (-3.42,-.38):
            cube("Living room sofa arm",(x,.88,1.52),(.48,.90,1.18),accent,.14)
        for x in (-2.88,-1.90,-.92):
            cube("Living room seat cushion",(x,.91,1.35),(.90,.20,.92),accent,.10)
            cube("Living room back cushion",(x,1.45,1.88),(.88,.78,.22),fabric,.10)
        cube("Living room coffee table",(-1.85,.48,-.15),(1.85,.16,1.05),timber,.08)
        for x in (-2.55,-1.15):
            for z in (-.48,.18):
                cube("Living room coffee table leg",(x,.24,z),(.10,.48,.10),dark_wood,.025)
        cube("Living room television console",(2.70,.46,-2.75),(2.15,.88,.72),timber,.08)
        cube("Living room television bezel",(2.70,1.55,-3.08),(2.15,1.30,.12),dark_wood,.07)
        cube("Living room television screen",(2.70,1.55,-3.15),(1.94,1.08,.035),screen,.025)
        cube("Living room bookcase",(3.72,1.28,1.35),(.62,2.55,1.55),dark_wood,.06)
        for y in (.58,1.18,1.78,2.38):
            cube("Living room bookcase shelf",(3.72,y,1.35),(.72,.07,1.62),timber,.02)
        for i in range(4):
            cube("Living room book spine",(3.55+i*.10,.90,1.25),(.075,.38,.34),[accent,cream,fabric,rug][i],.012)
    else:
        cube("Dining room rug",(-1.25,.035,.55),(4.1,.07,3.1),rug,.08)
        cube("Kitchen counter base",(3.05,.58,1.30),(1.35,1.16,4.1),dark_wood,.08)
        cube("Kitchen stone worktop",(3.05,1.20,1.30),(1.48,.16,4.25),ceramic,.05)
        cube("Kitchen backsplash",(3.05,1.78,-.72),(1.40,.92,.08),accent,.025)
        cube("Kitchen sink",(3.05,1.31,.30),(.76,.08,.92),steel,.05)
        cylinder("Kitchen tap",(3.05,1.58,-.10),.045,.52,steel,vertices=16)
        cube("Kitchen refrigerator",(3.62,1.08,-2.40),(.92,2.16,1.05),ceramic,.10)
        cube("Kitchen refrigerator door",(3.62,1.10,-2.96),(.82,1.98,.055),cream,.05)
        cube("Kitchen refrigerator handle",(3.28,1.12,-3.02),(.045,.62,.045),steel,.02)
        cube("Dining table top",(-1.30,.98,.75),(2.55,.16,1.55),timber,.08)
        for x in (-2.35,-.25):
            for z in (.15,1.35):
                cube("Dining table leg",(x,.48,z),(.13,.92,.13),dark_wood,.035)
        for x in (-2.35,-.25):
            for z in (-.30,1.80):
                cube("Dining chair seat",(x,.58,z),(.78,.16,.72),accent,.07)
                cube("Dining chair back",(x,1.05,z+.30),(.78,.90,.14),timber,.06)
                for leg_x in (-.28,.28):
                    for leg_z in (-.24,.24):
                        cube("Dining chair leg",(x+leg_x,.28,z+leg_z),(.075,.56,.075),dark_wood,.02)
        cube("Kitchen wall shelf",(3.55,2.25,.55),(.42,.12,1.75),timber,.03)
        for x in (3.42,3.58,3.74):
            cylinder("Kitchen storage jar",(x,2.48,.55),.07,.34,ceramic,vertices=16)
    # Shared ceiling fan, flush-mount lamp and wall clock add domestic scale and detail.
    cylinder("Interior ceiling fan downrod",(0,2.88,0),.035,.28,steel,vertices=12)
    cylinder("Interior ceiling fan hub",(0,2.72,0),.16,.18,brass,vertices=20)
    for angle in (0.0,2.094,4.188):
        blade=cube("Interior ceiling fan blade",(math.cos(angle)*.66,2.72,math.sin(angle)*.66),(.98,.055,.24),timber,.035)
        blade.rotation_euler[1]=-angle
    cylinder("Interior ceiling lamp",(0,3.05,-1.75),.30,.12,lamp,vertices=24)
    cube("Interior wall clock",(0,2.38,3.68),(.56,.56,.08),brass,.06)
    cylinder("Interior wall clock face",(0,2.38,3.62),.22,.035,cream,(math.pi/2,0,0),24)
    export(name)




def dhaka_performance_garage_hero():
    reset()
    concrete = mat("Garage honed concrete",(.22,.25,.28),.12,.72)
    graphite = mat("Garage graphite steel",(.055,.075,.09),.72,.30)
    glass = mat("Garage smoked glazing",(.035,.12,.17),.55,.16)
    amber = mat("Garage amber safety enamel",(.95,.43,.055),.28,.34)
    white = mat("Garage porcelain wall",(.72,.75,.76),.08,.55)
    rubber = mat("Garage tyre rubber",(.025,.03,.035),.02,.88)
    chrome = mat("Garage brushed alloy",(.48,.53,.58),.82,.22)
    led = mat("Garage cool LED",(.42,.78,1.0),.05,.2,(.25,.62,1.0))
    cube("Workshop floor", (0,.12,0),(16,.24,13),concrete,.08)
    cube("Rear workshop wall",(0,3.0,6.25),(16,6,.35),white,.06)
    cube("Left workshop wall",(-7.8,3,0),(.35,6,12.8),graphite,.06)
    cube("Right workshop wall",(7.8,3,0),(.35,6,12.8),graphite,.06)
    cube("Workshop roof",(0,6.0,0),(16,.35,13),graphite,.08)
    cube("Front fascia",(0,5.15,-6.15),(16,1.55,.38),graphite,.06)
    cube("Garage glass front",(0,2.55,-6.18),(13.6,4.6,.10),glass,.025)
    for x in (-6.8,-3.4,0,3.4,6.8):
        cube("Structural facade mullion",(x,2.6,-6.28),(.12,4.75,.16),chrome,.02)
    for x in (-5.2,5.2):
        cube("Lift post",(x,1.55,0),( .24,3.1,.24),amber,.04)
        cube("Lift arm",(x*.55,.55,0),(2.1,.15,.22),chrome,.025)
        cube("Lift top beam",(x,3.1,0),(.3,.18,3.4),graphite,.03)
    for z in (-3.6,3.6):
        cube("Service bay floor stripe",(0,.27,z),(10,.035,.13),amber,.01)
    for x in (-5.8,-3.8,3.8,5.8):
        cube("Ceiling LED strip",(x,5.72,0),(.10,.06,9.8),led,.015)
    for x in (-6.4,6.4):
        cube("Tool cabinet",(x,1.25,3.9),(1.6,2.5,.8),graphite,.05)
        for y in (.55,1.2,1.85):
            cube("Tool drawer",(x, y,3.45),(1.35,.08,.08),chrome,.015)
    for i in range(4):
        cylinder("Tyre stack",(5.0,.55+i*.28,-2.4),.56,.22,rubber,vertices=32)
    cube("Parts counter",(0,1.15,5.55),(5.4,1.2,.8),graphite,.05)
    cube("Parts counter alloy edge",(0,1.78,5.12),(5.5,.08,.08),amber,.02)
    cube("Diagnostic monitor stand",(-2.7,1.35,4.8),(.75,1.5,.65),graphite,.04)
    cube("Diagnostic monitor",(-2.7,2.15,4.78),(.9,.62,.12),glass,.025)
    cube("Ceiling beam",(0,5.5,0),(15,.18,.22),chrome,.03)
    cube("Garage brand sign",(0,4.85,-6.42),(7.4,.68,.12),graphite,.025)
    for x in (-3.2,3.2):
        cube("Brand sign luminous trim",(x,4.85,-6.50),(.05,.54,.04),amber,.01)
    export("Dhaka_Performance_Garage_Hero")


def dhaka_arms_store_hero():
    reset()
    charcoal = mat("Arms store charcoal",(.055,.075,.09),.48,.38)
    wall = mat("Arms store warm plaster",(.48,.43,.35),.04,.72)
    glass = mat("Arms store security glass",(.035,.13,.18),.62,.12)
    brass = mat("Arms store brass trim",(.68,.43,.16),.78,.24)
    wood = mat("Arms store walnut",(.16,.075,.035),.08,.48)
    led = mat("Arms store display lighting",(.96,.69,.32),.08,.22,(.85,.42,.12))
    floor = mat("Arms store stone floor",(.24,.26,.28),.04,.62)
    cube("Retail floor",(0,.12,0),(12,.24,9),floor,.05)
    cube("Retail rear wall",(0,2.25,4.3),(12,4.5,.3),wall,.04)
    cube("Retail side wall",(-5.85,2.25,0),(.3,4.5,8.6),wall,.04)
    cube("Retail side wall",(5.85,2.25,0),(.3,4.5,8.6),wall,.04)
    cube("Retail ceiling",(0,4.55,0),(12,.22,9),charcoal,.04)
    cube("Storefront fascia",(0,4.0,-4.3),(12,1.1,.35),charcoal,.04)
    cube("Front glazing",(0,2.0,-4.35),(11.3,3.8,.10),glass,.02)
    for x in (-5.4,-2.7,0,2.7,5.4):
        cube("Front glass mullion",(x,2.0,-4.43),(.10,3.9,.14),brass,.02)
    for x in (-4.2,4.2):
        cube("Display cabinet base",(x,1.05,2.4),(2.3,2.1,1.0),wood,.04)
        cube("Display cabinet glass",(x,2.05,2.4),(2.25,1.8,.08),glass,.02)
        for y in (1.5,2.15,2.8):
            cube("Display shelf",(x,y,2.0),(2.1,.07,.8),brass,.015)
        cube("Display top light",(x,3.0,2.4),(2.15,.06,.75),led,.015)
    cube("Secure sales counter",(0,1.0,-1.5),(5.2,1.7,.95),wood,.05)
    cube("Counter brass trim",(0,1.85,-1.5),(5.3,.08,1.0),brass,.02)
    cube("Back wall brand panel",(0,3.45,4.08),(5.5,.9,.08),charcoal,.025)
    cube("Back wall sign inset",(0,3.45,4.0),(4.8,.55,.05),brass,.02)
    for x in (-3.0,0,3.0):
        cube("Recessed ceiling light",(x,4.38,0),(.16,.04,5.5),led,.015)
    cube("Entry threshold",(0,.22,-4.52),(3.4,.12,.55),brass,.02)
    export("Dhaka_Arms_Store_Hero")


def dhaka_modern_urban_home_hero():
    reset()
    plaster = mat("Urban home ivory plaster",(.72,.68,.58),.02,.74)
    stone = mat("Urban home slate stone",(.18,.22,.25),.18,.62)
    glass = mat("Urban home blue glass",(.045,.16,.23),.48,.16)
    wood = mat("Urban home teak",(.20,.095,.045),.04,.55)
    metal = mat("Urban home dark bronze",(.11,.13,.15),.76,.28)
    green = mat("Urban home planter foliage",(.045,.24,.12),.02,.85)
    roof = mat("Urban home roof",(.12,.16,.18),.24,.48)
    cube("Home ground slab",(0,.16,0),(12,.32,10),stone,.08)
    cube("Home main volume",(0,5.2,0),(11.4,10,9.4),plaster,.10)
    cube("Ground floor stone plinth",(0,1.0,0),(11.65,1.5,9.65),stone,.06)
    cube("Upper floor cantilever",(0,6.1,-.1),(12.0,.28,9.8),metal,.04)
    cube("Flat roof slab",(0,10.3,0),(12,.38,10),roof,.06)
    for floor_y in (2.6,6.7,8.9):
        for x in (-3.6,0,3.6):
            cube("Tall glazed window",(x,floor_y,-4.78),(2.15,1.75,.08),glass,.025)
            for dx in (-1.1,1.1):
                cube("Window bronze frame",(x+dx,floor_y,-4.86),(.07,1.9,.08),metal,.015)
            cube("Window sill",(x,floor_y-.95,-4.88),(2.3,.10,.16),stone,.02)
    for x in (-4.0,4.0):
        cube("Balcony deck",(x,6.2,-5.1),(3.0,.18,1.0),stone,.035)
        cube("Balcony rail",(x,6.75,-5.52),(3.0,.08,.08),metal,.02)
        for dx in (-1.35,-.9,-.45,0,.45,.9,1.35):
            cube("Balcony baluster",(x+dx,6.48,-5.52),(.045,.52,.045),metal,.01)
    cube("Entrance canopy",(0,3.3,-5.3),(4.8,.18,1.4),wood,.04)
    cube("Entrance door",(0,1.65,-4.84),(1.7,2.8,.10),wood,.035)
    cube("Entry sidelight",(-1.05,1.75,-4.85),(.28,2.55,.08),glass,.02)
    for x in (-4.5,4.5):
        cube("Facade vertical stone pier",(x,5.1,-4.86),(.28,9.7,.22),stone,.04)
    for x in (-4.2,4.2):
        cube("Rooftop planter",(x,10.65,2.4),(2.0,.45,1.3),stone,.06)
        for dx in (-.55,0,.55):
            sphere("Rooftop shrub",(x+dx,11.05,2.4),(.32,.42,.32),green)
    cube("Rooftop pergola beam",(0,11.3,2.0),(8,.16,.16),metal,.025)
    for x in (-3,-1.5,0,1.5,3):
        cube("Pergola slat",(x,11.3,2.0),(.10,.14,3.5),wood,.02)
    cube("Side service window",(5.78,4.0,1.0),(.08,1.5,2.1),glass,.02)
    export("Dhaka_Modern_Urban_Home_Hero")


def heritage_commercial_block():
    reset()
    concrete = mat("Heritage warm limestone",(.56,.48,.36),.04,.78)
    terracotta = mat("Dhaka terracotta ceramic",(.43,.16,.085),.08,.68)
    dark = mat("Deep bronze storefront metal",(.045,.065,.068),.72,.28)
    glass = mat("Low iron storefront glazing",(.025,.105,.13),.38,.16)
    brass = mat("Aged brass trim",(.58,.38,.14),.78,.24)
    cream = mat("Warm signboard enamel",(.88,.72,.43),.12,.48)
    canopy = mat("Deep teal fabric awning",(.025,.22,.20),.05,.88)
    # Five-storey mixed-use Dhaka commercial block; 12 x 18 x 10 m module.
    cube("Heritage_commercial_main_mass",(0,9,0),(12,18,10),concrete,.18)
    cube("Heritage_commercial_ground_podium",(0,1.65,-.10),(12.12,3.30,10.16),dark,.10)
    # Recessed shopfronts, framed glazing, roller shutters and transoms.
    for bay,x in enumerate((-4.0,0.0,4.0)):
        cube("Shopfront_recess",(x,1.62,-5.12),(3.48,2.65,.10),dark,.04)
        cube("Shopfront_glass",(x,1.62,-5.20),(2.78,2.22,.055),glass,.025)
        for dx in (-1.48,1.48):
            cube("Shopfront_bronze_jamb",(x+dx,1.62,-5.27),(.10,2.70,.12),brass,.025)
        cube("Shopfront_transom",(x,2.90,-5.28),(3.02,.12,.12),brass,.025)
        cube("Shopfront_awning",(x,3.12,-5.62),(3.38,.16,.92),canopy,.07)
        for stripe in range(7):
            cube("Awning_seam",(x-1.38+stripe*.46,3.12,-6.09),(.035,.17,.035),cream,.008)
        cube("Shop_sign_panel",(x,3.55,-5.23),(3.22,.48,.14),cream,.045)
        cube("Shop_sign_dark_inset",(x,3.55,-5.32),(2.96,.30,.04),dark,.02)
        # upper floors: deep-set windows, projecting balconies and metal balustrades.
        for floor in range(1,5):
            y=4.2+floor*2.72
            cube("Upper_window_glazing",(x,y,-5.08),(2.25,1.62,.06),glass,.035)
            for dx in (-1.20,1.20):
                cube("Upper_window_pilaster",(x+dx,y,-5.17),(.10,1.86,.12),brass,.025)
            cube("Upper_window_sill",(x,y-.92,-5.23),(2.48,.12,.18),terracotta,.025)
            cube("Balcony_floor",(x,y-1.08,-5.58),(2.85,.16,.88),concrete,.04)
            for rail in range(9):
                rx=x-1.30+rail*.325
                cube("Balcony_iron_baluster",(rx,y-.60,-5.98),(.045,.82,.045),dark,.012)
            cube("Balcony_handrail",(x,y-.18,-5.98),(2.72,.075,.075),brass,.025)
            if (bay+floor)%2==0:
                cube("Split_AC_outdoor_unit",(x+1.52,y-.32,-5.38),(.52,.42,.38),dark,.045)
                for vent in range(5):
                    cube("AC_vent_slats",(x+1.52,y-.46+vent*.055,-5.59),(.36,.018,.02),brass,.004)
        cube("Vertical_terracotta_pier",(x-1.72,10.0,-5.13),(.16,13.4,.20),terracotta,.035)
    # Side elevations and corner pilasters prevent a one-sided facade.
    for side in (-1,1):
        for floor in range(5):
            y=4.0+floor*2.72
            for z in (-3.0,0.0,3.0):
                cube("Side_elevation_window",(side*6.08,y,z),(.06,1.55,1.72),glass,.025)
                cube("Side_window_lintel",(side*6.13,y+.84,z),(.08,.10,1.90),brass,.018)
        cube("Side_corner_pilaster",(side*6.12,9.0,-4.8),(.18,18.0,.22),terracotta,.035)
    # Continuous cornice, parapet, rooftop services and water tank.
    for y in (3.45,6.95,9.68,12.40,15.12,17.82):
        cube("Facade_horizontal_belt",(0,y,-5.15),(12.18,.13,.20),terracotta,.025)
    cube("Roof_cornice",(0,18.18,0),(12.35,.38,10.28),brass,.06)
    cube("Roof_parapet",(0,18.48,0),(12.15,.38,10.08),concrete,.07)
    for x in (-4.1,-2.4):
        for z in (1.4,3.0):
            cube("Water_tank_support",(x,19.18,z),(.14,1.05,.14),dark,.025)
    cylinder("Rooftop_water_tank",(-3.25,19.95,2.2),.82,1.42,mat("Rooftop tank teal polymer",(.035,.18,.19),.12,.5),vertices=32)
    cylinder("Rooftop_water_tank_lid",(-3.25,20.69,2.2),.84,.10,brass,vertices=32)
    cube("Rooftop_service_room",(3.45,19.45,2.6),(2.2,1.9,2.2),terracotta,.08)
    cube("Rooftop_louver",(3.45,19.5,1.45),(1.4,.72,.06),dark,.025)
    # Street-level columns and a sheltered arcade.
    for x in (-5.35,-2.7,0,2.7,5.35):
        cube("Arcade_column",(x,1.70,-4.55),(.24,3.35,.28),brass,.04)
    cube("Arcade_soffit",(0,3.34,-4.80),(12.0,.20,.72),terracotta,.04)
    export("Dhaka_Heritage_Commercial_Block")



def military_tank():
    reset()
    olive=mat("Armoured olive ceramic",(.16,.22,.14),.38,.46)
    dark=mat("Track rubber composite",(.025,.035,.03),.08,.82)
    steel=mat("Gunmetal",(.12,.15,.16),.78,.28)
    glass=mat("Optic glass",(.035,.12,.15),.55,.12)
    cube("Tank lower hull",(0,.92,0),(3.15,1.05,6.1),olive,.28)
    cube("Tank upper glacis",(0,1.55,-.55),(2.85,.55,3.9),olive,.22)
    cube("Tank rear engine deck",(0,1.65,2.15),(2.7,.48,1.35),steel,.16)
    for side in (-1,1):
        cube("Tank continuous track",(side*1.55,.62,0),(.42,.92,6.35),dark,.18)
        for z in range(-5,6):
            cylinder("Track road wheel",(side*1.79,.62,z*.48),.31,.14,steel,(0,0,math.pi/2),24)
        cube("Track outer guard",(side*1.72,1.12,0),(.12,.14,5.8),olive,.05)
        for z in (-2.5,-1.5,-.5,.5,1.5,2.5):
            cube("Track tread cleat",(side*1.80,.62,z),(.08,.12,.28),steel,.025)
    cylinder("Tank turret ring",(0,1.92,-.15),1.28,.25,steel,vertices=48)
    sphere("Tank turret",(0,2.22,-.18),(1.22,.55,1.42),olive,40,24)
    cylinder("Tank main cannon",(0,2.35,-2.05),.16,3.5,steel,(math.pi/2,0,0),32)
    cylinder("Tank muzzle brake",(0,2.35,-3.78),.23,.38,steel,(math.pi/2,0,0),32)
    cube("Tank commander hatch",(.62,2.70,.12),(.62,.16,.72),steel,.08)
    for x in (-.88,.88):
        cube("Tank headlamp",(x,1.45,-3.06),(.28,.18,.08),glass,.04)
    export("Dhaka_Military_Tank")


def military_fighter_jet():
    reset()
    paint=mat("Stealth airframe coating",(.22,.27,.29),.68,.30)
    canopy=mat("Cockpit smoked canopy",(.025,.11,.16),.72,.12)
    dark=mat("Engine titanium",(.055,.07,.08),.88,.24)
    accent=mat("Squadron markings",(.78,.79,.72),.35,.34)
    sphere("Fighter fuselage",(0,1.55,0),(.62,.62,6.8),paint,48,28)
    sphere("Fighter nose",(0,1.55,-6.0),(.34,.34,1.15),paint,40,24)
    sphere("Fighter cockpit canopy",(0,2.05,-2.65),(.48,.38,1.28),canopy,40,24)
    for side in (-1,1):
        wing=cube("Swept delta wing",(side*2.0,1.35,.15),(3.65,.16,3.85),paint,.10)
        wing.rotation_euler.y=side*-.22
        cube("Wingtip stabilizer",(side*3.72,1.42,.95),(.16,.18,1.05),paint,.05)
        cube("Missile pylon",(side*1.85,1.08,-.15),(.18,.20,1.65),dark,.04)
        cylinder("Underwing store",(side*1.85,.96,-.55),.11,1.35,accent,(math.pi/2,0,0),20)
        fin=cube("Vertical tail fin",(side*.38,2.15,4.75),(.12,1.05,1.55),paint,.05)
        fin.rotation_euler.z=side*-.20
    for side in (-1,1):
        cylinder("Jet engine nacelle",(side*.34,1.48,5.25),.29,1.85,dark,(math.pi/2,0,0),32)
        cylinder("Engine exhaust",(side*.34,1.48,6.18),.19,.10,accent,(math.pi/2,0,0),32)
    export("Dhaka_Military_Fighter_Jet")


def military_helicopter():
    reset()
    olive=mat("Helicopter military composite",(.18,.25,.17),.48,.38)
    glass=mat("Armoured cockpit glazing",(.025,.12,.16),.62,.13)
    metal=mat("Rotor and landing gear alloy",(.10,.13,.14),.82,.25)
    sphere("Helicopter fuselage",(0,1.75,0),(1.25,1.05,2.65),olive,40,24)
    sphere("Helicopter nose",(0,1.70,-2.05),(.96,.78,1.25),olive,40,24)
    for side in (-1,1):
        cube("Cockpit side glazing",(side*.83,2.0,-2.35),(.06,.75,1.0),glass,.12)
        cube("Cabin side glazing",(side*1.18,2.0,-.35),(.06,.66,1.05),glass,.10)
        cylinder("Landing skid strut",(side*.78,.78,.1),.07,1.55,metal,(0,0,.18),16)
        cylinder("Landing skid rail",(side*.82,.38,.0),.07,4.6,metal,(math.pi/2,0,0),16)
    cube("Tail boom",(0,1.92,3.25),(.36,.38,3.9),olive,.12)
    cube("Tail fin",(0,2.0,5.12),(.16,1.2,.72),olive,.05)
    cylinder("Tail rotor axle",(.35,2.0,5.0),.09,.75,metal,(0,0,math.pi/2),20)
    for angle in (0,math.pi/2,math.pi,math.pi*1.5):
        blade=cube("Tail rotor blade",(.75,2.0,5.0),(.08,1.25,.14),metal,.035)
        blade.rotation_euler.x=angle
    cylinder("Main rotor mast",(0,2.85,.0),.10,1.25,metal,vertices=24)
    cylinder("Main rotor hub",(0,3.5,0),.28,.18,metal,vertices=24)
    for angle in (0,math.pi/2,math.pi,math.pi*1.5):
        blade=cube("Main rotor blade",(math.cos(angle)*3.0,3.53,math.sin(angle)*3.0),(6.0,.10,.22),metal,.04)
        blade.rotation_euler.y=-angle
    export("Dhaka_Military_Helicopter")


def military_patrol_boat():
    reset()
    hull=mat("Naval hull deep graphite",(.035,.09,.12),.72,.30)
    deck=mat("Naval deck coating",(.19,.25,.25),.38,.48)
    glass=mat("Bridge ballistic glazing",(.025,.12,.17),.65,.12)
    orange=mat("Rescue safety orange",(.92,.34,.06),.22,.36)
    metal=mat("Marine stainless steel",(.52,.60,.62),.82,.22)
    cube("Patrol boat deep hull",(0,.62,0),(3.0,.95,9.2),hull,.30)
    cube("Patrol boat bow",(0,.70,-4.55),(2.3,.78,1.25),hull,.28)
    cube("Patrol boat deck",(0,1.12,0),(2.82,.18,8.3),deck,.10)
    cube("Patrol boat cabin",(0,2.05,-.65),(1.95,1.65,3.0),deck,.16)
    for side in (-1,1):
        cube("Bridge side glazing",(side*.99,2.20,-.65),(.05,.82,1.72),glass,.03)
        cube("Hull safety stripe",(side*1.48,.88,.25),(.06,.18,6.6),orange,.025)
        cylinder("Rail stanchion",(side*1.32,1.65,2.4),.035,1.1,metal,vertices=12)
        cylinder("Rail top",(side*1.32,2.18,2.4),.035,4.0,metal,(math.pi/2,0,0),12)
    cube("Bridge windscreen",(0,2.40,-2.18),(1.55,.68,.06),glass,.04)
    cube("Radar mast",(0,3.25,.10),(.12,1.5,.12),metal,.03)
    cube("Radar crossbar",(0,3.92,.10),(1.45,.08,.16),metal,.03)
    cylinder("Navigation dome",(0,3.25,.15),.24,.36,orange,vertices=24)
    for side in (-1,1):
        cube("Navigation lamp",(side*.82,2.95,-1.9),(.14,.14,.14),orange,.03)
    export("Dhaka_Military_Patrol_Boat")


def emergency_ambulance():
    vehicle("Dhaka_Emergency_Ambulance","microbus",(.88,.88,.82),(1.82,1.02,4.35))
    reset()
    white=mat("Ambulance medical white",(.88,.90,.88),.16,.32)
    red=mat("Emergency red enamel",(.78,.025,.02),.22,.30)
    glass=mat("Emergency light lens",(.03,.10,.15),.42,.18)
    cube("Ambulance body",(0,.0,0),(1.82,1.02,4.35),white,.16)
    cube("Ambulance cabin",(0,.90,-.05),(1.48,.88,2.35),white,.13)
    for side in (-1,1):
        cube("Ambulance red side stripe",(side*.92,.22,0),(.035,.18,3.7),red,.02)
        cube("Ambulance side window",(side*.75,1.0,-.12),(.04,.48,.78),glass,.025)
    cube("Ambulance roof lightbar",(0,1.52,-.25),(1.15,.18,.28),red,.05)
    cube("Ambulance rear doors",(0,.70,2.18),(1.5,.92,.05),white,.05)
    cube("Ambulance medical cross",(0,.92,2.22),(.42,.42,.06),red,.04)
    cube("Ambulance windshield",(0,1.05,-1.25),(1.25,.55,.05),glass,.04)
    export("Dhaka_Emergency_Ambulance")


military_tank()
military_fighter_jet()
military_helicopter()
military_patrol_boat()
emergency_ambulance()

dhaka_performance_garage_hero()
dhaka_arms_store_hero()
dhaka_modern_urban_home_hero()
heritage_commercial_block()

street_furniture_kit()
home_interior_kit("Dhaka_Home_Interior_Bedroom", "bedroom")
home_interior_kit("Dhaka_Home_Interior_Living", "living")
home_interior_kit("Dhaka_Home_Interior_Dining", "dining")
rural_community_hall()
community_clinic()
rural_school()
rural_police_post()
neighbourhood_mosque()
commercial_airliner()
industrial_warehouse()
suburban_townhouse()
lakeside_pavilion()
river_cargo_launch()
fuel_station()
roadside_tea_stall()

rural_road_sign()
story_evidence_case()

vehicle("Traffic_Sedan","sedan",(.055,.20,.43),(1.65,.62,3.0))
vehicle("Traffic_SUV","suv",(.13,.34,.19),(1.78,.76,3.35))
vehicle("Traffic_Microbus","microbus",(.76,.76,.69),(1.82,1.02,4.35))
vehicle("Traffic_CNG","rickshaw",(.05,.40,.24),(1.42,.56,1.95))
vehicle("Traffic_Pickup","pickup",(.68,.56,.35),(1.72,.82,3.85))
vehicle("Traffic_MPV","mpv",(.15,.31,.48),(1.82,.62,3.85))
apartment_block()
office_tower()
streetlight()
traffic_signal()
speed_camera()
bus_stop()
rural_house()
market_stall()
utility_pole()
vehicle("City_Bus","bus",(.08,.34,.52),(3.0,2.7,9.6))
tree()
street_kiosk()
print("WORLD_ASSET_KIT_COMPLETE", len([f for f in os.listdir(OUT) if f.endswith(".glb")]))
