import bpy, math, os
from mathutils import Vector
ROOT=os.getcwd()
OUT=os.path.join(ROOT,"Assets","DhakaVelocity_Super3D_SportSedan_Optimized.glb")
os.makedirs(os.path.dirname(OUT),exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)

def material(name,color,metal=0.0,rough=.35,emission=None):
 m=bpy.data.materials.new(name); m.diffuse_color=(*color,1); m.use_nodes=True
 nodes=m.node_tree.nodes; links=m.node_tree.links
 p=nodes.get("Principled BSDF"); p.inputs["Metallic"].default_value=metal; p.inputs["Roughness"].default_value=rough
 p.inputs["Base Color"].default_value=(*color,1)
 # Packed 128px deterministic automotive microflake / surface grain map.
 import random, zlib
 rng=random.Random(zlib.crc32(name.encode("utf-8")))
 image=bpy.data.images.new(name+" PBR Albedo Detail",width=128,height=128,alpha=False)
 pixels=[]
 for y in range(128):
  for x in range(128):
   u=2.0*math.pi*x/128.0; v=2.0*math.pi*y/128.0
   broad=math.sin(3.0*u)*math.sin(4.0*v)*0.012
   flake=rng.uniform(-0.012,0.012)
   factor=1.0+broad+flake
   pixels.extend((max(0.0,min(1.0,channel*factor)) for channel in color)); pixels.append(1.0)
 image.pixels[:]=pixels; image.pack()
 tex=nodes.new("ShaderNodeTexImage"); tex.image=image; tex.label="Packed automotive micro-surface detail"
 links.new(tex.outputs["Color"],p.inputs["Base Color"])
 if rough>=0.5 and emission is None:
  normal_image=bpy.data.images.new(name+" PBR Normal Detail",width=128,height=128,alpha=False)
  normal_pixels=[]
  for y in range(128):
   for x in range(128):
    u=2.0*math.pi*x/128.0; v=2.0*math.pi*y/128.0
    nx=-0.018*math.cos(7.0*u)*math.sin(6.0*v); ny=0.018*math.sin(7.0*u)*math.cos(6.0*v)
    length=math.sqrt(nx*nx+ny*ny+1.0)
    normal_pixels.extend((0.5+nx/length*0.5,0.5+ny/length*0.5,0.5+1.0/length*0.5,1.0))
  normal_image.pixels[:]=normal_pixels; normal_image.colorspace_settings.name="Non-Color"; normal_image.pack()
  normal_tex=nodes.new("ShaderNodeTexImage"); normal_tex.image=normal_image; normal_tex.label="Packed fine normal detail"
  normal_map=nodes.new("ShaderNodeNormalMap"); normal_map.inputs["Strength"].default_value=0.28
  links.new(normal_tex.outputs["Color"],normal_map.inputs["Color"]); links.new(normal_map.outputs["Normal"],p.inputs["Normal"])
 if emission: p.inputs["Emission Color"].default_value=(*emission,1); p.inputs["Emission Strength"].default_value=1.8
 return m
paint=material("Velocity deep metallic blue",(.025,.16,.38),.78,.22); glass=material("Deep blue tinted automotive glass",(.025,.055,.09),.0,.72); rubber=material("Performance tire rubber",(.012,.014,.017),0,.78); alloy=material("Diamond cut forged alloy",(.48,.56,.64),.88,.2); dark=material("Graphite trim",(.025,.032,.04),.55,.28); chrome=material("Satin chrome",(.55,.62,.68),.9,.19); red=material("LED tail light",(.72,.012,.018),.2,.18,(.9,.008,.012)); white=material("LED headlight lens",(.22,.34,.52),.25,.24,(.035,.075,.14)); interior=material("Cabin charcoal",(.035,.042,.05),.05,.55)

def cube(name,pos,size,mat,bevel=.05):
 bpy.ops.mesh.primitive_cube_add(size=1,location=pos); o=bpy.context.object; o.name=name; o.dimensions=size; bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
 if bevel:
  b=o.modifiers.new("Soft automotive edges","BEVEL"); b.width=bevel; b.segments=3; o.modifiers.new("Weighted normals","WEIGHTED_NORMAL")
 o.data.materials.append(mat); return o
def sphere(name,pos,scale,mat):
 bpy.ops.mesh.primitive_uv_sphere_add(segments=24,ring_count=12,location=pos); o=bpy.context.object; o.name=name; o.scale=scale; bpy.ops.object.transform_apply(location=False,rotation=False,scale=True); o.data.materials.append(mat); return o
