extends Node
## Launch-focused personal garage and weapon economy for Dhaka Velocity.
## All weapon entries are fictional gameplay abstractions; no real-world weapon instructions.

const WEAPONS: Array[Dictionary] = [
	{"id":"compact_pistol","name":"COMPACT PISTOL","class":"SIDEARM","price":450,"ammo_price":45,"damage":18.0,"magazine":12,"color":Color(0.22,0.27,0.32)},
	{"id":"service_pistol","name":"SERVICE PISTOL","class":"SIDEARM","price":900,"ammo_price":65,"damage":25.0,"magazine":15,"color":Color(0.28,0.32,0.38)},
	{"id":"heavy_pistol","name":"HEAVY PISTOL","class":"SIDEARM","price":1800,"ammo_price":90,"damage":38.0,"magazine":10,"color":Color(0.36,0.30,0.24)},
	{"id":"machine_pistol","name":"MACHINE PISTOL","class":"SMG","price":3200,"ammo_price":110,"damage":14.0,"magazine":24,"color":Color(0.18,0.28,0.26)},
	{"id":"pump_shotgun","name":"PUMP SHOTGUN","class":"SHOTGUN","price":4800,"ammo_price":140,"damage":62.0,"magazine":8,"color":Color(0.34,0.23,0.15)},
	{"id":"assault_rifle","name":"ASSAULT RIFLE","class":"RIFLE","price":7800,"ammo_price":180,"damage":32.0,"magazine":30,"color":Color(0.16,0.22,0.18)},
	{"id":"carbine_rifle","name":"CARBINE RIFLE","class":"RIFLE","price":11200,"ammo_price":220,"damage":40.0,"magazine":30,"color":Color(0.22,0.25,0.28)},
	{"id":"precision_rifle","name":"PRECISION RIFLE","class":"MARKSMAN","price":16500,"ammo_price":260,"damage":88.0,"magazine":5,"color":Color(0.28,0.24,0.19)}
]

var game: Node
var player: CharacterBody3D
var car: CharacterBody3D
var camera: Camera3D
var shop_positions: Array[Vector3] = [Vector3(74.0,0.0,28.0), Vector3(-78.0,0.0,76.0)]
var garage_position := Vector3(34.0,0.0,48.0)
var parking_positions: Array[Vector3] = []
var active_parking_position := Vector3(34.0,0.0,48.0)
var shop_button: Button
var garage_button: Button
var fire_button: Button
var cycle_button: Button
var panel: PanelContainer
var panel_rows: VBoxContainer
var info_label: Label
var owned: Dictionary = {}
var selected_id := ""
var stored_vehicle := false
var stored_vehicle_transform := Transform3D.IDENTITY
var gun_visual: Node3D
var fire_cooldown := 0.0
var proximity_timer := 0.0
var active_shop_index := -1

func configure(game_root: Node) -> void:
	game = game_root
	player = game.get("player") as CharacterBody3D
	car = game.get("car") as CharacterBody3D
	camera = game.get("camera") as Camera3D
	_build_world_facilities()
	_build_interface()
	_build_weapon_visual()
	_refresh_interface()

func get_save_data() -> Dictionary:
	return {"owned": owned.duplicate(true), "selected_id": selected_id, "stored_vehicle": stored_vehicle, "stored_vehicle_transform": stored_vehicle_transform}

func load_save_data(data: Dictionary) -> void:
	owned = data.get("owned", {}).duplicate(true)
	selected_id = String(data.get("selected_id", ""))
	stored_vehicle = bool(data.get("stored_vehicle", false))
	var saved_transform = data.get("stored_vehicle_transform", Transform3D.IDENTITY)
	if saved_transform is Transform3D:
		stored_vehicle_transform = saved_transform
	if not selected_id.is_empty() and not owned.has(selected_id):
		selected_id = ""
	if stored_vehicle and is_instance_valid(car):
		car.global_transform = stored_vehicle_transform
		car.set_physics_process(false)
		car.set_collision_layer_value(1,false)
		game.set("driving",false)
		if is_instance_valid(player):
			player.visible = true
	_refresh_interface()

