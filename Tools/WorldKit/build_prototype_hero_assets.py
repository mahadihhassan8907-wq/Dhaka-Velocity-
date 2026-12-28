import bpy, math, os, random
from mathutils import Vector
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from pbr4k_materials import apply_4k_pbr

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "Assets", "WorldKit")
os.makedirs(OUT, exist_ok=True)
random.seed(271226)

def clear():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    for block in list(bpy.data.materials):
        bpy.data.materials.remove(block)

def material(name, color, metallic=0.0, rough=0.68):
    m = bpy.data.materials.new(name)
    m.diffuse_color = (*color, 1.0)
    m.use_nodes = True
    n = m.node_tree.nodes
    p = n.get("Principled BSDF")
    p.inputs["Base Color"].default_value = (*color, 1.0)
    p.inputs["Metallic"].default_value = metallic
    p.inputs["Roughness"].default_value = rough
    noise = n.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = 38.0
    noise.inputs["Detail"].default_value = 4.0
    noise.inputs["Roughness"].default_value = 0.72
    ramp = n.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.22
    ramp.color_ramp.elements[0].color = (*(c*0.78 for c in color), 1.0)
    ramp.color_ramp.elements[1].position = 0.78
    ramp.color_ramp.elements[1].color = (*(min(1.0,c*1.18) for c in color), 1.0)
    bump = n.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.16
    bump.inputs["Distance"].default_value = 0.035
    links = m.node_tree.links
    links.new(noise.outputs["Fac"], ramp.inputs["Fac"])
    links.new(ramp.outputs["Color"], p.inputs["Base Color"])
    links.new(noise.outputs["Fac"], bump.inputs["Height"])
    links.new(bump.outputs["Normal"], p.inputs["Normal"])
    apply_4k_pbr(m)
    return m

def uv(name, loc, scale, mat, seg=32, rings=20):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=seg, ring_count=rings, location=loc)
    o=bpy.context.object; o.name=name; o.scale=scale; o.data.materials.append(mat)
    for f in o.data.polygons: f.use_smooth=True
    return o

def cube(name, loc, scale, mat, bevel=0.04):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc)
    o=bpy.context.object; o.name=name; o.dimensions=scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    o.data.materials.append(mat)
    if bevel:
        b=o.modifiers.new("Manufactured soft edge", "BEVEL"); b.width=bevel; b.segments=3
        o.modifiers.new("Weighted normals", "WEIGHTED_NORMAL")
    return o

def limb(name, a, b, radius, mat, vertices=20):
    mid=(Vector(a)+Vector(b))*0.5; direction=Vector(b)-Vector(a)
    bpy.ops.mesh.primitive_cylinder_add(vertices=vertices, radius=radius, depth=direction.length, location=mid)
    o=bpy.context.object; o.name=name; o.rotation_mode="QUATERNION"; o.rotation_quaternion=direction.to_track_quat("Z","Y")
    o.data.materials.append(mat)
    bevel=o.modifiers.new("Rounded joint transitions","BEVEL"); bevel.width=min(radius*0.35,direction.length*0.12); bevel.segments=3
    o.modifiers.new("Weighted normals","WEIGHTED_NORMAL")
    return o

def export(name):
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT,name+".glb"), export_format="GLB", use_selection=True, export_apply=True)
    print("GENERATED_PROTOTYPE_HERO_ASSET", name)

