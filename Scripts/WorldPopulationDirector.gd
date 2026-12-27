extends Node3D
## Streamed ambient crowd and traffic population. Uses authored GLB variants and
## distance-aware active budgets instead of a handful of fixed demo actors.

const CHARACTER_ASSETS: Array[String] = [
 "Rafi","Nila","Imran","Sadia","Kamal","Tania","Ayan","Mira","Character_Civilian_Pedestrian_Office","Character_Civilian_Pedestrian_Worker"
]
const TRAFFIC_ASSETS: Array[String] = [
 "Traffic_Taxi_Sedan","Traffic_Sport_Coupe","Traffic_Luxury_SUV","Traffic_Police_Cruiser",
 "Traffic_Ambulance","Traffic_City_Bus","Traffic_Delivery_Van","Traffic_Rickshaw",
 "Traffic_Electric_Hatchback","Traffic_Heavy_Truck","Traffic_CNG","Traffic_MPV",
 "Traffic_Microbus","Traffic_Pickup","Traffic_SUV","Traffic_Sedan"
]
const PALETTES: Array[Color] = [
 Color(0.95,0.78,0.62),Color(0.78,0.91,1.0),Color(1.0,0.82,0.82),Color(0.78,1.0,0.82),
 Color(1.0,0.94,0.72),Color(0.88,0.82,1.0),Color(0.78,0.94,0.94),Color(1.0,0.86,0.68)
]
const ROAD_COORDS: Array[float] = [-96.0,-48.0,48.0,96.0]
var target: Node3D
var quality := 2
var rng := RandomNumberGenerator.new()
var crowd: Array[Dictionary] = []
var traffic: Array[Dictionary] = []
var enabled := true
var active_radius := 165.0
var refresh_clock := 0.0
var refresh_interval := 2.0
var city_center := Vector3.ZERO

func configure(follow_target: Node3D, quality_level: int = 2) -> void:
 target = follow_target
 quality = clampi(quality_level,0,2)
 rng.seed = 271226
 _spawn_crowd()
 _spawn_traffic()
 _update_streaming_state(is_instance_valid(target) and Vector2(target.global_position.x,target.global_position.z).length() <= 205.0,target.global_position if is_instance_valid(target) else Vector3.ZERO)

func set_quality(level: int) -> void:
 var next_level := clampi(level,0,2)
 if next_level == quality:
  return
 quality = next_level
 _clear_population()
 _spawn_crowd()
 _spawn_traffic()
 _update_streaming_state(is_instance_valid(target) and Vector2(target.global_position.x,target.global_position.z).length() <= 205.0,target.global_position if is_instance_valid(target) else Vector3.ZERO)

func _population_budget() -> Dictionary:
 return [
  {"pedestrians":24,"traffic":10},
  {"pedestrians":48,"traffic":18},
  {"pedestrians":72,"traffic":28}
 ][quality]

func _ready() -> void:
 name = "World_Population_Director"

func _process(delta: float) -> void:
 if not enabled or not is_instance_valid(target):
  return
 refresh_clock += delta
 var player_pos := target.global_position
 var in_city := Vector2(player_pos.x,player_pos.z).length() <= 205.0
 if refresh_clock >= refresh_interval:
  refresh_clock = 0.0
  _update_streaming_state(in_city,player_pos)
 if not in_city:
  return
 for actor in crowd:
  var root := actor.get("root") as Node3D
  if not is_instance_valid(root) or not root.visible:
   continue
  var direction: Vector3 = actor.get("direction",Vector3.FORWARD)
  root.position += direction * float(actor.get("speed",1.0)) * delta
  var axis := String(actor.get("axis","z"))
  if axis == "z" and absf(root.position.z) > 122.0:
   root.position.z = -signf(root.position.z) * 112.0
  elif axis == "x" and absf(root.position.x) > 122.0:
   root.position.x = -signf(root.position.x) * 112.0
  root.rotation.y = float(actor.get("yaw",0.0))
 for vehicle in traffic:
  var root := vehicle.get("root") as Node3D
  if not is_instance_valid(root) or not root.visible:
   continue
  var direction := float(vehicle.get("direction",1.0))
  root.position.z += float(vehicle.get("speed",8.0)) * delta * direction
  if root.position.z > 132.0:
   root.position.z = -132.0
  elif root.position.z < -132.0:
   root.position.z = 132.0
  root.rotation.y = PI if direction > 0.0 else 0.0

