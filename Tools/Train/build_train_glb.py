import bpy, math, os, random
from mathutils import Vector
ROOT=os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT=os.path.join(ROOT,"Assets","Train","DhakaVelocity_Regional_Train.glb")
os.makedirs(os.path.dirname(OUT),exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)

def mat(name,color,metal=0.0,rough=.4,emission=None):
 m=bpy.data.materials.new(name); m.diffuse_color=(*color,1); m.use_nodes=True
 p=m.node_tree.nodes.get("Principled BSDF"); p.inputs["Base Color"].default_value=(*color,1); p.inputs["Metallic"].default_value=metal; p.inputs["Roughness"].default_value=rough
 if emission: p.inputs["Emission Color"].default_value=(*emission,1); p.inputs["Emission Strength"].default_value=2.0
 # Embedded deterministic micro-albedo for visible painted/metal surface breakup.
 img=bpy.data.images.new(name+"_PBR_Albedo",width=64,height=64,alpha=False)
 rng=random.Random(sum(ord(c) for c in name)); pixels=[]
 for y in range(64):
  for x in range(64):
   g=rng.uniform(.94,1.06); pixels.extend((min(1,max(0,color[0]*g)),min(1,max(0,color[1]*g)),min(1,max(0,color[2]*g)),1))
 img.pixels[:]=pixels; img.pack()
 tex=m.node_tree.nodes.new("ShaderNodeTexImage"); tex.image=img; tex.label="Packed micro-surface albedo"
 m.node_tree.links.new(tex.outputs["Color"],p.inputs["Base Color"])
 return m

blue=mat("Dhaka rail deep teal enamel",(.035,.20,.29),.72,.25)
cream=mat("Warm ivory upper body",(.78,.79,.73),.18,.34)
glass=mat("Smoked laminated blue glass",(.012,.065,.085),.58,.16)
steel=mat("Brushed stainless steel",(.42,.49,.53),.88,.23)
dark=mat("Graphite underframe",(.018,.025,.031),.5,.48)
rubber=mat("Rail wheel rubber steel",(.045,.05,.055),.25,.58)
gold=mat("Dhaka amber accent",(.95,.53,.08),.62,.28)
red=mat("Rear red LED",(.55,.008,.006),.2,.18,(.9,.005,.002))
white=mat("Headlamp LED",(.75,.86,1),.15,.18,(.65,.82,1))
seat=mat("Passenger seat fabric",(.045,.15,.18),.05,.82)
interior=mat("Cabin warm interior",(.12,.14,.14),.05,.7)

def cube(name,loc,dim,ma,bevel=.03):
 loc=(loc[0],loc[1],loc[2]+active_offset); bpy.ops.mesh.primitive_cube_add(size=1,location=loc); o=bpy.context.object; o.name=name; o.dimensions=dim; bpy.ops.object.transform_apply(location=False,rotation=False,scale=True); o.data.materials.append(ma)
 if bevel:
  b=o.modifiers.new("Manufactured edge radii","BEVEL"); b.width=bevel; b.segments=3; o.modifiers.new("Weighted corner normals","WEIGHTED_NORMAL")
 return o
def cyl(name,loc,r,depth,ma,rot=(0,0,0),verts=32):
 loc=(loc[0],loc[1],loc[2]+active_offset); bpy.ops.mesh.primitive_cylinder_add(vertices=verts,radius=r,depth=depth,location=loc,rotation=rot); o=bpy.context.object; o.name=name; o.data.materials.append(ma); b=o.modifiers.new("Machined rim edges","BEVEL"); b.width=.025; b.segments=2; o.modifiers.new("Weighted normals","WEIGHTED_NORMAL"); return o
def torus(name,loc,major,minor,ma,rot=(math.pi/2,0,0)):
 loc=(loc[0],loc[1],loc[2]+active_offset); bpy.ops.mesh.primitive_torus_add(major_segments=32,minor_segments=10,major_radius=major,minor_radius=minor,location=loc,rotation=rot); o=bpy.context.object; o.name=name; o.data.materials.append(ma); return o