func _build_world_facilities() -> void:
	for i in range(shop_positions.size()):
		var store := Node3D.new()
		store.name = "Dhaka_Arms_Store_%02d" % (i + 1)
		store.position = shop_positions[i]
		game.add_child(store)
		if not _attach_hero_asset(store,"Dhaka_Arms_Store_Hero"):
			_box(store, Vector3(12.0,0.28,9.0), Vector3(0.0,0.14,0.0), Color(0.16,0.18,0.20))
			_box(store, Vector3(11.4,3.8,0.35), Vector3(0.0,1.9,-4.25), Color(0.23,0.28,0.31))
			_box(store, Vector3(0.35,3.8,8.5), Vector3(-5.7,1.9,0.0), Color(0.23,0.28,0.31))
			_box(store, Vector3(0.35,3.8,8.5), Vector3(5.7,1.9,0.0), Color(0.23,0.28,0.31))
			_box(store, Vector3(11.4,3.8,0.35), Vector3(0.0,1.9,4.25), Color(0.23,0.28,0.31))
			_box(store, Vector3(11.4,0.3,8.5), Vector3(0.0,3.8,0.0), Color(0.12,0.15,0.18))
			_box(store, Vector3(3.2,2.7,0.12), Vector3(0.0,1.45,-4.45), Color(0.035,0.09,0.12))
			var sign := Label3D.new()
			sign.text = "DHAKA ARMS  •  LICENSED STORE"
			sign.font_size = 30
			sign.position = Vector3(0.0,4.35,-4.65)
			sign.modulate = Color(0.95,0.72,0.28)
			sign.outline_size = 8
			store.add_child(sign)
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(0.0,3.0,0.0)
		lamp.light_energy = 1.1
		lamp.omni_range = 10.0
		store.add_child(lamp)

	parking_positions.append(garage_position)
	var home_positions: Array = game.get("character_home_positions")
	for home_index in range(home_positions.size()):
		var home_position: Vector3 = home_positions[home_index]
		var home_park := home_position + Vector3(8.0,0.0,1.5)
		parking_positions.append(home_park)
		var pad := Node3D.new()
		pad.name = "Home_Personal_Parking_%d" % (home_index + 1)
		pad.position = home_park
		game.add_child(pad)
		_box(pad,Vector3(5.4,0.16,9.0),Vector3.ZERO,Color(0.22,0.24,0.25))
		_box(pad,Vector3(0.12,0.08,8.5),Vector3(-2.35,0.12,0.0),Color(0.92,0.76,0.30))
		_box(pad,Vector3(0.12,0.08,8.5),Vector3(2.35,0.12,0.0),Color(0.92,0.76,0.30))
		var home_sign := Label3D.new()
		home_sign.text = "PRIVATE PARKING"
		home_sign.font_size = 20
		home_sign.position = Vector3(0.0,1.2,-4.7)
		home_sign.modulate = Color(0.95,0.80,0.42)
		pad.add_child(home_sign)
	var garage := Node3D.new()
	garage.name = "Personal_Vehicle_Garage"
	garage.position = garage_position
	game.add_child(garage)
	if not _attach_hero_asset(garage,"Dhaka_Performance_Garage_Hero"):
		_box(garage, Vector3(16.0,0.28,13.0), Vector3(0.0,0.14,0.0), Color(0.18,0.19,0.20))
		_box(garage, Vector3(16.0,5.0,0.45), Vector3(0.0,2.5,6.25), Color(0.28,0.30,0.32))
		_box(garage, Vector3(0.45,5.0,13.0), Vector3(-7.75,2.5,0.0), Color(0.28,0.30,0.32))
		_box(garage, Vector3(0.45,5.0,13.0), Vector3(7.75,2.5,0.0), Color(0.28,0.30,0.32))
		_box(garage, Vector3(16.0,0.35,13.0), Vector3(0.0,5.0,0.0), Color(0.16,0.18,0.20))
		_box(garage, Vector3(9.0,0.18,0.18), Vector3(0.0,4.6,-6.55), Color(0.85,0.58,0.22))
	var garage_sign := Label3D.new()
	garage_sign.text = "VEHICLE WORKS  •  PERSONAL GARAGE"
	garage_sign.font_size = 30
	garage_sign.position = Vector3(0.0,5.7,-6.7)
	garage_sign.modulate = Color(0.92,0.76,0.42)
	garage.add_child(garage_sign)

