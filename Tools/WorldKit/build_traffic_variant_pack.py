import bpy, math, os
from mathutils import Vector
ROOT=os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT=os.path.join(ROOT,"Assets","WorldKit")
os.makedirs(OUT,exist_ok=True)

def mat(name,color,metal=0.0,rough=.5,emission=False):
 m=bpy.data.materials.new(name); m.diffuse_color=(*color,1); m.use_nodes=True
 p=m.node_tree.nodes.get("Principled BSDF"); p.inputs["Base Color"].default_value=(*color,1); p.inputs["Metallic"].default_value=metal; p.inputs["Roughness"].default_value=rough
 if emission:
  p.inputs["Emission Color"].default_value=(*color,1); p.inputs["Emission Strength"].default_value=1.8
 return m
def box(name,loc,dim,ma,bevel=.06):
 bpy.ops.mesh.primitive_cube_add(size=1,location=loc); o=bpy.context.object; o.name=name; o.dimensions=dim; bpy.ops.object.transform_apply(location=False,rotation=False,scale=True); o.data.materials.append(ma)
 if bevel:
  b=o.modifiers.new("Body panel edge radii","BEVEL"); b.width=bevel; b.segments=3; o.modifiers.new("Weighted normals","WEIGHTED_NORMAL")
 return o
def wheel(loc,ma):
 bpy.ops.mesh.primitive_cylinder_add(vertices=32,radius=.34,depth=.20,location=loc,rotation=(0,math.pi/2,0)); o=bpy.context.object; o.name="Alloy tyre"; o.data.materials.append(ma)
 b=o.modifiers.new("Tyre shoulder","BEVEL"); b.width=.045; b.segments=3
 bpy.ops.mesh.primitive_cylinder_add(vertices=32,radius=.19,depth=.215,location=loc,rotation=(0,math.pi/2,0)); r=bpy.context.object; r.name="Machined alloy rim"; r.data.materials.append(rim)
def vehicle(name,paint_color,kind):
 bpy.ops.object.select_all(action="SELECT"); bpy.ops.object.delete(use_global=False)
 paint=mat(name+"_Metallic_Paint",paint_color,.62,.28); glass=mat(name+"_Tinted_Glass",(.025,.065,.09),.34,.18); rubber=mat(name+"_Tyre_Rubber",(.018,.021,.024),.02,.82); global rim; rim=mat(name+"_Alloy",(.48,.54,.60),.86,.22); black=mat(name+"_Trim",(.025,.03,.034),.18,.44); chrome=mat(name+"_Chrome",(.58,.62,.66),.88,.20); lamp=mat(name+"_LED",(.92,.83,.58),.2,.18,True); red=mat(name+"_Rear_LED",(.72,.018,.012),.15,.22,True)
 length,width,height=4.25,1.82,1.30
 if kind=="coupe": length,width,height=4.45,1.90,1.20
 if kind=="suv": length,width,height=4.65,1.98,1.72
 if kind=="bus": length,width,height=9.2,2.48,3.1
 if kind=="van": length,width,height=5.2,1.95,2.05
 if kind=="truck": length,width,height=7.4,2.25,2.45
 if kind=="rickshaw": length,width,height=2.55,1.35,1.75
 box("Lower unibody",(0,.64,0),(width,.58,length),paint,.13)
 box("Beltline side sculpt",(0,.86,-.02),(width*1.01,.18,length*.78),paint,.08)
 cab_len=length*.42 if kind not in ("bus","van","truck") else length*.58
 cab_h=height*.54
 cab_z=-length*.07
 box("Glazed cabin",(0,.64+height*.46,cab_z),(width*.83,cab_h,cab_len),glass,.12)
 box("Roof panel",(0,.64+height*.46+cab_h*.49,cab_z),(width*.86,.12,cab_len*.96),paint,.08)
 for side in (-1,1):
  box("Window pillar",(side*width*.405,.64+height*.53,cab_z),(0.075,cab_h*.95,cab_len*.95),black,.018)
  box("Side sill",(side*width*.48,.48,0),(.09,.16,length*.72),black,.025)
  for z in (-length*.32,length*.32):
   wheel((side*width*.48,.42,z),rubber)
  box("Wing mirror",(side*width*.53,1.17,-length*.20),(.18,.12,.22),black,.04)
  box("Headlamp",(side*width*.36,.76,-length*.505),(.36,.16,.055),lamp,.045)
  box("Tail lamp",(side*width*.36,.75,length*.505),(.30,.18,.06),red,.035)
 box("Front grille",(0,.64,-length*.507),(width*.42,.22,.055),black,.025)
 box("Chrome grille bar",(0,.67,-length*.54),(width*.30,.035,.018),chrome,.01)
 box("Front bumper",(0,.39,-length*.51),(width*.94,.15,.16),black,.04)
 box("Rear bumper",(0,.39,length*.51),(width*.94,.15,.16),black,.04)
 if kind in ("suv","truck"):
  for side in (-1,1): box("Roof rail",(side*width*.39,1.64,0),(.06,.07,length*.64),chrome,.025)
 if kind=="bus":
  for z in range(-3,4):
   for side in (-1,1): box("Passenger side window",(side*width*.505,1.95,z*1.12),(.035,.72,.86),glass,.025)
 if kind=="van":
  box("Cargo rear door",(0,1.12,length*.48),(width*.78,.95,.035),paint,.04)
 if kind=="truck":
  box("Cargo bed",(0,1.05,length*.23),(width*.94,.42,length*.42),black,.04)
 if kind=="rickshaw":
  box("Passenger canopy",(0,1.75,.12),(width*1.12,.12,length*.52),paint,.06)
  box("Open passenger cabin",(0,1.16,.22),(width*.9,.08,length*.45),black,.03)
 if kind=="police":
  box("Lightbar base",(0,1.55,-.03),(.72,.08,.22),black,.025)
  box("Red beacon",(-.23,1.64,-.03),(.22,.11,.18),red,.025)
  box("Blue beacon",(.23,1.64,-.03),(.22,.11,.18),mat(name+"_BlueBeacon",(.015,.12,.95),.1,.2,True),.025)
 if kind=="ambulance":
  box("Medical side stripe",(side*.0,1.0,.0),(width*1.01,.17,length*.70),mat(name+"_Medical_White",(.92,.92,.86),.02,.5),.02)
  box("Red cross",(0,1.32,length*.12),(.46,.46,.045),red,.02)
 bpy.ops.object.select_all(action="SELECT")
 bpy.ops.export_scene.gltf(filepath=os.path.join(OUT,name+".glb"),export_format="GLB",use_selection=True,export_apply=True)
 print("GENERATED_VARIANT_VEHICLE",name)
def main():
 specs=[
 ("Traffic_Taxi_Sedan",(.86,.66,.08),"sedan"),
 ("Traffic_Sport_Coupe",(.68,.035,.025),"coupe"),
 ("Traffic_Luxury_SUV",(.045,.075,.12),"suv"),
 ("Traffic_Police_Cruiser",(.025,.045,.08),"police"),
 ("Traffic_Ambulance",(.86,.88,.82),"ambulance"),
 ("Traffic_City_Bus",(.10,.34,.62),"bus"),
 ("Traffic_Delivery_Van",(.78,.78,.72),"van"),
 ("Traffic_Rickshaw",(.08,.40,.20),"rickshaw"),
 ("Traffic_Electric_Hatchback",(.04,.42,.48),"sedan"),
 ("Traffic_Heavy_Truck",(.34,.37,.39),"truck")]
 for spec in specs: vehicle(*spec)
 print("TRAFFIC_VARIANT_PACK_COMPLETE")
main()