# Smooth, aerodynamic body loft: rounded shoulders, narrower bumpers and a low nose.
def loft_body(name, stations, mat, segments=20):
    verts=[]; faces=[]
    for y,w,zc,rz in stations:
        for k in range(segments):
            a=2*math.pi*k/segments
            verts.append((w*math.cos(a),y,zc+rz*math.sin(a)))
    for j in range(len(stations)-1):
        for k in range(segments):
            a=j*segments+k; b=j*segments+(k+1)%segments
            faces.append((a,b,b+segments,a+segments))
    faces.append(tuple(range(segments-1,-1,-1)))
    base=(len(stations)-1)*segments
    faces.append(tuple(base+k for k in range(segments)))
    mesh=bpy.data.meshes.new(name+" mesh"); mesh.from_pydata(verts,[],faces); mesh.materials.append(mat)
    obj=bpy.data.objects.new(name,mesh); bpy.context.collection.objects.link(obj)
    for p in mesh.polygons: p.use_smooth=True
    obj.modifiers.new("Precision body normals","WEIGHTED_NORMAL")
    return obj

shell=loft_body("Sculpted body shell",[
    (-2.20,.72,.57,.32),(-2.02,.86,.59,.40),(-1.65,.94,.60,.44),
    (-1.10,.98,.60,.46),(0,.99,.60,.46),(1.10,.96,.59,.44),
    (1.72,.90,.57,.40),(2.08,.80,.54,.34),(2.22,.68,.52,.27)
],paint)
# Subtle hood and deck surfaces follow the body instead of sitting as thick boxes.
cube("Hood center sculpt",(0,1.25,.865),(1.30,.92,.025),paint,.16)
cube("Rear deck sculpt",(0,-1.72,.835),(1.28,.48,.025),paint,.14)
cube("Front splitter",(0,2.12,.31),(1.82,.20,.085),dark,.055)
cube("Rear diffuser",(0,-2.12,.30),(1.72,.20,.10),dark,.055)
cube("Front bumper",(0,2.04,.48),(1.82,.13,.18),paint,.065)
cube("Rear bumper",(0,-2.04,.47),(1.78,.13,.18),paint,.065)

# Thin roof skin only. The cabin sides are glazing, not a solid oval shell.
def roof_skin():
    verts=[]; faces=[]
    stations=[(-1.00,.49,1.285),(-.82,.55,1.34),(-.42,.585,1.37),(.18,.59,1.37),(.58,.55,1.34),(.80,.49,1.295)]
    for y,w,z in stations:
        verts.extend([(-w,y,z-.045),(-w*.72,y,z-.012),(0,y,z),(w*.72,y,z-.012),(w,y,z-.045)])
    for j in range(len(stations)-1):
        for k in range(4):
            q=j*5+k; faces.append((q,q+1,q+6,q+5))
    mesh=bpy.data.meshes.new("Fastback roof skin mesh"); mesh.from_pydata(verts,[],faces); mesh.materials.append(paint)
    obj=bpy.data.objects.new("Fastback roof skin",mesh); bpy.context.collection.objects.link(obj)
    solid=obj.modifiers.new("Roof panel thickness","SOLIDIFY"); solid.thickness=.035
    bevel=obj.modifiers.new("Soft roof edges","BEVEL"); bevel.width=.025; bevel.segments=3
    for p in mesh.polygons: p.use_smooth=True
    return obj
cabin=roof_skin()

def glass_panel(name, verts):
    mesh=bpy.data.meshes.new(name+" mesh")
    mesh.from_pydata(verts,[],[tuple(range(len(verts)))])
    # Explicitly orient each single-sided glass panel toward the exterior.
    # Incorrect winding made the windscreen and one side of the cabin disappear in GLB renders.
    mesh.update()
    if name == "Windshield":
        facing=Vector((0,1,0))
    elif name == "Rear windshield":
        facing=Vector((0,-1,0))
    elif name.endswith("-1"):
        facing=Vector((-1,0,0))
    else:
        facing=Vector((1,0,0))
    if mesh.polygons and mesh.polygons[0].normal.dot(facing) < 0:
        mesh.polygons[0].flip()
        mesh.update()
    mesh.materials.append(glass)
    obj=bpy.data.objects.new(name,mesh); bpy.context.collection.objects.link(obj)
    solid=obj.modifiers.new("Laminated glass thickness","SOLIDIFY"); solid.thickness=.012
    bevel=obj.modifiers.new("Soft glass edges","BEVEL"); bevel.width=.012; bevel.segments=2
    return obj