func _attach_hero_asset(parent: Node3D, asset_name: String) -> bool:
	var path := "res://Assets/WorldKit/%s.glb" % asset_name
	if not ResourceLoader.exists(path):
		return false
	var packed := load(path) as PackedScene
	if packed == null:
		push_warning("Hero asset failed to load: " + path)
		return false
	var instance := packed.instantiate() as Node3D
	if instance == null:
		push_warning("Hero asset root is not Node3D: " + path)
		return false
	instance.name = asset_name
	parent.add_child(instance)
	return true

func _box(parent: Node3D, size: Vector3, at: Vector3, color: Color) -> MeshInstance3D:
	var mesh_node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh_node.mesh = mesh
	mesh_node.position = at
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.62
	mesh_node.material_override = material
	parent.add_child(mesh_node)
	return mesh_node

func _build_interface() -> void:
	var layer := CanvasLayer.new()
	layer.name = "Launch_Feature_UI"
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	shop_button = Button.new()
	shop_button.text = "WEAPON SHOP"
	shop_button.position = Vector2(18,92)
	shop_button.size = Vector2(150,46)
	shop_button.visible = false
	layer.add_child(shop_button)
	shop_button.pressed.connect(_open_shop)
	garage_button = Button.new()
	garage_button.text = "PARK VEHICLE"
	garage_button.position = Vector2(18,144)
	garage_button.size = Vector2(150,46)
	garage_button.visible = false
	layer.add_child(garage_button)
	garage_button.pressed.connect(_garage_action)
	fire_button = Button.new()
	fire_button.text = "FIRE"
	fire_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	fire_button.position = Vector2(-112,-190)
	fire_button.size = Vector2(88,72)
	fire_button.visible = false
	layer.add_child(fire_button)
	fire_button.pressed.connect(fire_weapon)
	cycle_button = Button.new()
	cycle_button.text = "WEAPON"
	cycle_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	cycle_button.position = Vector2(-208,-190)
	cycle_button.size = Vector2(88,54)
	cycle_button.visible = false
	layer.add_child(cycle_button)
	cycle_button.pressed.connect(cycle_weapon)
	panel = PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.position = Vector2(-205,-260)
	panel.size = Vector2(410,520)
	panel.custom_minimum_size = Vector2(410,520)
	panel.visible = false
	layer.add_child(panel)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation",8)
	panel.add_child(content)
	var heading := Label.new()
	heading.text = "DHAKA ARMS  |  WEAPON CATALOG"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(heading)
	info_label = Label.new()
	info_label.text = "Buy weapons with earned cash. Better equipment costs more."
	info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(info_label)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(scroll)
	panel_rows = VBoxContainer.new()
	panel_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(panel_rows)
	var close := Button.new()
	close.text = "CLOSE"
	content.add_child(close)
	close.pressed.connect(func(): panel.visible = false)


func _update_weapon_visual() -> void:
	if not is_instance_valid(gun_visual):
		return
	for child in gun_visual.get_children():
		child.queue_free()
	if selected_id.is_empty() or not owned.has(selected_id):
		gun_visual.visible = false
		return
	var item := _weapon_info(selected_id)
	var weapon_class := String(item.get("class","SIDEARM"))
	var weapon_color: Color = item.get("color",Color(0.18,0.20,0.22))
	var length := 0.42
	var width := 0.14
	if weapon_class == "SMG":
		length = 0.58
		width = 0.16
	elif weapon_class == "SHOTGUN":
		length = 0.78
		width = 0.15
	elif weapon_class == "RIFLE":
		length = 0.82
		width = 0.17
	elif weapon_class == "MARKSMAN":
		length = 1.02
		width = 0.15
	_box(gun_visual,Vector3(width,0.13,length),Vector3(0.0,0.0,-length*0.12),weapon_color)
	_box(gun_visual,Vector3(width*0.72,0.22,0.14),Vector3(0.0,-0.16,0.06),Color(0.11,0.13,0.15))
	_box(gun_visual,Vector3(width*0.48,0.065,0.18),Vector3(0.0,0.02,-length*0.62),Color(0.07,0.08,0.09))
	if weapon_class in ["RIFLE","MARKSMAN","SMG"]:
		_box(gun_visual,Vector3(0.10,0.10,0.26),Vector3(0.0,0.11,-length*0.05),Color(0.12,0.14,0.15))
	gun_visual.visible = true