def animal(name, coat, accent, kind):
    clear()
    fur=material(name+"_Coat",coat,0.0,0.86); detail=material(name+"_Accent",accent,0.0,0.74)
    black=material(name+"_Eyes",(.012,.018,.021),0.05,0.18); nose=material(name+"_Nose",(.10,.055,.04),0.0,0.42)
    if kind=="lizard":
        uv("Torso",(0,.38,0),(.23,.20,.62),fur,40,24)
        uv("Neck",(0,.40,-.48),(.16,.14,.25),detail)
        uv("Head",(0,.43,-.70),(.19,.13,.25),fur)
        for side in (-1,1):
            for z in (-.36,.30):
                limb("Splayed limb",(side*.12,.34,z),(side*.34,.16,z+(-.10 if z<0 else .08)),.065,fur)
            uv("Eye",(side*.12,.50,-.76),(.045,.035,.05),black,20,12)
        limb("Tapered tail",(0,.37,.43),(0,.22,1.10),.09,fur,24)
        for i in range(7):
            uv("Dorsal scale",(0,.57,.35-i*.12),(.035,.035,.045),detail,16,10)
    elif kind=="fish":
        uv("Body",(0,0,0),(.22,.23,.62),fur,40,28)
        uv("Head",(0,.01,-.42),(.18,.18,.22),detail)
        uv("Tail peduncle",(0,0,.52),(.10,.11,.22),fur)
        uv("Tail fin",(0,0,.78),(.035,.24,.27),detail)
        uv("Dorsal fin",(0,.22,.04),(.035,.13,.30),detail)
        uv("Pectoral fin",(.20,-.03,-.05),(.035,.16,.25),detail).rotation_euler[1]=-.3
        for side in (-1,1):
            uv("Eye",(side*.16,.07,-.35),(.035,.035,.035),black,20,12)
            uv("Gill",(side*.17,.0,-.16),(.018,.12,.13),detail)
    else:
        body_len=.72 if kind=="dog" else .48
        uv("Ribcage",(0,.48,0),(.27,.30,body_len*.62),fur,40,28)
        uv("Haunch",(0,.43,.30),(.25,.27,.28),detail)
        uv("Neck",(0,.60,-.31),(.17,.22,.22),fur)
        uv("Head",(0,.73,-.48),(.19,.19,.22),fur)
        uv("Muzzle",(0,.66,-.66),(.12,.09,.16),detail)
        uv("Nose",(0,.70,-.78),(.055,.045,.05),nose,20,12)
        for side in (-1,1):
            uv("Eye",(side*.145,.79,-.60),(.035,.04,.035),black,20,12)
            if kind=="cat":
                uv("Ear",(side*.11,.94,-.48),(.065,.14,.055),detail,20,12)
            elif kind=="dog":
                uv("Ear",(side*.17,.85,-.48),(.08,.13,.07),detail,20,12)
            for z in (-.28,.34):
                limb("Upper leg",(side*.16,.43,z),(side*.18,.20,z-.04),.075,fur)
                uv("Paw",(side*.18,.12,z-.06),(.09,.07,.12),detail,20,12)
        if kind=="dog":
            limb("Tail",(0,.52,.45),(0,.82,.78),.055,fur)
        else:
            limb("Tail",(0,.48,.40),(0,.52,.92),.035,fur)
            uv("Chest patch",(0,.52,-.43),(.10,.13,.045),detail)
    # Species-specific silhouette and surface-detail pass.
    if kind == "lizard":
        for row in range(3):
            for i in range(11):
                z = -.42 + i*.105
                x = (row-1)*.105
                uv("Lizard_Overlapping_Scale", (x,.565,z),(.038,.018,.052),detail,12,8)
        for side in (-1,1):
            for toe in range(4):
                limb("Lizard_Toe_Claw",(side*.30,.16,-.36+toe*.08),(side*(.38+toe*.012),.12,-.40+toe*.08),.018,detail,12)
        for i in range(8):
            z=.42+i*.075
            uv("Lizard_Tail_Keel_Scale",(0,.30,z),(.045,.035,.06),detail,12,8)
    elif kind == "fish":
        for side in (-1,1):
            for row in range(4):
                for i in range(8):
                    z=-.30+i*.105
                    y=-.08+row*.085
                    uv("Fish_Overlapping_Scale",(side*(.19-row*.012),y,z),(.025,.035,.045),detail,12,8)
            for gill in range(3):
                limb("Fish_Gill_Ridge",(side*.17,.10,-.24+gill*.075),(side*.19,.0,-.24+gill*.075),.012,fur,12)
            limb("Fish_Pectoral_Fin_Ray",(side*.18,-.02,-.05),(side*.33,-.12,.05),.012,detail,12)
            uv("Fish_Reflective_Eye_Ring",(side*.165,.075,-.35),(.047,.045,.047),detail,20,12)
        uv("Fish_Mouth",(0,.01,-.625),(.055,.045,.025),nose,16,10)
    else:
        # Individual coat tufts, whiskers, paw pads and claws break up the
        # primitive body silhouette and create readable species detail.
        for i in range(9):
            z=-.28+i*.085
            uv("Coat_Ridge_Tuft",(0,.72,z),(.045,.06,.075),detail,12,8)
        for side in (-1,1):
            for whisker in range(3):
                limb("Muzzle_Whisker",(side*.08,.68,-.63),(side*(.22+whisker*.025),.69-whisker*.025,-.67),.006,detail,10)
            for z in (-.28,.34):
                uv("Paw_Pad",(side*.18,.145,z-.06),(.065,.022,.075),nose,16,10)
                for claw in range(3):
                    limb("Paw_Claw",(side*.18+(claw-1)*.035,.14,z-.10),(side*.18+(claw-1)*.04,.11,z-.15),.010,black,10)
                uv("Shoulder_Fur_Tuft",(side*.23,.57,z),(.055,.08,.09),detail,12,8)
        if kind == "dog":
            bpy.ops.mesh.primitive_torus_add(major_radius=.18,minor_radius=.025,major_segments=32,minor_segments=10,location=(0,.60,-.31),rotation=(math.pi/2,0,0))
            collar=bpy.context.object; collar.name="Dog_Collar"; collar.data.materials.append(detail)
            cube("Dog_Collar_Tag",(0,.56,-.48),(.075,.10,.035),nose,.012)
        else:
            for side in (-1,1):
                for stripe in range(3):
                    uv("Cat_Tabby_Stripe",(side*.18,.59,-.20+stripe*.16),(.018,.10,.045),detail,12,8)
    export(name)