# Full-height side windows with a visible lower edge above the beltline.
for side in (-1,1):
    x=side*.575
    glass_panel("Front side glass "+str(side),[
        (side*.82,.72,.865),(side*.50,.78,1.335),(side*.56,-.02,1.315),(side*.82,-.08,.865)
    ])
    glass_panel("Rear side glass "+str(side),[
        (side*.82,-.08,.865),(side*.56,-.02,1.315),(side*.52,-.88,1.30),(side*.80,-1.05,.855)
    ])
    # Pillars are built directly between the matching glass corners so they
    # cannot float away from the sloped side glazing after GLB export.
    def glass_pillar(label, a, b, width):
        start=Vector(a); end=Vector(b); delta=end-start
        beam=cube(label,(start+end)*.5,(width,.052,delta.length),dark,.012)
        beam.rotation_mode="QUATERNION"
        beam.rotation_quaternion=Vector((0,0,1)).rotation_difference(delta.normalized())
        return beam
    glass_pillar("A pillar "+str(side),(side*.82,.72,.865),(side*.50,.78,1.335),.042)
    glass_pillar("C pillar "+str(side),(side*.80,-1.05,.855),(side*.52,-.88,1.30),.042)
    glass_pillar("B pillar "+str(side),(side*.82,-.08,.865),(side*.56,-.02,1.315),.038)
    cube("Side skirt "+str(side),(side*.91,0,.38),(.10,2.45,.12),dark,.045)
    cube("Front door handle "+str(side),(side*.965,.30,.78),(.025,.16,.035),chrome,.012)
    cube("Rear door handle "+str(side),(side*.965,-.62,.78),(.025,.16,.035),chrome,.012)
    cube("B-pillar door seam "+str(side),(side*.958,-.08,.61),(.012,.012,.39),dark,.004)
    sphere("Mirror "+str(side),(side*.77,.70,1.105),(.10,.13,.065),dark)

# Sloped front and rear windshields, joined to the roof and dashboard.
glass_panel("Windshield",[
    (-.88,.95,1.015),(.88,.95,1.015),(.50,.78,1.335),(-.50,.78,1.335)
])
glass_panel("Rear windshield",[
    (-.88,-1.12,1.005),(.88,-1.12,1.005),(.52,-.88,1.30),(-.52,-.88,1.30)
])

# Integrated performance rear wing: swept supports and continuous aerofoil.
for s in (-1, 1):
 p=cube("Rear wing support "+str(s),(s*.55,-1.91,.94),(.075,.22,.18),dark,.025)
 p.rotation_euler[0]=math.radians(-8)
wing=cube("Rear wing",(0,-1.96,1.045),(1.58,.25,.065),paint,.035)
wing.rotation_euler[0]=math.radians(-3)
cube("Rear wing carbon underside",(0,-1.96,1.005),(1.48,.22,.022),dark,.012)
# Grille, lighting, lower aero details and cockpit
cube("Front grille",(0,2.205,.61),(.92,.045,.22),dark,.035)
for z in (.55,.61,.67): cube("Grille slat "+str(z),(0,2.232,z),(.72,.012,.012),chrome,.004)
for s in (-1,1):
 cube("LED headlamp" if s < 0 else "LED headlamp R",(s*.62,2.13,.77),(.40,.055,.085),white,.035)
 cube("Exhaust tip "+str(s),(s*.58,-2.16,.32),(.17,.15,.09),chrome,.03)
 cube("Hood vent "+str(s),(s*.52,1.35,.98),(.12,.42,.025),dark,.012)
for s in (-1,1):
 cube("Rear LED lamp" if s < 0 else "Rear LED lamp R",(s*.57,-2.205,.76),(.42,.055,.095),red,.035)
 cube("Rear lamp center trim",(0,-2.19,.76),(.10,.05,.11),dark,.02)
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
# Convert arch-lip curves to mesh before the mesh-only GLB export.
bpy.ops.object.select_all(action="DESELECT")
for o in bpy.context.scene.objects:
 if o.type=="CURVE": o.select_set(True)
if bpy.context.selected_objects:
 bpy.ops.object.convert(target="MESH")
bpy.ops.object.select_all(action="DESELECT")
for o in bpy.context.scene.objects:
 if o.type=="MESH": o.select_set(True)
bpy.context.view_layer.objects.active=shell
bpy.ops.export_scene.gltf(filepath=OUT,export_format="GLB",use_selection=True,export_apply=True)
print("GENERATED_HIGH_DETAIL_VELOCITY_SEDAN",OUT,os.path.getsize(OUT))