root=bpy.data.objects.new("DhakaVelocity_Regional_Train_Consist",None); bpy.context.collection.objects.link(root)
active_offset=0.0
for ci in range(4):
 z=-ci*17.0
 active_offset=z
 car=bpy.data.objects.new("Train_Carriage_%02d"%ci,None); bpy.context.collection.objects.link(car); car.parent=root; car.location=(0,0,z)
 cube("Carriage_lower_shell",(0,1.35,0),(3.12,1.65,15.7),blue,.18)
 cube("Carriage_upper_shell",(0,2.72,0),(3.08,1.12,15.65),cream,.16)
 cube("Carriage_roof",(0,3.36,0),(3.18,.20,15.85),blue,.09)
 cube("Carriage_waist_gold_line",(0,.83,0),(3.16,.12,15.72),gold,.025)
 cube("Carriage_underframe",(0,.30,0),(2.92,.48,15.2),dark,.07)
 # Continuous side glazing, frames and mullions.
 for side in (-1,1):
  for wi in range(6):
   zz=-6.0+wi*2.4
   cube("Passenger_window",(side*1.555,2.38,zz),(.045,.92,1.72),glass,.045)
   for zzoff in (-.91,.91):
    cube("Window_vertical_gasket",(side*1.58,2.38,zz+zzoff),(.055,.98,.055),steel,.012)
  for zz in (-7.2,-4.8,-2.4,0,2.4,4.8,7.2):
   cube("Structural_window_pillar",(side*1.56,2.35,zz),(.13,1.18,.10),blue,.025)
  # Four sliding door bays per carriage, detailed leaf rails and glazing.
  for dz in (-5.0,5.0):
   saved_offset=active_offset; active_offset=0.0
   pivot=bpy.data.objects.new("Passenger_Door_Left" if side<0 else "Passenger_Door_Right",None); bpy.context.collection.objects.link(pivot); pivot.parent=car; pivot.location=(side*1.57,1.72,dz)
   cube("Door_Glass",(0,.64,0),(.045,1.22,1.0),glass,.025).parent=pivot
   for x in (-.53,.53): cube("Door_frame",(0,.64,x),(.07,1.32,.07),steel,.012).parent=pivot
   cube("Door_top_rail",(0,1.31,0),(.08,.07,1.12),steel,.012).parent=pivot
   cube("Door_bottom_rail",(0,-.02,0),(.08,.07,1.12),steel,.012).parent=pivot
   cube("Door_warning_yellow",(side*-.012,.11,0),(.012,.06,1.0),gold,.008).parent=pivot
   active_offset=saved_offset
 # Seats, grab rails, ceiling panels and passenger silhouettes.
 for side in (-1,1):
  for zz in (-5.2,-2.6,0,2.6,5.2):
   cube("Passenger_seat_cushion",(side*.72,1.08,zz),(.66,.17,.78),seat,.08)
   cube("Passenger_seat_back",(side*1.03,1.42,zz),(.12,.66,.78),seat,.06)
  for zz in (-6.4,-3.2,0,3.2,6.4):
   cyl("Ceiling_grab_pole",(side*.72,2.78,zz),.025,.72,steel,rot=(math.pi/2,0,0))
 # Bogies and realistic wheelsets.
 for bogie_z in (-5.45,5.45):
  cube("Bogie_frame",(0,.38,bogie_z),(2.55,.34,2.15),steel,.10)
  for side in (-1,1):
   x=side*1.48
   cyl("Rail_wheel",(x,.52,bogie_z-.72),.46,.20,rubber,rot=(0,0,math.pi/2))
   cyl("Rail_wheel",(x,.52,bogie_z+.72),.46,.20,rubber,rot=(0,0,math.pi/2))
   cyl("Wheel_hub",(x+side*.12,.52,bogie_z-.72),.19,.04,gold,rot=(0,0,math.pi/2))
   cyl("Wheel_hub",(x+side*.12,.52,bogie_z+.72),.19,.04,gold,rot=(0,0,math.pi/2))
  cube("Bogie_suspension",(0,.78,bogie_z),(2.45,.12,1.8),dark,.04)
 # Underbody equipment boxes, coupler, brake pipes and roof HVAC.
 for zz in (-4.1,0,4.1):
  cube("Underbody_equipment",(0,.12,zz),(1.55,.34,1.1),dark,.07)
  cube("Roof_air_conditioner",(0,3.50,zz),(1.35,.18,1.45),steel,.07)
 cube("Inter_car_coupler",(0,.58,8.0),(.58,.32,.72),steel,.08)
 # End fascia lights and windshield.
 cube("Front_end_face",(0,2.0,7.88),(2.85,2.35,.12),blue,.08)
 cube("Front_windscreen",(0,2.62,7.96),(1.55,.78,.035),glass,.06)
 for side in (-1,1):
  cube("Front_headlamp",(side*.98,1.45,7.97),(.34,.26,.07),white,.05)
  cube("Rear_tail_lamp",(side*.98,1.45,-7.97),(.28,.22,.07),red,.04)
 cube("Destination_display",(0,3.04,8.0),(1.5,.22,.045),dark,.025)
 # Localized amber line/reflectors.
 for side in (-1,1):
  for zz in range(-7,8,2):
   cube("Side_reflector",(side*1.59,.94,float(zz)),(.035,.10,.22),gold,.015)
# Join mesh parts by material while retaining door pivot empties for animation.
for ma in list(bpy.data.materials):
 group=[o for o in bpy.context.scene.objects if o.type=="MESH" and ma in list(o.data.materials) and not (o.parent and o.parent.name.startswith("Passenger_Door"))]
 if len(group)>1:
  bpy.ops.object.select_all(action="DESELECT")
  for o in group:o.select_set(True)
  bpy.context.view_layer.objects.active=group[0]; bpy.ops.object.join(); bpy.context.object.name="TrainMesh_"+ma.name.replace(" ","_")
# parent joined meshes to corresponding carriage by nearest original parent is lost after join; place as world geometry within root.
# Export entire assembled consist; animation pivots remain separate as their own door leaf objects.
bpy.ops.object.select_all(action="DESELECT")
for o in bpy.context.scene.objects:
 if o.type in {"MESH","EMPTY"}: o.select_set(True)
bpy.context.view_layer.objects.active=root
bpy.ops.export_scene.gltf(filepath=OUT,export_format="GLB",use_selection=True,export_apply=True)
print("GENERATED_DHAKA_VELOCITY_TRAIN_GLb",OUT,os.path.getsize(OUT))