def bird(name, body_color, wing_color, beak_color):
    clear()
    body=material(name+"_Feathers",body_color,0.0,.78); wing=material(name+"_FlightFeathers",wing_color,0.0,.82)
    beak=material(name+"_Beak",beak_color,0.0,.5); eye=material(name+"_Eye",(.008,.012,.014),0.0,.15)
    uv("Breast",(0,0,0),(.17,.19,.38),body)
    uv("Head",(0,.10,-.28),(.14,.14,.16),body)
    uv("Beak",(0,.07,-.46),(.045,.045,.14),beak,20,12)
    for side in (-1,1):
        wing_obj=uv("Wing",(side*.24,-.01,.01),(.34,.045,.16),wing,32,16)
        wing_obj.rotation_euler[1]=side*.12
        for j in range(4):
            feather=uv("Primary feather",(side*(.34+j*.035),-.025,.10+j*.065),(.12,.025,.055),wing,20,12)
            feather.rotation_euler[1]=side*.22
        uv("Eye",(side*.105,.17,-.32),(.022,.022,.022),eye,16,10)
    uv("Tail",(0,-.02,.40),(.12,.035,.22),wing)
    # Layered primaries, secondaries, covert feathers and articulated-looking
    # feet provide a richer bird silhouette for the existing wing animation.
    for side in (-1,1):
        for feather_i in range(8):
            x=side*(.20+feather_i*.045)
            feather=uv("Wing_Primary_Feather",(x,-.035,.10+feather_i*.018),(.12,.022,.045),wing,20,12)
            feather.rotation_euler[1]=side*(.16+feather_i*.018)
        for feather_i in range(5):
            uv("Wing_Covert_Feather",(side*(.13+feather_i*.045),.018,-.02),(.075,.022,.05),body,16,10)
        limb("Bird_Tarsus",(side*.075,-.02,.24),(side*.075,-.12,.38),.018,beak,12)
        for toe in range(3):
            limb("Bird_Talon",(side*.075,-.12,.38),(side*(.075+(toe-1)*.065),-.18,.46),.012,beak,10)
        uv("Bird_Eye_Ring",(side*.105,.17,-.32),(.032,.028,.032),wing,16,10)
    for feather_i in range(5):
        tail=uv("Tail_Individual_Feather",((feather_i-2)*.045,-.015,.48),(.035,.025,.25),wing,16,10)
        tail.rotation_euler[1]=(feather_i-2)*.09
    export(name)