func _spawn_crowd() -> void:
 var budget := _population_budget()
 var count := int(budget["pedestrians"])
 for index in range(count):
  var asset_name := CHARACTER_ASSETS[index % CHARACTER_ASSETS.size()]
  var path := "res://Assets/WorldKit/%s.glb" % asset_name if asset_name.begins_with("Character_") else "res://Assets/Characters/%s_Original.glb" % asset_name
  if not ResourceLoader.exists(path):
   continue
  var packed := load(path) as PackedScene
  if packed == null:
   continue
  var model := packed.instantiate() as Node3D
  if model == null:
   continue
  var root := Node3D.new()
  root.name = "Ambient_Citizen_%03d" % index
  root.add_child(model)
  model.name = asset_name + "_Crowd_Visual"
  model.scale = Vector3.ONE * rng.randf_range(0.72,0.84)
  _apply_palette(model,PALETTES[index % PALETTES.size()])
  var animators := model.find_children("*","AnimationPlayer",true,false)
  var animator: AnimationPlayer
  if not animators.is_empty():
   animator = animators[0] as AnimationPlayer
   _play_walk(animator)
  var axis_is_z := index % 2 == 0
  var road := ROAD_COORDS[int(index / 2) % ROAD_COORDS.size()]
  var side := -1.0 if index % 4 < 2 else 1.0
  if axis_is_z:
   root.position = Vector3(road + side * 8.5,0.0,rng.randf_range(-112.0,112.0))
  else:
   root.position = Vector3(rng.randf_range(-112.0,112.0),0.0,road + side * 8.5)
  var sign_dir := -1.0 if index % 3 == 0 else 1.0
  var direction := Vector3(0.0,0.0,sign_dir) if axis_is_z else Vector3(sign_dir,0.0,0.0)
  var yaw := 0.0 if axis_is_z and sign_dir < 0.0 else (PI if axis_is_z else (-PI*0.5 if sign_dir > 0.0 else PI*0.5))
  add_child(root)
  crowd.append({"root":root,"model":model,"animator":animator,"asset":asset_name,"axis":"z" if axis_is_z else "x","direction":direction,"yaw":yaw,"speed":rng.randf_range(0.65,1.45)})

func _spawn_traffic() -> void:
 var budget := _population_budget()
 var count := int(budget["traffic"])
 for index in range(count):
  var asset_name := TRAFFIC_ASSETS[index % TRAFFIC_ASSETS.size()]
  var path := "res://Assets/WorldKit/%s.glb" % asset_name
  if not ResourceLoader.exists(path):
   # Legacy catalog variants remain valid fallbacks when an expanded variant is not built yet.
   var legacy := ["Traffic_Sedan","Traffic_SUV","Traffic_Microbus","Traffic_CNG","Traffic_Pickup","Traffic_MPV"]
   asset_name = legacy[index % legacy.size()]
   path = "res://Assets/WorldKit/%s.glb" % asset_name
  if not ResourceLoader.exists(path):
   continue
  var packed := load(path) as PackedScene
  if packed == null:
   continue
  var model := packed.instantiate() as Node3D
  if model == null:
   continue
  var root := Node3D.new()
  root.name = "Ambient_Traffic_%03d" % index
  root.add_child(model)
  var road := ROAD_COORDS[index % ROAD_COORDS.size()]
  var lane := -2.8 if index % 2 == 0 else 2.8
  root.position = Vector3(road + lane,0.0,rng.randf_range(-126.0,126.0))
  add_child(root)
  traffic.append({"root":root,"model":model,"asset":asset_name,"direction":1.0 if index % 2 == 0 else -1.0,"speed":rng.randf_range(6.0,12.0)})

func _apply_palette(model: Node3D, tint: Color) -> void:
 for candidate in model.find_children("*","MeshInstance3D",true,false):
  var mesh := candidate as MeshInstance3D
  if mesh == null or mesh.mesh == null:
   continue
  for surface_index in range(mesh.mesh.get_surface_count()):
   var source := mesh.get_active_material(surface_index) as StandardMaterial3D
   if source == null:
    continue
   var variant := source.duplicate() as StandardMaterial3D
   variant.albedo_color = source.albedo_color.lerp(tint,0.24)
   mesh.set_surface_override_material(surface_index,variant)

func _play_walk(animator: AnimationPlayer) -> void:
 var walk_clip := ""
 for clip_name in animator.get_animation_list():
  if String(clip_name).to_lower().contains("walk"):
   walk_clip = String(clip_name)
   break
 if walk_clip.is_empty():
  for clip_name in animator.get_animation_list():
   if String(clip_name).to_lower().contains("idle"):
    walk_clip = String(clip_name)
    break
 if not walk_clip.is_empty():
  animator.play(walk_clip)

func _update_streaming_state(in_city: bool, player_pos: Vector3) -> void:
 for actor in crowd:
  var root := actor.get("root") as Node3D
  if is_instance_valid(root):
   root.visible = in_city and root.global_position.distance_to(player_pos) <= active_radius
 for vehicle in traffic:
  var root := vehicle.get("root") as Node3D
  if is_instance_valid(root):
   root.visible = in_city and root.global_position.distance_to(player_pos) <= active_radius

func _clear_population() -> void:
 for entry in crowd + traffic:
  var root := entry.get("root") as Node3D
  if is_instance_valid(root):
   root.queue_free()
 crowd.clear()
 traffic.clear()

func get_population_audit() -> Dictionary:
 var visible_crowd := 0
 var visible_traffic := 0
 var character_variants: Array[String] = []
 var vehicle_variants: Array[String] = []
 for entry in crowd:
  var root := entry.get("root") as Node3D
  if is_instance_valid(root):
   if root.visible:
    visible_crowd += 1
   var asset := String(entry.get("asset",""))
   if not character_variants.has(asset):
    character_variants.append(asset)
 for entry in traffic:
  var root := entry.get("root") as Node3D
  if is_instance_valid(root):
   if root.visible:
    visible_traffic += 1
   var asset := String(entry.get("asset",""))
   if not vehicle_variants.has(asset):
    vehicle_variants.append(asset)
 return {"quality":quality,"ambient_pedestrians":crowd.size(),"visible_pedestrians":visible_crowd,"ambient_traffic":traffic.size(),"visible_traffic":visible_traffic,"character_variants":character_variants,"vehicle_variants":vehicle_variants,"active_radius":active_radius,"streamed":true}

func set_enabled(value: bool) -> void:
 enabled = value
 if not enabled:
  _update_streaming_state(false,Vector3.ZERO)
