import bpy, math, os
ROOT=os.getcwd()
OUT=os.path.join(ROOT,"Assets","DhakaVelocity_Super3D_SportSedan_Optimized.glb")
os.makedirs(os.path.dirname(OUT),exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)

def material(name,color,metal=0.0,rough=.35,emission=None):
 m=bpy.data.materials.new(name); m.diffuse_color=(*color,1); m.use_nodes=True
 p=m.node_tree.nodes.get("Principled BSDF"); p.inputs["Base Color"].default_value=(*color,1); p.inputs["Metallic"].default_value=metal; p.inputs["Roughness"].default_value=rough
 if emission: p.inputs["Emission Color"].default_value=(*emission,1); p.inputs["Emission Strength"].default_value=1.8
 return m
paint=material("Velocity deep metallic blue",(.025,.16,.38),.78,.22); glass=material("Smoked laminated glass",(.008,.025,.04),.3,.12); rubber=material("Performance tire rubber",(.012,.014,.017),0,.78); alloy=material("Diamond cut forged alloy",(.48,.56,.64),.88,.2); dark=material("Graphite trim",(.025,.032,.04),.55,.28); chrome=material("Satin chrome",(.55,.62,.68),.9,.19); red=material("LED tail light",(.72,.012,.018),.2,.18,(.9,.008,.012)); white=material("LED headlight",(.72,.86,1),.2,.15,(.65,.82,1)); interior=material("Cabin charcoal",(.035,.042,.05),.05,.55)

def cube(name,pos,size,mat,bevel=.05):
 bpy.ops.mesh.primitive_cube_add(size=1,location=pos); o=bpy.context.object; o.name=name; o.dimensions=size; bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
 if bevel:
  b=o.modifiers.new("Soft automotive edges","BEVEL"); b.width=bevel; b.segments=3; o.modifiers.new("Weighted normals","WEIGHTED_NORMAL")
 o.data.materials.append(mat); return o
def sphere(name,pos,scale,mat):
 bpy.ops.mesh.primitive_uv_sphere_add(segments=24,ring_count=12,location=pos); o=bpy.context.object; o.name=name; o.scale=scale; bpy.ops.object.transform_apply(location=False,rotation=False,scale=True); o.data.materials.append(mat); return o
# Sculpted full-height body shell with tapered front and rear shoulders
sections=[(-2.18,.78,.38,.78),(-1.82,.94,.38,.91),(-1.1,.97,.38,.94),(0,.96,.38,.91),(1.2,.92,.38,.91),(1.86,.84,.38,.84),(2.18,.72,.38,.72)]
v=[]
for y,w,lo,hi in sections: v += [(-w,y,lo),(w,y,lo),(-w,y,hi),(w,y,hi)]
faces=[]
for i in range(len(sections)-1):
 a=i*4;b=a+4; faces += [(a,b,b+1,a+1),(a+2,a+3,b+3,b+2),(a,a+2,b+2,b),(a+1,b+1,b+3,a+3)]
faces += [(0,1,3,2),(24,26,27,25)]
me=bpy.data.meshes.new("Sculpted shell"); me.from_pydata(v,[],faces); me.materials.append(paint); shell=bpy.data.objects.new("Sculpted body shell",me); bpy.context.collection.objects.link(shell)
b=shell.modifiers.new("Rounded stamped panels","BEVEL"); b.width=.045; b.segments=3; shell.modifiers.new("Body normals","WEIGHTED_NORMAL")
cube("Hood center sculpt",(0,1.22,.91),(1.5,1.2,.10),paint,.10); cube("Rear deck sculpt",(0,-1.72,.88),(1.5,.72,.10),paint,.09)
cube("Front splitter",(0,2.12,.32),(1.8,.2,.10),dark); cube("Rear diffuser",(0,-2.12,.32),(1.72,.2,.12),dark)
cube("Front bumper",(0,2.03,.49),(1.88,.16,.22),paint); cube("Rear bumper",(0,-2.03,.49),(1.84,.16,.22),paint)
# Cabin, glass, pillars, mirrors, handles and side skirts
cube("Roof",(0,-.12,1.48),(1.42,1.58,.15),paint,.12)
w=cube("Windshield",(0,.78,1.24),(1.34,.07,.57),glass,.04); w.rotation_euler[0]=math.radians(-18)
w=cube("Rear windshield",(0,-1.02,1.22),(1.30,.07,.52),glass,.04); w.rotation_euler[0]=math.radians(18)
for s in (-1,1):
 x=s*.745
 cube("Side glass front "+str(s),(x,.37,1.25),(.04,.78,.48),glass,.025); cube("Side glass rear "+str(s),(x,-.56,1.25),(.04,.72,.48),glass,.025)
 p=cube("A pillar "+str(s),(s*.68,.77,1.22),(.075,.12,.62),paint,.025); p.rotation_euler[0]=math.radians(-18)
 cube("B pillar "+str(s),(x,-.10,1.25),(.07,.09,.52),dark,.02)
 p=cube("C pillar "+str(s),(s*.68,-.91,1.20),(.075,.13,.60),paint,.025); p.rotation_euler[0]=math.radians(18)
 cube("Side skirt "+str(s),(s*.92,0,.38),(.12,2.55,.16),dark,.04); cube("Door handle "+str(s),(s*.98,-.12,.82),(.035,.22,.04),chrome,.015)
 sphere("Mirror "+str(s),(s*.92,.73,1.08),(.16,.20,.10),dark)