def human(name, uniform_color, vest_color, helmet_color, role):
    clear()
    cloth=material(name+"_Uniform",uniform_color,0.0,.82); vest=material(name+"_Vest",vest_color,.05,.76)
    skin=material(name+"_Skin",(.48,.31,.22),0.0,.68); boots=material(name+"_BootLeather",(.035,.028,.022),.02,.52)
    metal=material(name+"_Hardware",(.22,.25,.23),.62,.32); helmet=material(name+"_Helmet",helmet_color,.08,.54)
    cube("Torso",(0,1.20,0),(.58,.66,.30),cloth,.13)
    cube("Tactical vest",(0,1.26,-.18),(.52,.48,.12),vest,.055)
    for x in (-.17,0,.17):
        cube("Utility pouch",(x,1.18,-.255),(.12,.13,.055),metal,.018)
    uv("Head",(0,1.78,0),(.20,.25,.19),skin)
    if role != "civilian":
        uv("Helmet shell",(0,1.98,.01),(.24,.15,.23),helmet)
        cube("Helmet front rim",(0,1.91,-.18),(.32,.045,.12),helmet,.025)
    else:
        uv("Hair cap",(0,1.96,.015),(.22,.13,.21),helmet)
    uv("Left eye",(-.075,1.80,-.17),(.025,.022,.018),boots,16,10)
    uv("Right eye",(.075,1.80,-.17),(.025,.022,.018),boots,16,10)
    limb("Neck",(0,1.52,0),(0,1.62,0),.075,skin)
    for side in (-1,1):
        limb("Upper arm",(side*.30,1.43,0),(side*.39,1.12,-.02),.105,cloth)
        limb("Forearm",(side*.39,1.12,-.02),(side*.36,.91,-.12),.085,cloth)
        uv("Glove",(side*.36,.88,-.13),(.085,.075,.08),boots)
        limb("Thigh",(side*.16,.88,0),(side*.17,.48,0),.13,cloth)
        limb("Shin",(side*.17,.48,0),(side*.17,.13,-.02),.095,cloth)
        cube("Boot",(side*.17,.08,-.09),(.19,.14,.34),boots,.035)
        cube("Knee pad",(side*.17,.52,-.11),(.19,.16,.08),vest,.025)
    cube("Belt",(0,.91,-.01),(.57,.09,.34),boots,.025)
    if role=="police":
        cube("Chest badge",(-.17,1.40,-.25),(.10,.12,.025),metal,.012)
        cube("Radio",( .22,1.45,-.23),(.10,.16,.08),boots,.015)
    elif role=="military":
        cube("Shoulder insignia",(.28,1.46,-.03),(.12,.09,.06),metal,.018)
        cube("Radio",(-.22,1.44,-.22),(.10,.16,.08),boots,.015)
    else:
        cube("ID lanyard",(0,1.38,-.245),(.035,.20,.025),metal,.01)
        cube("Crossbody bag",(.42,.93,.02),(.20,.25,.16),boots,.045)
    # Tactical/police uniform construction: seam piping, MOLLE rows, straps,
    # radio hardware, elbow/knee protection and boot lace detail.
    for y in (1.10,1.22,1.34):
        cube("Vest_MOLLE_Webbing",(0,y,-.255),(.46,.025,.025),metal,.008)
    for side in (-1,1):
        cube("Shoulder_Seam_Piping",(side*.285,1.43,-.03),(.035,.34,.035),metal,.012)
        cube("Elbow_Protective_Pad",(side*.40,1.12,-.04),(.19,.16,.10),vest,.025)
        cube("Knee_Protective_Pad",(side*.17,.51,-.11),(.21,.17,.09),vest,.025)
        for lace in range(4):
            cube("Boot_Lace",(side*.17,.12-lace*.012,-.265),(.13,.012,.018),metal,.004)
    cube("Chest_Utility_Radio_Antenna",(.24,1.53,-.18),(.018,.30,.018),metal,.006)
    cube("Helmet_Chin_Straps",(0,1.78,-.16),(.035,.22,.035),boots,.008)
    uv("Nose",(0,1.78,-.195),(.035,.055,.045),skin,16,10)
    cube("Mouth_Line",(0,1.70,-.188),(.075,.012,.012),boots,.004)
    for side in (-1,1):
        uv("Ear",(side*.20,1.78,0),(.035,.065,.045),skin,16,10)
    export(name)

