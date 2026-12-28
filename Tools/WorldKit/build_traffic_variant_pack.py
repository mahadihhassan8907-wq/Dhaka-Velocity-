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
 paint=mat(name+"_Metallic_Paint",paint_color,.62,.28); glass=mat(name+"_Tinted_Glass",(.025,.065,.09),.34,.18)
 glass.node_tree.nodes.get("Principled BSDF").inputs["Alpha"].default_value=.30
 glass.surface_render_method="DITHERED"
 rubber=mat(name+"_Tyre_Rubber",(.018,.021,.024),.02,.82); global rim; rim=mat(name+"_Alloy",(.48,.54,.60),.86,.22); black=mat(name+"_Trim",(.025,.03,.034),.18,.44); chrome=mat(name+"_Chrome",(.58,.62,.66),.88,.20); lamp=mat(name+"_LED",(.92,.83,.58),.2,.18,True); red=mat(name+"_Rear_LED",(.72,.018,.012),.15,.22,True)
 upholstery=mat(name+"_Cabin_Leather",(.075,.065,.052),.08,.72)
 carpet=mat(name+"_Cabin_Carpet",(.025,.028,.032),.0,.94)
 dashboard=mat(name+"_Soft_Touch_Dashboard",(.035,.043,.050),.04,.62)
 instrument=mat(name+"_Instrument_Glass",(.008,.018,.026),.18,.16)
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
  medical_white=mat(name+"_Medical_White",(.92,.92,.86),.02,.5)
  box("Medical side stripe",(0,1.0,.0),(width*1.01,.17,length*.70),medical_white,.02)
  box("Red cross",(0,1.32,length*.12),(.46,.46,.045),red,.02)

 # High-detail exterior pass: panel breaks, hardware, lighting internals and wheel finish.
 door_seam=mat(name+"_Panel_Gap",(.008,.011,.014),.12,.58)
 for side in (-1,1):
  # Distinct front/rear door boundaries and flush handles.
  for z in (-length*.12,length*.18):
   box("Laser cut door shutline",(side*width*.505,.72,z),(.012,.47,.018),door_seam,.004)
   box("Flush door handle",(side*width*.515,.94,z-length*.045),(.025,.035,.16),chrome,.012)
  box("Fuel filler flap",(side*width*.512,.83,length*.29),(.018,.18,.20),paint,.025)
  box("Mirror reflective insert",(side*width*.558,1.17,-length*.20),(.012,.075,.13),chrome,.012)
  # Eight machined spokes and a hub on every wheel.
  for wz in (-length*.32,length*.32):
   cx=side*(width*.48+.116)
   for spoke in range(8):
    angle=spoke*math.tau/8.0
    spoke_obj=box("Forged alloy spoke",(cx,.42+math.cos(angle)*.095,wz+math.sin(angle)*.095),(.045,.19,.042),chrome,.012)
    spoke_obj.rotation_euler[0]=angle
   bpy.ops.mesh.primitive_cylinder_add(vertices=32,radius=.075,depth=.235,location=(cx,.42,wz),rotation=(0,math.pi/2,0))
   hub=bpy.context.object; hub.name="Machined wheel centre cap"; hub.data.materials.append(chrome)
   bpy.ops.mesh.primitive_cylinder_add(vertices=48,radius=.245,depth=.025,location=(side*(width*.48+.02),.42,wz),rotation=(0,math.pi/2,0))
   rotor=bpy.context.object; rotor.name="Ventilated brake rotor"; rotor.data.materials.append(mat(name+"_Brake_Steel",(.22,.25,.28),.88,.32))
   box("Brake caliper",(side*(width*.48+.045),.53,wz),(.07,.16,.13),mat(name+"_Brake_Caliper",(.48,.055,.025),.42,.34),.025)
  # Turn indicators, side reflectors and lower rocker trim.
  box("Amber side repeater",(side*width*.516,.78,-length*.25),(.025,.055,.12),lamp,.018)
  box("Rocker panel insert",(side*width*.505,.39,0),(.045,.12,length*.55),black,.025)

 # Hood creases and functional-looking front fascia details.
 for x in (-width*.27,width*.27):
  box("Hood character crease",(x,.945,-length*.34),(.035,.025,length*.22),paint,.012)
 for x in (-width*.28,-width*.14,0,width*.14,width*.28):
  box("Grille vertical vane",(x,.66,-length*.535),(.018,.12,.025),chrome,.006)
 for x in (-width*.36,width*.36):
  box("Parking sensor",(x,.42,-length*.548),(.055,.055,.018),chrome,.018)
  box("Rear parking sensor",(x,.42,length*.548),(.055,.055,.018),chrome,.018)

 # Registration plates, rear reflectors, exhaust tips and wiper blades.
 plate=mat(name+"_Registration_Plate",(.78,.82,.76),.12,.52)
 box("Front registration plate",(0,.48,-length*.548),(width*.30,.12,.025),plate,.012)
 box("Rear registration plate",(0,.48,length*.548),(width*.30,.12,.025),plate,.012)
 for side in (-1,1):
  bpy.ops.mesh.primitive_cylinder_add(vertices=24,radius=.055,depth=.12,location=(side*width*.28,.34,length*.53),rotation=(0,math.pi/2,0))
  tip=bpy.context.object; tip.name="Polished exhaust outlet"; tip.data.materials.append(chrome)
 for side in (-1,1):
  blade=box("Windshield wiper blade",(side*.28,1.04,-length*.31),(.035,.025,.48),black,.012)
  blade.rotation_euler[1]=side*.12

 # Cabin architecture: transparent glazing reveals a layered, named interior
 # that can be inspected, animated and upgraded independently in the runtime.
 floor=box("Cabin_Floor_Pan", (0,.56,cab_z), (width*.76,.075,cab_len*.90),carpet,.025)
 dash_z=-length*.07-cab_len*.43
 box("Full_Width_Dashboard",(0,1.04,dash_z),(width*.76,.22,.34),dashboard,.055)
 box("Instrument_Cluster_Housing",(-width*.25,1.20,dash_z-.035),(.56,.20,.10),black,.025)
 box("Digital_Instrument_Display",(-width*.25,1.205,dash_z-.09),(.38,.12,.025),instrument,.012)
 box("Centre_Infotainment_Display",(0,1.22,dash_z-.035),(.40,.25,.055),instrument,.018)
 box("Centre_Console",(0,.77,dash_z+cab_len*.36),(.42,.16,.72),black,.035)
 box("Gear_Selector_Base",(0,.88,dash_z+cab_len*.25),(.20,.12,.22),dashboard,.025)
 box("Gear_Selector_Lever",(0,1.02,dash_z+cab_len*.25),(.045,.22,.045),chrome,.018)
 # Front bucket seats with sculpted bolsters and headrests.
 for side in (-1,1):
  sx=side*width*.235
  seat_z=dash_z+cab_len*.53
  box("Front_Seat_Cushion",(sx,.77,seat_z),(.54,.18,.62),upholstery,.10)
  back=box("Front_Seat_Backrest",(sx,1.12,seat_z+.23),(.54,.72,.20),upholstery,.10)
  box("Front_Seat_Headrest",(sx,1.57,seat_z+.29),(.34,.24,.19),upholstery,.075)
  for edge in (-1,1):
   box("Seat_Side_Bolster",(sx+edge*.235,1.14,seat_z+.23),(.075,.58,.22),black,.035)
  # Visible three-point seat belt webbing and latch.
  belt=box("Seat_Belt_Webbing",(sx+side*.19,1.18,seat_z+.20),(.035,.48,.035),mat(name+"_Seatbelt_Webbing",(.12,.13,.14),.02,.78),.012)
  belt.rotation_euler[1]=side*.34
  box("Seat_Belt_Buckle",(sx-side*.16,.91,seat_z-.08),(.075,.08,.055),chrome,.018)
 # Steering wheel, hub and three spokes; front-facing driver position.
 bpy.ops.mesh.primitive_torus_add(major_radius=.205,minor_radius=.022,major_segments=48,minor_segments=12,location=(-width*.25,1.18,dash_z-.18))
 steering=bpy.context.object; steering.name="Steering_Wheel_Rim"; steering.data.materials.append(black)
 box("Steering_Wheel_Hub",(-width*.25,1.18,dash_z-.18),(.13,.13,.055),chrome,.035)
 for angle in (0.0,2.094,4.188):
  spoke=box("Steering_Wheel_Spoke",(-width*.25+math.cos(angle)*.095,1.18+math.sin(angle)*.095,dash_z-.18),(.025,.18,.035),chrome,.012)
  spoke.rotation_euler[2]=angle
 # Door cards, window switches, speaker grilles and inner handles.
 for side in (-1,1):
  box("Interior_Door_Card",(side*width*.365,.82,cab_z),(.075,.48,cab_len*.70),upholstery,.035)
  box("Interior_Door_Armrest",(side*width*.37,.99,cab_z),(.11,.09,.58),dashboard,.025)
  box("Interior_Door_Handle",(side*width*.38,1.07,cab_z-cab_len*.18),(.045,.045,.16),chrome,.012)
  for speaker_i in range(3):
   box("Door_Speaker_Grille",(side*width*.405,.66,cab_z+speaker_i*.12),(.018,.16,.10),black,.025)
 # Roof lining, sun visors, rear-view mirror and footwell pedals.
 box("Headliner",(0,1.60,cab_z),(width*.70,.055,cab_len*.78),upholstery,.025)
 box("Rear_View_Mirror",(0,1.48,dash_z-.23),(.22,.075,.045),black,.025)
 for pedal_i in range(3):
  box("Driver_Pedal",(-width*.25+pedal_i*.10,.68,dash_z+.15),(.075,.035,.13),chrome,.012)
 if kind=="bus":
  # Additional passenger seats, grab rails and overhead luggage racks.
  for row in range(4):
   z=cab_z+row*1.55
   if z>length*.37: continue
   for side in (-1,1):
    sx=side*width*.25
    box("Bus_Passenger_Seat_Base",(sx,.78,z),(.62,.16,.62),upholstery,.07)
    box("Bus_Passenger_Seat_Back",(sx,1.12,z+.23),(.62,.70,.18),upholstery,.07)
    box("Bus_Overhead_Luggage_Rack",(side*width*.31,1.82,z),(.28,.08,.92),black,.025)
  for side in (-1,1):
   for rail_z in (-cab_len*.25,cab_len*.18):
    bpy.ops.mesh.primitive_cylinder_add(vertices=16,radius=.025,depth=1.45,location=(side*width*.28,1.72,rail_z))
    rail=bpy.context.object; rail.name="Bus_Overhead_Grab_Rail"; rail.data.materials.append(chrome)
 if kind=="truck":
  box("Truck_Utility_Dashboard",(0,1.05,dash_z),(width*.74,.24,.42),dashboard,.06)
  box("Truck_Centre_Transmission_Tunnel",(0,.82,cab_z+.35),(.48,.30,.85),black,.04)
 if kind=="rickshaw":
  box("Rickshaw_Passenger_Bench",(0,.94,cab_z+cab_len*.32),(width*.78,.18,.72),upholstery,.07)
  box("Rickshaw_Backrest",(0,1.25,cab_z+cab_len*.43),(width*.78,.48,.12),upholstery,.06)
  bpy.ops.mesh.primitive_torus_add(major_radius=.20,minor_radius=.025,major_segments=32,minor_segments=10,location=(0,1.34,-length*.38),rotation=(math.pi/2,0,0))
  handle=bpy.context.object; handle.name="Rickshaw_Handlebar"; handle.data.materials.append(chrome)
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