# Integrated performance rear wing: swept supports and continuous aerofoil.
for s in (-1, 1):
 p=cube("Rear wing support "+str(s),(s*.55,-1.82,1.12),(.10,.30,.34),dark,.045)
 p.rotation_euler[0]=math.radians(-8)
wing=cube("Rear wing",(0,-1.92,1.31),(1.72,.34,.105),paint,.075)
wing.rotation_euler[0]=math.radians(-4)
cube("Rear wing carbon underside",(0,-1.92,1.255),(1.58,.30,.035),dark,.025)
# Grille, lighting, lower aero details and cockpit
cube("Front grille",(0,2.205,.61),(.92,.045,.22),dark,.035)
for z in (.55,.61,.67): cube("Grille slat "+str(z),(0,2.232,z),(.72,.012,.012),chrome,.004)
for s in (-1,1):
 cube("LED headlamp "+str(s),(s*.62,2.13,.77),(.47,.07,.14),white,.04)
cube("Rear LED lamp",(0,-2.205,.76),(1.18,.07,.15),red,.045)
cube("Exhaust tip "+str(s),(s*.58,-2.16,.32),(.17,.15,.09),chrome,.03)
cube("Hood vent "+str(s),(s*.52,1.35,.98),(.12,.42,.025),dark,.012)
cube("Dashboard",(0,.60,1.02),(1.2,.34,.14),interior,.04)
for s in (-1,1):
 cube("Front sport seat "+str(s),(s*.34,.12,1.02),(.38,.42,.50),interior,.07)
 cube("Rear sport seat "+str(s),(s*.34,-.72,.98),(.38,.38,.42),interior,.06)
# Sculpted wheel-arch lips follow the tyre radius instead of square cut-outs.
def wheel_arch(name, side, axle_y):
 curve_data=bpy.data.curves.new(name,"CURVE"); curve_data.dimensions="3D"; curve_data.bevel_depth=.055; curve_data.bevel_resolution=3
 spline=curve_data.splines.new("POLY"); count=25; spline.points.add(count-1)
 for i in range(count):
  angle=math.pi*i/(count-1)
  yy=axle_y+math.cos(angle)*.405
  zz=.39+math.sin(angle)*.405
  spline.points[i].co=(side*.965,yy,zz,1.0)
 obj=bpy.data.objects.new(name,curve_data); bpy.context.collection.objects.link(obj); obj.data.materials.append(paint)
for side in (-1,1):
 wheel_arch("Front sculpted wheel arch "+str(side),side,1.36)
 wheel_arch("Rear sculpted wheel arch "+str(side),side,-1.36)
# One authored right-rear wheel; Godot mirrors it to four independent pivots.
cx,cy,cz=1.0,-1.36,.39
def torus(name,major,minor,x,mat):
 bpy.ops.mesh.primitive_torus_add(major_segments=48,minor_segments=12,major_radius=major,minor_radius=minor,location=(x,cy,cz),rotation=(0,math.pi/2,0)); o=bpy.context.object; o.name=name; o.data.materials.append(mat); return o
torus("Rubber performance tire",.275,.105,cx,rubber); torus("Forged alloy rim",.205,.025,cx+.105,alloy)
bpy.ops.mesh.primitive_cylinder_add(vertices=32,radius=.105,depth=.18,location=(cx+.12,cy,cz),rotation=(0,math.pi/2,0)); o=bpy.context.object; o.name="Wheel hub"; o.data.materials.append(chrome)
bpy.ops.mesh.primitive_cylinder_add(vertices=48,radius=.205,depth=.035,location=(cx+.045,cy,cz),rotation=(0,math.pi/2,0)); o=bpy.context.object; o.name="Ventilated brake rotor"; o.data.materials.append(dark)
sp=[]
for i in range(10):
 a=2*math.pi*i/10; y=cy+math.cos(a)*.135; z=cz+math.sin(a)*.135
 o=cube("spoke_piece",(cx+.145,y,z),(.045,.19,.035),alloy,.012); o.rotation_euler[0]=a; sp.append(o)
bpy.ops.object.select_all(action="DESELECT")
for o in sp:o.select_set(True)
bpy.context.view_layer.objects.active=sp[0]; bpy.ops.object.join(); sp[0].name="Forged spoke"
bpy.ops.object.select_all(action="DESELECT")
for o in bpy.context.scene.objects:
 if o.type=="MESH": o.select_set(True)
bpy.context.view_layer.objects.active=shell
bpy.ops.export_scene.gltf(filepath=OUT,export_format="GLB",use_selection=True,export_apply=True)
print("GENERATED_HIGH_DETAIL_VELOCITY_SEDAN",OUT,os.path.getsize(OUT))
for s in (-1,1):
 cube("LED headlamp "+str(s),(s*.62,2.13,.77),(.47,.07,.14),white,.04)
 cube("Exhaust tip "+str(s),(s*.58,-2.16,.32),(.17,.15,.09),chrome,.03)
 cube("Hood vent "+str(s),(s*.52,1.35,.98),(.12,.42,.025),dark,.012)
cube("Rear LED lamp",(0,-2.205,.76),(1.18,.07,.15),red,.045)