func _build_weapon_visual() -> void:
	if not is_instance_valid(camera):
		return
	gun_visual = Node3D.new()
	gun_visual.name = "Equipped_Weapon_Viewmodel"
	gun_visual.position = Vector3(0.34,-0.27,-0.62)
	camera.add_child(gun_visual)
	_box(gun_visual,Vector3(0.16,0.13,0.42),Vector3.ZERO,Color(0.18,0.20,0.22))
	_box(gun_visual,Vector3(0.12,0.22,0.12),Vector3(0.0,-0.16,0.10),Color(0.12,0.14,0.16))
	_box(gun_visual,Vector3(0.07,0.07,0.18),Vector3(0.0,0.015,-0.28),Color(0.08,0.09,0.10))
	gun_visual.visible = false

func _process(delta: float) -> void:
	fire_cooldown = maxf(0.0,fire_cooldown-delta)
	proximity_timer += delta
	if proximity_timer < 0.2:
		return
	proximity_timer = 0.0
	if not is_instance_valid(player) or not is_instance_valid(car):
		return
	var near_store := -1
	if not bool(game.get("driving")):
		for i in range(shop_positions.size()):
			if player.global_position.distance_to(shop_positions[i]) < 11.0:
				near_store = i
				break
	active_shop_index = near_store
	shop_button.visible = near_store >= 0 and not panel.visible
	var reference_position: Vector3 = car.global_position if bool(game.get("driving")) else player.global_position
	var near_parking := false
	var nearest_parking_distance := 14.0
	for parking_position in parking_positions:
		var parking_distance := reference_position.distance_to(parking_position)
		if parking_distance < nearest_parking_distance:
			nearest_parking_distance = parking_distance
			active_parking_position = parking_position
			near_parking = true
	garage_button.visible = near_parking and not panel.visible
	garage_button.text = "RETRIEVE VEHICLE" if stored_vehicle and not bool(game.get("driving")) else "PARK VEHICLE"
	fire_button.visible = not panel.visible and not bool(game.get("driving")) and not selected_id.is_empty() and owned.has(selected_id)
	cycle_button.visible = fire_button.visible
	if is_instance_valid(gun_visual):
		gun_visual.visible = fire_button.visible

func _open_shop() -> void:
	if active_shop_index < 0:
		return
	panel.visible = true
	_refresh_interface()

func _refresh_interface() -> void:
	if not is_instance_valid(panel_rows):
		return
	for child in panel_rows.get_children():
		child.queue_free()
	for item in WEAPONS:
		var weapon_id := String(item["id"])
		var is_owned := owned.has(weapon_id)
		var ammo := int(owned.get(weapon_id,0))
		var row := HBoxContainer.new()
		panel_rows.add_child(row)
		var description := Label.new()
		description.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		description.text = "%s\n%s  •  $%d%s" % [String(item["name"]),String(item["class"]),int(item["price"]),"  •  OWNED %d" % ammo if is_owned else ""]
		row.add_child(description)
		var action := Button.new()
		action.text = "EQUIP" if is_owned else "BUY"
		action.custom_minimum_size = Vector2(76,42)
		row.add_child(action)
		action.pressed.connect(_on_weapon_action.bind(weapon_id))
		if is_owned:
			var ammo_button := Button.new()
			ammo_button.text = "+AMMO"
			ammo_button.custom_minimum_size = Vector2(78,42)
			row.add_child(ammo_button)
			ammo_button.pressed.connect(_buy_ammo.bind(weapon_id))
	info_label.text = "CASH  $%d  •  Owned weapons persist with your save." % int(game.get("cash_balance"))
	_update_weapon_visual()

func _on_weapon_action(weapon_id: String) -> void:
	if owned.has(weapon_id):
		selected_id = weapon_id
		_refresh_status("EQUIPPED  •  " + _weapon_name(weapon_id))
	else:
		var item := _weapon_info(weapon_id)
		var price := int(item.get("price",999999))
		var cash := int(game.get("cash_balance"))
		if cash < price:
			_refresh_status("NOT ENOUGH CASH  •  Need $%d more" % (price-cash))
			return
		game.set("cash_balance",cash-price)
		owned[weapon_id] = int(item.get("magazine",12))
		selected_id = weapon_id
		_refresh_status("PURCHASED  •  %s" % _weapon_name(weapon_id))
	_refresh_interface()
	_save_game()