def civilian(name, shirt_color, trouser_color, hair_color, skin_color, style):
    clear()
    shirt=material(name+"_Shirt",shirt_color,0.0,.82)
    trousers=material(name+"_Trousers",trouser_color,0.0,.84)
    hair=material(name+"_Hair",hair_color,0.0,.9)
    skin=material(name+"_Skin",skin_color,0.0,.7)
    shoes=material(name+"_Shoes",(.035,.032,.03),.02,.55)
    accent=material(name+"_Accessories",(.12,.15,.17),.12,.6)
    cube("Torso",(0,1.20,0),(.54,.65,.29),shirt,.13)
    uv("Head",(0,1.76,0),(.19,.24,.18),skin)
    uv("Hair",(0,1.94,.025),(.205,.13,.19),hair)
    uv("Left eye",(-.07,1.79,-.16),(.022,.022,.018),shoes,16,10)
    uv("Right eye",(.07,1.79,-.16),(.022,.022,.018),shoes,16,10)
    limb("Neck",(0,1.50,0),(0,1.59,0),.065,skin)
    for side in (-1,1):
        limb("Upper arm",(side*.28,1.42,0),(side*.35,1.12,-.02),.09,shirt)
        limb("Forearm",(side*.35,1.12,-.02),(side*.34,.91,-.08),.075,skin)
        uv("Hand",(side*.34,.89,-.08),(.06,.07,.06),skin)
        limb("Thigh",(side*.14,.88,0),(side*.15,.48,0),.12,trousers)
        limb("Shin",(side*.15,.48,0),(side*.15,.13,-.02),.085,trousers)
        cube("Shoe",(side*.15,.07,-.09),(.18,.13,.32),shoes,.035)
    cube("Waistband",(0,.91,0),(.54,.09,.30),accent,.025)
    if style=="office":
        cube("Blazer lapel left",(-.12,1.38,-.16),(.12,.30,.035),accent,.02)
        cube("Blazer lapel right",(.12,1.38,-.16),(.12,.30,.035),accent,.02)
        cube("Shoulder handbag",(.40,.96,.02),(.22,.25,.16),accent,.045)
        limb("Bag strap",(.25,1.48,-.05),(.40,.91,-.08),.025,accent)
    else:
        cube("High visibility vest",(0,1.24,-.17),(.48,.36,.045),accent,.035)
        cube("Reflective strip",(0,1.25,-.198),(.46,.045,.018),material(name+"_Reflective",(.86,.68,.12),.18,.3),.008)
        cube("Work belt",(0,.93,-.01),(.56,.07,.31),shoes,.02)
        cube("Tool pouch",(.23,.99,-.18),(.13,.14,.07),accent,.02)
    # Add visible garment seams, cuff stitching, finger separation, facial
    # features and hair locks to distinguish close-up civilian silhouettes.
    for side in (-1,1):
        uv("Ear_Detail",(side*.19,1.77,0),(.035,.06,.04),skin,16,10)
        uv("Iris",(side*.07,1.79,-.181),(.010,.009,.010),accent,12,8)
        limb("Eyebrow",(side*.11,1.84,-.18),(side*.025,1.85,-.18),.012,hair,12)
        limb("Finger_Detail",(side*.34,.89,-.13),(side*.34,.81,-.16),.018,skin,10)
        cube("Sleeve_Cuff",(side*.33,1.01,-.02),(.19,.07,.19),accent,.02)
        cube("Trouser_Stitch_Line",(side*.15,.55,-.09),(.012,.36,.012),accent,.004)
    uv("Nose",(0,1.76,-.195),(.035,.05,.045),skin,16,10)
    cube("Mouth_Line",(0,1.68,-.181),(.065,.012,.012),accent,.004)
    for seam_y in (1.08,1.18,1.30):
        cube("Shirt_Stitch_Line",(0,seam_y,-.151),(.42,.012,.012),accent,.004)
    export(name)