func _buy_ammo(weapon_id: String) -> void:
	if not owned.has(weapon_id):
		return
	var item := _weapon_info(weapon_id)
	var price := int(item.get("ammo_price",50))
	var cash := int(game.get("cash_balance"))
	if cash < price:
		_refresh_status("NOT ENOUGH CASH FOR AMMO")
		return
	game.set("cash_balance",cash-price)
	owned[weapon_id] = mini(999,int(owned[weapon_id])+int(item.get("magazine",12)))
	_refresh_status("AMMO PURCHASED  •  %s" % _weapon_name(weapon_id))
	_refresh_interface()
	_save_game()

func _weapon_info(weapon_id: String) -> Dictionary:
	for item in WEAPONS:
		if String(item["id"]) == weapon_id:
			return item
	return {}

func _weapon_name(weapon_id: String) -> String:
	return String(_weapon_info(weapon_id).get("name","WEAPON"))

func fire_weapon() -> void:
	if selected_id.is_empty() or not owned.has(selected_id) or fire_cooldown > 0.0 or not is_instance_valid(camera):
		return
	var item := _weapon_info(selected_id)
	var ammo := int(owned[selected_id])
	if ammo <= 0:
		_refresh_status("OUT OF AMMO  •  Return to a weapon store")
		return
	owned[selected_id] = ammo-1
	fire_cooldown = 0.22 if String(item.get("class","")) != "SHOTGUN" else 0.7
	var origin := camera.global_position
	var direction := -camera.global_transform.basis.z
	var query := PhysicsRayQueryParameters3D.create(origin,origin+direction*120.0)
	query.exclude = [player.get_rid(),car.get_rid()]
	var hit: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		var target = hit.get("collider")
		if is_instance_valid(target) and target.has_method("apply_damage"):
			target.call("apply_damage",float(item.get("damage",20.0)))
		elif is_instance_valid(target) and target.has_method("take_damage"):
			target.call("take_damage",float(item.get("damage",20.0)))
	_refresh_status("%s  •  AMMO %d" % [_weapon_name(selected_id),int(owned[selected_id])])
	_save_game()

func cycle_weapon() -> void:
	var available: Array[String] = []
	for item in WEAPONS:
		var weapon_id := String(item["id"])
		if owned.has(weapon_id):
			available.append(weapon_id)
	if available.is_empty():
		return
	var index := available.find(selected_id)
	selected_id = available[(index+1)%available.size()]
	_refresh_status("EQUIPPED  •  " + _weapon_name(selected_id))
	_refresh_interface()

func _garage_action() -> void:
	if stored_vehicle and not bool(game.get("driving")):
		car.global_transform = stored_vehicle_transform
		car.visible = true
		car.set_physics_process(true)
		car.set_collision_layer_value(1,true)
		stored_vehicle = false
		game.set("driving",true)
		player.visible = false
		player.velocity = Vector3.ZERO
		game.call("_update_control_visibility")
		_refresh_status("PERSONAL VEHICLE RETRIEVED")
	else:
		if not bool(game.get("driving")):
			_refresh_status("GET IN YOUR VEHICLE FIRST")
			return
		stored_vehicle_transform = car.global_transform
		stored_vehicle_transform.origin = active_parking_position + Vector3(0.0,0.65,0.0)
		car.global_transform = stored_vehicle_transform
		car.velocity = Vector3.ZERO
		car.set_physics_process(false)
		car.set_collision_layer_value(1,false)
		stored_vehicle = true
		game.set("driving",false)
		player.visible = true
		player.global_position = active_parking_position + Vector3(0.0,0.0,-7.0)
		player.velocity = Vector3.ZERO
		game.call("_update_control_visibility")
		_refresh_status("VEHICLE PARKED  •  Saved in your personal garage")
	_save_game()

func _refresh_status(message: String) -> void:
	var status = game.get("status_label")
	if is_instance_valid(status):
		status.text = message
	var wallet = game.get("cash_balance")
	if game.has_method("_refresh_wallet"):
		game.call("_refresh_wallet")

func _save_game() -> void:
	if game.has_method("_save_game_settings"):
		game.call("_save_game_settings")