def cockpit():
    clear()
    leather=material("Cabin_Leather",(.045,.055,.062),.02,.56); trim=material("Cabin_Trim",(.12,.14,.16),.48,.3)
    screen=material("Instrument_Display",(.015,.075,.10),.15,.22); glass=material("Glass",(.035,.07,.085),.3,.16)
    cube("Dashboard",(0,1.03,-.72),(1.8,.28,.38),trim,.10)
    cube("Instrument_cluster",(0,1.22,-.82),(.68,.24,.12),leather,.06)
    cube("Infotainment_screen",(0,1.24,-.54),(.48,.25,.035),screen,.025)
    cube("Center_console",(0,.68,-.16),(.48,.25,.72),trim,.08)
    for x in (-.48,.48):
        cube("Seat_base",(x,.48,.15),(.52,.24,.58),leather,.10)
        cube("Seat_back",(x,1.00,.38),(.54,.88,.25),leather,.12)
        cube("Head_rest",(x,1.54,.43),(.32,.22,.20),leather,.07)
        cube("Door_card",(x*1.72,.91,.0),(.12,.72,.82),leather,.06)
    bpy.ops.mesh.primitive_torus_add(major_radius=.24,minor_radius=.035,major_segments=48,minor_segments=12,location=(-.50,1.05,-.45),rotation=(math.radians(68),0,0))
    bpy.context.object.name="Steering_Wheel"; bpy.context.object.data.materials.append(leather)
    cube("Pedal_box",(-.48,.35,-.78),(.35,.30,.16),trim,.035)
    cube("Glovebox",(0,.84,-.86),(.56,.19,.06),leather,.03)
    export("Vehicle_Cockpit_Interior")

def main():
    animal("Wildlife_Street_Dog",(.42,.23,.11),(.68,.43,.22),"dog")
    animal("Wildlife_Park_Cat",(.40,.34,.24),(.78,.70,.55),"cat")
    animal("Wildlife_Monitor_Lizard",(.12,.20,.10),(.28,.36,.18),"lizard")
    animal("Wildlife_River_Fish",(.22,.34,.38),(.58,.43,.25),"fish")
    bird("Wildlife_Crow",(.045,.055,.065),(.018,.024,.03),(.10,.08,.05))
    bird("Wildlife_Kite",(.35,.22,.13),(.16,.10,.06),(.55,.36,.16))
    bird("Wildlife_Egret",(.88,.88,.82),(.72,.76,.74),(.78,.52,.14))
    bird("Wildlife_Kingfisher",(.025,.28,.34),(.03,.12,.20),(.95,.38,.04))
    human("Character_Military_Guard",(.18,.25,.17),(.075,.10,.075),(.15,.20,.14),"military")
    human("Character_Police_Officer",(.035,.07,.15),(.025,.035,.08),(.03,.05,.11),"police")
    human("Character_Civilian_Pedestrian",(.22,.12,.08),(.14,.16,.18),(.20,.14,.10),"civilian")
    civilian("Character_Civilian_Pedestrian_Office",(.22,.30,.46),(.12,.13,.16),(.035,.025,.02),(.58,.38,.27),"office")
    civilian("Character_Civilian_Pedestrian_Worker",(.88,.48,.06),(.16,.18,.20),(.045,.032,.025),(.50,.32,.22),"worker")
    cockpit()
    print("PROTOTYPE_HERO_ASSET_PACK_COMPLETE")
main()
