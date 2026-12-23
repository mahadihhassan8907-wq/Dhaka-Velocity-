extends Node3D
## Lightweight ambient transport silhouettes for the expanded Dhaka mainland.
## These are world traffic/set-piece actors, not player-drivable vehicles yet.

var elapsed := 0.0
var train_root: Node3D
var rail_service_roots: Array[Node3D] = []
var aircraft_root: Node3D
var helicopter_root: Node3D
var boat_roots: Array[Node3D] = []
var road_fleet_roots: Array[Node3D] = []
var _rotors: Array[Node3D] = []
var _train_speed := 10.0
var _air_speed := 0.22
var _boat_speed := 7.0
var controlled_transport: Node3D
var controlled_transport_kind := ""
var transport_speed := 0.0
var transport_throttle := 0.0
var transport_steer := 0.0
var transport_lift := 0.0
var emergency_beacons: Array[Dictionary] = []
var water_wakes: Array[MeshInstance3D] = []
var aircraft_vertical_speed := 0.0
var aircraft_pitch := 0.0
var aircraft_bank := 0.0
var watercraft_collision_count := 0
var train_route_progress := 0.0
var train_dwell_timer := 0.0
var train_doors_open := false
var train_door_open_amount := 0.0
var train_station_stop_count := 0
var train_passenger_count := 64
var train_horn_player: AudioStreamPlayer3D
var train_roll_player: AudioStreamPlayer3D
var train_door_player: AudioStreamPlayer3D
var station_ambience_players: Array[AudioStreamPlayer3D] = []
var train_audio_events := 0
var train_glb_loaded := false


func _ready() -> void:
	_build_rail_corridor()
	_build_train()
	_build_additional_rail_services()
	_build_aircraft()
	_build_helicopter()
	_build_watercraft()
	_build_road_fleet()
	_build_train_audio()


func _process(delta: float) -> void:
	elapsed += delta
	if is_instance_valid(controlled_transport):
		_update_controlled_transport(delta)
	if is_instance_valid(train_root) and controlled_transport != train_root:
		_update_ambient_train(delta)
	for service_index in range(rail_service_roots.size()):
		var service := rail_service_roots[service_index]
		if not is_instance_valid(service):
			continue
		if service_index == 2:
			var airport_phase := fposmod(elapsed * 0.045, 2.0)
			var airport_progress := airport_phase if airport_phase <= 1.0 else 2.0 - airport_phase
			service.position = Vector3(-480.0,0.0,0.0).lerp(Vector3(-330.0,0.0,150.0),airport_progress) + Vector3(0.0,1.25,0.0)
			service.rotation.y = PI*0.25 if airport_phase <= 1.0 else -PI*0.75
		else:
			var service_speed := 13.0 if service_index == 0 else 7.5
			var service_phase := fposmod(elapsed * service_speed + float(service_index + 1) * 265.0, 900.0)
			service.position = Vector3(-495.0 if service_index == 0 else -480.0, 1.25, -450.0 + service_phase)
			service.rotation.y = 0.0
	if is_instance_valid(aircraft_root) and aircraft_root != controlled_transport:
		var flight_angle := elapsed * _air_speed
		aircraft_root.position = Vector3(90.0 + cos(flight_angle) * 155.0, 78.0 + sin(flight_angle * 2.0) * 4.0, 40.0 + sin(flight_angle) * 120.0)
		aircraft_root.rotation.y = -flight_angle
	if is_instance_valid(helicopter_root) and helicopter_root != controlled_transport:
		var heli_angle := elapsed * 0.31 + 1.4
		helicopter_root.position = Vector3(110.0 + cos(heli_angle) * 92.0, 48.0 + sin(elapsed * 0.8) * 3.0, 60.0 + sin(heli_angle) * 72.0)
		helicopter_root.rotation.y = -heli_angle
	for rotor in _rotors:
		if is_instance_valid(rotor):
			rotor.rotate_y(delta * 22.0)
	for index in range(road_fleet_roots.size()):
		var road_actor := road_fleet_roots[index]
		if not is_instance_valid(road_actor):
			continue
		var speed_factor := float(road_actor.get_meta("traffic_speed_factor", 1.0))
		var road_phase := elapsed * (7.0 + float(index % 3) * 1.8) * speed_factor + float(index) * 21.0
		road_actor.position = Vector3(-220.0 + fposmod(road_phase * 2.4, 440.0), 0.9, 215.0 + float(index % 2) * 5.0)
		road_actor.rotation.y = PI * 0.5
	for index in range(boat_roots.size()):
		var boat := boat_roots[index]
		if not is_instance_valid(boat) or boat == controlled_transport:
			continue
		var phase := elapsed * _boat_speed * (0.72 if index == 1 else 1.0) + float(index) * 2.1
		boat.position = Vector3(610.0 + sin(phase * 0.16) * (8.0 + float(index) * 2.0), 1.15 + sin(phase * 0.8) * 0.07, -650.0 + fposmod(phase * 15.0, 1300.0))
		boat.rotation.y = sin(phase * 0.16) * 0.16
	_update_train_audio()
	_animate_train_doors(delta)
	_animate_train_passengers()
	_update_emergency_beacons()
	_update_water_wakes()
	_update_railway_signals()


func _update_ambient_train(delta: float) -> void:
	if train_dwell_timer > 0.0:
		train_dwell_timer = maxf(0.0, train_dwell_timer - delta)
		_set_train_doors(train_dwell_timer > 0.0)
		if train_dwell_timer <= 0.0:
			_train_speed = 10.0
		return
	train_route_progress += _train_speed * delta
	if train_route_progress >= 900.0:
		train_route_progress = 0.0
	train_root.position = Vector3(-510.0, 1.25, -450.0 + train_route_progress)
	for station_z in [-300.0, 0.0, 300.0]:
		var stop_progress: float = float(station_z) + 450.0
		if absf(train_route_progress - stop_progress) < _train_speed * delta + 0.08:
			train_route_progress = stop_progress
			train_root.position.z = station_z
			_train_speed = 0.0
			train_dwell_timer = 5.0
			train_station_stop_count += 1
			_set_train_doors(true)
			_play_train_horn()
			break


func _build_train_audio() -> void:
	train_horn_player = AudioStreamPlayer3D.new()
	train_horn_player.name = "Train_Three_Tone_Horn"
	train_horn_player.unit_size = 22.0
	train_horn_player.max_distance = 190.0
	train_horn_player.volume_db = -5.0
	train_horn_player.stream = _make_train_horn_stream()
	train_root.add_child(train_horn_player)

	train_roll_player = AudioStreamPlayer3D.new()
	train_roll_player.name = "Train_Wheel_Rail_Rolling_Loop"
	train_roll_player.unit_size = 18.0
	train_roll_player.max_distance = 135.0
	train_roll_player.volume_db = -13.0
	train_roll_player.stream = _make_train_loop_stream("rolling", 2.0)
	train_root.add_child(train_roll_player)
	train_roll_player.play()

	train_door_player = AudioStreamPlayer3D.new()
	train_door_player.name = "Train_Pneumatic_Door_Release"
	train_door_player.unit_size = 12.0
	train_door_player.max_distance = 48.0
	train_door_player.volume_db = -4.0
	train_door_player.stream = _make_train_effect_stream("door", 0.72)
	train_root.add_child(train_door_player)

	for station in find_children("Rail_Station_*", "Node3D", true, false):
		var ambience := AudioStreamPlayer3D.new()
		ambience.name = "Station_Ambience_Loop"
		ambience.unit_size = 14.0
		ambience.max_distance = 95.0
		ambience.volume_db = -17.0
		ambience.stream = _make_train_loop_stream("station", 3.0)
		station.add_child(ambience)
		ambience.play()
		station_ambience_players.append(ambience)


func _update_train_audio() -> void:
	if not is_instance_valid(train_roll_player):
		return
	var current_speed := absf(transport_speed) if controlled_transport == train_root else absf(_train_speed)
	var speed_mix := clampf(current_speed / 18.0, 0.0, 1.0)
	train_roll_player.volume_db = lerpf(-27.0, -11.0, speed_mix)


func _make_train_loop_stream(kind: String, duration: float) -> AudioStreamWAV:
	var sample_rate := 22050
	var sample_count := int(sample_rate * duration)
	var pcm := PackedByteArray()
	pcm.resize(sample_count * 2)
	for i in range(sample_count):
		var t := float(i) / float(sample_rate)
		var wave := 0.0
		if kind == "rolling":
			wave = sin(TAU * 72.0 * t) * 0.20 + sin(TAU * 144.0 * t) * 0.12 + sin(TAU * 31.0 * t) * 0.10 + sin(TAU * 510.0 * t) * 0.035
			wave *= 0.72 + 0.28 * sin(TAU * 2.1 * t)
		else:
			wave = sin(TAU * 118.0 * t) * 0.055 + sin(TAU * 176.0 * t) * 0.035 + sin(TAU * 640.0 * t) * 0.012
		var sample := int(clampf(wave, -1.0, 1.0) * 32767.0)
		pcm.encode_s16(i * 2, sample)
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.stereo = false
	stream.data = pcm
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = sample_count
	return stream


func _make_train_effect_stream(kind: String, duration: float) -> AudioStreamWAV:
	var sample_rate := 22050
	var sample_count := int(sample_rate * duration)
	var pcm := PackedByteArray()
	pcm.resize(sample_count * 2)
	for i in range(sample_count):
		var t := float(i) / float(sample_rate)
		var fade := sin(PI * clampf(t / duration, 0.0, 1.0))
		var wave := sin(TAU * 310.0 * t) * 0.10
		if kind == "door":
			wave += sin(TAU * 720.0 * t) * 0.035 + sin(TAU * 1180.0 * t) * 0.018
		var sample := int(clampf(wave * fade, -1.0, 1.0) * 32767.0)
		pcm.encode_s16(i * 2, sample)
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.stereo = false
	stream.data = pcm
	return stream


func _make_train_horn_stream() -> AudioStreamWAV:
	var sample_rate := 22050
	var duration := 1.15
	var sample_count := int(sample_rate * duration)
	var pcm := PackedByteArray()
	pcm.resize(sample_count * 2)
	for i in range(sample_count):
		var t := float(i) / float(sample_rate)
		var fade_in := minf(1.0, t / 0.08)
		var fade_out := minf(1.0, (duration - t) / 0.18)
		var envelope := clampf(minf(fade_in, fade_out), 0.0, 1.0)
		var wave := sin(TAU * 370.0 * t) * 0.42 + sin(TAU * 440.0 * t) * 0.34 + sin(TAU * 554.0 * t) * 0.24
		var sample := int(clampf(wave * envelope * 0.72, -1.0, 1.0) * 32767.0)
		pcm.encode_s16(i * 2, sample)
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.stereo = false
	stream.data = pcm
	return stream


func _play_train_horn() -> void:
	if is_instance_valid(train_horn_player) and not train_horn_player.playing:
		train_horn_player.play()
		train_audio_events += 1


func get_train_audio_audit() -> Dictionary:
	return {"horn_player":is_instance_valid(train_horn_player),"horn_stream":is_instance_valid(train_horn_player) and train_horn_player.stream != null,"horn_events":train_audio_events,"rolling_loop":is_instance_valid(train_roll_player) and train_roll_player.playing,"door_effect":is_instance_valid(train_door_player) and train_door_player.stream != null,"station_ambience_count":station_ambience_players.size(),"train_glb_loaded":train_glb_loaded}


func _set_train_doors(open: bool) -> void:
	if train_doors_open != open and is_instance_valid(train_door_player):
		train_door_player.play()
	train_doors_open = open
	if not is_instance_valid(train_root):
		return
func _animate_train_doors(delta: float) -> void:
	train_door_open_amount = move_toward(train_door_open_amount, 1.0 if train_doors_open else 0.0, delta * 2.4)
	if not is_instance_valid(train_root):
		return
	for door in train_root.find_children("Passenger_Door_Left", "Node3D", true, false):
		if not door.has_meta("train_door_base_z"):
			door.set_meta("train_door_base_z", door.position.z)
		door.position.z = float(door.get_meta("train_door_base_z")) - 0.62 * train_door_open_amount
	for door in train_root.find_children("Passenger_Door_Right", "Node3D", true, false):
		if not door.has_meta("train_door_base_z"):
			door.set_meta("train_door_base_z", door.position.z)
		door.position.z = float(door.get_meta("train_door_base_z")) - 0.62 * train_door_open_amount


func _animate_train_passengers() -> void:
	var train_roots: Array[Node3D] = [train_root]
	for service in rail_service_roots:
		if is_instance_valid(service):
			train_roots.append(service)
	for root in train_roots:
		for passenger_node in root.find_children("Passenger_Visible_Silhouette", "Node3D", true, false):
			var passenger := passenger_node as Node3D
			var base_y := float(passenger.get_meta("base_y", passenger.position.y))
			passenger.position.y = base_y + sin(elapsed * 1.8 + float(passenger.get_instance_id() % 13)) * 0.018
			passenger.rotation.z = sin(elapsed * 1.1 + float(passenger.get_instance_id() % 7)) * 0.012


func get_train_status() -> Dictionary:
	return {"speed": transport_speed if controlled_transport == train_root else _train_speed, "station_dwell": train_dwell_timer, "doors_open": train_doors_open, "passengers": train_passenger_count, "stops_completed": train_station_stop_count, "player_controlled": controlled_transport == train_root}


func board_train(pilot_position: Vector3) -> Dictionary:
	if not is_instance_valid(train_root):
		return {"success":false,"reason":"train unavailable"}
	if pilot_position.distance_to(train_root.global_position) > 9.0:
		return {"success":false,"reason":"move closer to the train"}
	if not train_doors_open:
		return {"success":false,"reason":"wait until the train stops and opens its doors"}
	return begin_control("train", train_root.global_position)


func leave_train() -> Dictionary:
	if controlled_transport != train_root:
		return {"success":false,"reason":"not aboard the train"}
	var exit_position := train_root.global_position + Vector3(4.0,0.0,0.0)
	end_control()
	return {"success":true,"exit_position":exit_position}


func get_transport_counts() -> Dictionary:
	return {"trains": 4, "aircraft": 1, "helicopters": 1, "watercraft": boat_roots.size(), "road_fleet": road_fleet_roots.size(), "total": 6 + boat_roots.size() + road_fleet_roots.size()}


func get_rail_network_audit() -> Dictionary:
	var network := find_child("Dhaka_Regional_Rail_Network", true, false)
	if network == null:
		return {"lines":0,"stations":0,"signals":0,"crossings":0}
	return {
		"lines": int(network.get_meta("rail_line_count",0)),
		"stations": int(network.get_meta("rail_station_count",0)),
		"signals": network.get_tree().get_nodes_in_group("rail_signal").size(),
		"crossings": network.get_tree().get_nodes_in_group("rail_crossing").size()
	}


func _update_railway_signals() -> void:
	var active_trains: Array[Node3D] = []
	if is_instance_valid(train_root):
		active_trains.append(train_root)
	for service in rail_service_roots:
		if is_instance_valid(service):
			active_trains.append(service)
	for signal_node in get_tree().get_nodes_in_group("rail_signal"):
		var red_lens := signal_node.find_child("Signal_Red_Lens",true,false) as MeshInstance3D
		var green_lens := signal_node.find_child("Signal_Green_Lens",true,false) as MeshInstance3D
		var train_near := false
		for train in active_trains:
			if absf(train.global_position.x-signal_node.global_position.x) < 18.0 and absf(train.global_position.z-signal_node.global_position.z) < 90.0:
				train_near = true
				break
		if is_instance_valid(red_lens) and is_instance_valid(green_lens):
			red_lens.visible = train_near
			green_lens.visible = not train_near
	for crossing in get_tree().get_nodes_in_group("rail_crossing"):
		var train_near_crossing := false
		for train in active_trains:
			if absf(train.global_position.z-crossing.global_position.z) < 72.0:
				train_near_crossing = true
				break
		for arm in crossing.find_children("Animated_Crossing_Barrier","MeshInstance3D",true,false):
			arm.rotation.z = 0.0 if train_near_crossing else PI*0.5
		for lamp in crossing.find_children("Crossing_Warning_Lamp","MeshInstance3D",true,false):
			lamp.visible = train_near_crossing

func get_transport_names() -> Array[String]:
	return ["commuter_train", "regional_aircraft", "utility_helicopter", "speedboat", "passenger_ferry", "fishing_boat"]


func _material(color: Color, metallic: float = 0.0, roughness: float = 0.62) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metallic
	material.roughness = roughness
	return material


func _box(parent: Node3D, node_name: String, size: Vector3, position: Vector3, material: Material) -> MeshInstance3D:
	var mesh_node := MeshInstance3D.new()
	mesh_node.name = node_name
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh_node.mesh = mesh
	mesh_node.position = position
	mesh_node.material_override = material
	parent.add_child(mesh_node)
	return mesh_node


func _sphere(parent: Node3D, node_name: String, scale: Vector3, position: Vector3, material: Material) -> MeshInstance3D:
	var mesh_node := MeshInstance3D.new()
	mesh_node.name = node_name
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mesh.radial_segments = 20
	mesh.rings = 10
	mesh_node.mesh = mesh
	mesh_node.scale = scale
	mesh_node.position = position
	mesh_node.material_override = material
	parent.add_child(mesh_node)
	return mesh_node


func _cylinder(parent: Node3D, node_name: String, radius: float, height: float, position: Vector3, material: Material, rotation: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh_node := MeshInstance3D.new()
	mesh_node.name = node_name
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 16
	mesh_node.mesh = mesh
	mesh_node.position = position
	mesh_node.rotation = rotation
	mesh_node.material_override = material
	parent.add_child(mesh_node)
	return mesh_node


func _build_rail_corridor() -> void:
	var rails := Node3D.new()
	rails.name = "Dhaka_Regional_Rail_Network"
	add_child(rails)
	var ballast := _material(Color(0.23, 0.22, 0.19))
	var sleeper := _material(Color(0.19, 0.15, 0.12))
	var steel := _material(Color(0.34, 0.39, 0.42), 0.82, 0.3)
	var rail_lines := [
		{"name":"Western_Mainline","a":Vector3(-510.0,0.0,-455.0),"b":Vector3(-510.0,0.0,455.0)},
		{"name":"Western_Express","a":Vector3(-495.0,0.0,-455.0),"b":Vector3(-495.0,0.0,455.0)},
		{"name":"Western_Local","a":Vector3(-480.0,0.0,-455.0),"b":Vector3(-480.0,0.0,455.0)},
		{"name":"Airport_Connector","a":Vector3(-480.0,0.0,0.0),"b":Vector3(-330.0,0.0,150.0)}
	]
	for line in rail_lines:
		_build_track_segment(rails, String(line.name), line.a, line.b, ballast, sleeper, steel)
	_build_rail_stations(rails)
	_build_rail_signals_and_crossings(rails)
	rails.set_meta("rail_line_count", rail_lines.size())
	rails.set_meta("rail_station_count", 4)
	rails.set_meta("rail_crossing_count", 2)


func _build_track_segment(parent: Node3D, line_name: String, start: Vector3, finish: Vector3, ballast: Material, sleeper: Material, steel: Material) -> void:
	var delta := finish - start
	var length := delta.length()
	if length < 1.0:
		return
	var centre := (start + finish) * 0.5
	var yaw := atan2(delta.x, delta.z)
	var bed := _box(parent, line_name + "_Ballast", Vector3(5.4, 0.24, length), centre + Vector3(0.0,0.35,0.0), ballast)
	bed.rotation.y = yaw
	var lateral := Vector3(delta.z,0.0,-delta.x).normalized()
	for side in [-1.0, 1.0]:
		var rail := _box(parent, line_name + "_Steel_Rail", Vector3(0.16,0.18,length), centre + lateral * side * 0.72 + Vector3(0.0,0.58,0.0), steel)
		rail.rotation.y = yaw
	var sleeper_count := int(length / 8.0)
	for index in range(sleeper_count + 1):
		var distance := minf(float(index) * 8.0, length)
		var sleeper_node := _box(parent, line_name + "_Sleeper", Vector3(3.2,0.16,0.42), start.lerp(finish,distance/length) + Vector3(0.0,0.49,0.0), sleeper)
		sleeper_node.rotation.y = yaw


func _build_rail_stations(parent: Node3D) -> void:
	var platform_mat := _material(Color(0.38,0.40,0.40),0.12,0.82)
	var canopy_mat := _material(Color(0.10,0.18,0.23),0.48,0.36)
	var safety_mat := _material(Color(0.94,0.68,0.12),0.15,0.5)
	var glass_mat := _material(Color(0.06,0.22,0.29),0.35,0.25)
	var station_data := [
		{"name":"Buriganga_Gateway","x":-510.0,"z":-300.0,"tracks":[-510.0,-495.0,-480.0],"label":"BURIGANGA GATEWAY"},
		{"name":"Central_Dhaka_Interchange","x":-510.0,"z":0.0,"tracks":[-510.0,-495.0,-480.0],"label":"CENTRAL DHAKA INTERCHANGE"},
		{"name":"Airport_Road_Terminal","x":-510.0,"z":300.0,"tracks":[-510.0,-495.0,-480.0],"label":"AIRPORT ROAD"},
		{"name":"Airport_Connector_Terminal","x":-330.0,"z":150.0,"tracks":[-330.0],"label":"AIRPORT CONNECTOR"}
	]
	for item in station_data:
		var station := Node3D.new()
		station.name = "Rail_Station_" + String(item.name)
		station.position = Vector3(float(item.x),0.0,float(item.z))
		parent.add_child(station)
		for track_value in item.tracks:
			var track_x := float(track_value)
			var platform_pair := Node3D.new()
			platform_pair.name = "Platforms_For_Track_%d" % int(track_x)
			platform_pair.position.x = track_x - float(item.x)
			station.add_child(platform_pair)
			for side in [-1.0,1.0]:
				_city_station_platform(platform_pair, side, platform_mat, canopy_mat, safety_mat, glass_mat)
		var sign := Label3D.new()
		sign.name = "Station_Nameboard"
		sign.text = String(item.label)
		sign.font_size = 30
		sign.pixel_size = 0.009
		sign.position = Vector3(0.0,5.3,0.0)
		sign.modulate = Color(0.82,0.95,1.0)
		station.add_child(sign)
		station.add_to_group("rail_station")


func _city_station_platform(station: Node3D, side: float, platform_mat: Material, canopy_mat: Material, safety_mat: Material, glass_mat: Material) -> void:
	var platform := _box(station,"Platform",Vector3(5.8,0.42,52.0),Vector3(side*4.5,0.42,0.0),platform_mat)
	var edge := _box(station,"Yellow_Safety_Edge",Vector3(0.20,0.06,51.0),Vector3(side*3.35,0.68,0.0),safety_mat)
	_box(station,"Platform_Canopy",Vector3(6.2,0.16,32.0),Vector3(side*6.0,4.5,0.0),canopy_mat)
	for z in [-14.0,0.0,14.0]:
		_box(station,"Canopy_Column",Vector3(0.22,4.0,0.22),Vector3(side*7.4,2.45,z),canopy_mat)
	_box(station,"Shelter_Glass",Vector3(0.08,1.5,8.0),Vector3(side*7.2,2.3,-8.0),glass_mat)
	for z in [-21.0,-17.0,17.0,21.0]:
		_box(station,"Platform_Tactile_Marker",Vector3(0.28,0.035,1.4),Vector3(side*3.45,0.66,z),safety_mat)


func _build_rail_signals_and_crossings(parent: Node3D) -> void:
	var mast_mat := _material(Color(0.12,0.15,0.17),0.55,0.36)
	var red_mat := StandardMaterial3D.new()
	red_mat.albedo_color = Color(0.9,0.025,0.015)
	red_mat.emission_enabled = true
	red_mat.emission = Color(1.0,0.015,0.005)
	var green_mat := StandardMaterial3D.new()
	green_mat.albedo_color = Color(0.02,0.8,0.22)
	green_mat.emission_enabled = true
	green_mat.emission = Color(0.01,0.9,0.12)
	for track_x in [-510.0,-495.0,-480.0]:
		for z in [-390.0,-180.0,180.0,390.0]:
			for side in [-1.0,1.0]:
				var signal_node := Node3D.new()
				signal_node.name = "Rail_Signal_Mast"
				signal_node.add_to_group("rail_signal")
				signal_node.position = Vector3(track_x+side*4.5,0.0,z)
				parent.add_child(signal_node)
				_cylinder(signal_node,"Signal_Post",0.10,5.0,Vector3(0.0,2.5,0.0),mast_mat)
				_box(signal_node,"Signal_Housing",Vector3(0.72,1.55,0.38),Vector3(0.0,4.5,0.0),mast_mat)
				_sphere(signal_node,"Signal_Red_Lens",Vector3(0.20,0.20,0.10),Vector3(0.0,4.88,0.22),red_mat)
				_sphere(signal_node,"Signal_Green_Lens",Vector3(0.20,0.20,0.10),Vector3(0.0,4.12,0.22),green_mat)
	for z in [-150.0,150.0]:
		var crossing := Node3D.new()
		crossing.name = "Rail_Road_Level_Crossing"
		crossing.position = Vector3(-510.0,0.0,z)
		parent.add_child(crossing)
		_box(crossing,"Road_Crossing_Deck",Vector3(42.0,0.12,12.0),Vector3(0.0,0.22,0.0),_material(Color(0.12,0.13,0.14)))
		for side in [-1.0,1.0]:
			_cylinder(crossing,"Barrier_Pivot",0.18,1.2,Vector3(side*20.0,1.2,side*8.0),mast_mat)
			var arm := _box(crossing,"Animated_Crossing_Barrier",Vector3(20.0,0.16,0.16),Vector3(side*10.0,2.0,side*8.0),red_mat)
			arm.rotation.z = PI*0.5
			var warning_lamp := _box(crossing,"Crossing_Warning_Lamp",Vector3(0.28,0.45,0.28),Vector3(side*20.0,3.0,side*8.0),red_mat)
			warning_lamp.visible = false
		crossing.add_to_group("rail_crossing")


func _build_train() -> void:
	var train_asset := "res://Assets/Train/DhakaVelocity_Regional_Train.glb"
	if ResourceLoader.exists(train_asset):
		var packed_train := load(train_asset) as PackedScene
		if packed_train != null:
			train_root = packed_train.instantiate() as Node3D
			if is_instance_valid(train_root):
				train_root.name = "Ambient_Commuter_Train_3D"
				train_root.position = Vector3(-510.0, 1.25, -450.0)
				add_child(train_root)
				train_glb_loaded = true
				_add_train_passengers()
				var route_board := Label3D.new()
				route_board.name = "Train_Route_Destination_Display"
				route_board.text = "DHAKA  •  AIRPORT  •  CENTRAL"
				route_board.font_size = 22
				route_board.pixel_size = 0.008
				route_board.position = Vector3(0.0, 3.0, 8.05)
				route_board.modulate = Color(0.65, 0.95, 1.0)
				train_root.add_child(route_board)
				var headlamp_material := StandardMaterial3D.new()
				headlamp_material.albedo_color = Color(0.82,0.93,1.0)
				headlamp_material.emission_enabled = true
				headlamp_material.emission = Color(0.62,0.82,1.0)
				headlamp_material.emission_energy_multiplier = 2.4
				for side in [-1.0, 1.0]:
					_sphere(train_root, "Train_Front_Headlamp", Vector3(0.20,0.18,0.10), Vector3(side*0.95,1.08,8.10), headlamp_material)
				return
	_build_train_procedural_fallback()


func _add_train_passengers() -> void:
	# Passenger silhouettes are attached to the imported train root so the GLB
	# importer cannot strip or flatten the carriage-local passenger hierarchy.
	for passenger_index in range(16):
		var passenger := Node3D.new()
		passenger.name = "Passenger_Visible_Silhouette"
		var carriage_index := int(passenger_index / 4)
		passenger.position = Vector3(-0.42 if passenger_index % 2 == 0 else 0.42, 1.10, -4.5 + float(passenger_index % 4) * 3.0 - float(carriage_index) * 17.0)
		passenger.set_meta("base_y", 1.10)
		train_root.add_child(passenger)
		_cylinder(passenger, "Passenger_Torso", 0.20, 0.62, Vector3(0.0, 0.34, 0.0), _material(Color(0.08,0.19,0.25)))
		_sphere(passenger, "Passenger_Head", Vector3(0.17,0.19,0.17), Vector3(0.0,0.78,0.0), _material(Color(0.48,0.32,0.22)))




func _build_train_procedural_fallback() -> void:
	train_root = Node3D.new()
	train_root.name = "Ambient_Commuter_Train_3D"
	add_child(train_root)
	var body := _material(Color(0.08, 0.28, 0.42), 0.38, 0.34)
	var roof := _material(Color(0.17, 0.20, 0.23), 0.48, 0.32)
	var glass := _material(Color(0.025, 0.12, 0.18), 0.58, 0.2)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color.a = 0.48
	var trim := _material(Color(0.88, 0.66, 0.18), 0.55, 0.28)
	var rubber := _material(Color(0.025, 0.028, 0.032))
	for carriage_index in range(4):
		var carriage := Node3D.new()
		carriage.name = "Train_Carriage_%02d" % carriage_index
		carriage.position.z = -float(carriage_index) * 17.0
		train_root.add_child(carriage)
		_box(carriage, "Carriage_Underframe", Vector3(3.0, 0.55, 15.5), Vector3(0.0, 0.05, 0.0), roof)
		var shell := Node3D.new()
		shell.name = "Carriage_Main_Shell"
		carriage.add_child(shell)
		for side in [-1.0,1.0]:
			_box(shell,"Carriage_Side_Lower_Panel",Vector3(0.16,0.88,15.7),Vector3(side*1.55,0.88,0.0),body)
			_box(shell,"Carriage_Side_Upper_Panel",Vector3(0.16,0.48,15.7),Vector3(side*1.55,3.03,0.0),body)
			for post_z in [-7.1,-4.8,-2.4,0.0,2.4,4.8,7.1]:
				_box(shell,"Carriage_Window_Pillar",Vector3(0.16,1.15,0.12),Vector3(side*1.55,2.12,post_z),body)
		for end_side in [-1.0,1.0]:
			_box(shell,"Carriage_End_Wall",Vector3(3.12,3.0,0.16),Vector3(0.0,1.78,end_side*7.86),body)
		_box(carriage, "Carriage_Roof", Vector3(3.25, 0.22, 15.95), Vector3(0.0, 3.42, 0.0), roof)
		_box(carriage, "Carriage_Waist_Accent", Vector3(3.18, 0.16, 15.85), Vector3(0.0, 0.82, 0.0), trim)
		for window_index in range(6):
			var z := -6.0 + float(window_index) * 2.4
			for side in [-1.0, 1.0]:
				_box(carriage, "Passenger_Window", Vector3(0.045, 1.05, 1.55), Vector3(side * 1.59, 2.15, z), glass)
		for wheel_z in [-5.5, 5.5]:
			for side in [-1.0, 1.0]:
				_cylinder(carriage, "Rail_Bogie_Wheel", 0.48, 0.22, Vector3(side * 1.55, -0.18, wheel_z), rubber, Vector3(0.0, 0.0, PI * 0.5))
				_cylinder(carriage, "Bogie_Hub", 0.18, 0.24, Vector3(side * 1.55, -0.18, wheel_z), trim, Vector3(0.0, 0.0, PI * 0.5))
	for carriage in train_root.get_children():
		if not carriage is Node3D:
			continue
		for side in [-1.0,1.0]:
			var door := Node3D.new()
			door.name = "Passenger_Door_Left" if side < 0.0 else "Passenger_Door_Right"
			door.position = Vector3(side*1.53,1.65,0.0)
			carriage.add_child(door)
			_box(door,"Door_Glass",Vector3(0.05,1.75,1.05),Vector3.ZERO,glass)
			_box(door,"Door_Frame_Left",Vector3(0.08,1.9,0.10),Vector3(0.0,0.0,-0.54),roof)
			_box(door,"Door_Frame_Right",Vector3(0.08,1.9,0.10),Vector3(0.0,0.0,0.54),roof)
			_box(door,"Door_Frame_Top",Vector3(0.08,0.10,1.18),Vector3(0.0,0.90,0.0),roof)
			_box(door,"Door_Frame_Bottom",Vector3(0.08,0.10,1.18),Vector3(0.0,-0.90,0.0),roof)
			for seat_z in [-5.0,-2.0,2.0,5.0]:
				_box(carriage,"Passenger_Seat",Vector3(0.68,0.16,0.78),Vector3(side*0.72,1.0,seat_z),trim)
				_box(carriage,"Seat_Backrest",Vector3(0.12,0.72,0.78),Vector3(side*1.0,1.38,seat_z),trim)
		for passenger_index in range(4):
			var passenger := Node3D.new()
			passenger.name = "Passenger_Visible_Silhouette"
			passenger.position = Vector3(-0.42 if passenger_index%2==0 else 0.42,1.10,-4.5+float(passenger_index)*3.0)
			passenger.set_meta("base_y",1.10)
			carriage.add_child(passenger)
			_cylinder(passenger,"Passenger_Torso",0.20,0.62,Vector3(0.0,0.34,0.0),body)
			_sphere(passenger,"Passenger_Head",Vector3(0.17,0.19,0.17),Vector3(0.0,0.78,0.0),trim)

	_box(train_root, "Front_Headlight_Bar", Vector3(2.4, 0.22, 0.08), Vector3(0.0, 1.05, 7.95), trim)
	var white_lamp := StandardMaterial3D.new()
	white_lamp.albedo_color = Color(0.85,0.94,1.0)
	white_lamp.emission_enabled = true
	white_lamp.emission = Color(0.65,0.85,1.0)
	white_lamp.emission_energy_multiplier = 2.2
	var red_lamp := StandardMaterial3D.new()
	red_lamp.albedo_color = Color(0.9,0.03,0.02)
	red_lamp.emission_enabled = true
	red_lamp.emission = Color(1.0,0.01,0.005)
	red_lamp.emission_energy_multiplier = 1.8
	for side in [-1.0,1.0]:
		_sphere(train_root,"Train_Front_Headlamp",Vector3(0.20,0.18,0.10),Vector3(side*0.95,1.08,8.05),white_lamp)
		_sphere(train_root,"Train_Rear_Tail_Lamp",Vector3(0.18,0.16,0.08),Vector3(side*0.95,1.08,-59.0),red_lamp)
	var route_board := Label3D.new()
	route_board.name = "Train_Route_Destination_Display"
	route_board.text = "DHAKA  •  AIRPORT  •  CENTRAL"
	route_board.font_size = 22
	route_board.pixel_size = 0.008
	route_board.position = Vector3(0.0,2.75,8.02)
	route_board.modulate = Color(0.65,0.95,1.0)
	train_root.add_child(route_board)


func _build_additional_rail_services() -> void:
	for service_index in range(3):
		var service := train_root.duplicate() as Node3D
		if service_index == 0:
			service.name = "Ambient_Express_Train_3D"
			service.position = Vector3(-495.0,1.25,-185.0)
		elif service_index == 1:
			service.name = "Ambient_Local_Train_3D"
			service.position = Vector3(-480.0,1.25,80.0)
		else:
			service.name = "Ambient_Airport_Shuttle_Train_3D"
			service.position = Vector3(-480.0,1.25,0.0)
			service.rotation.y = PI*0.25
		add_child(service)
		rail_service_roots.append(service)


func _build_aircraft() -> void:
	aircraft_root = Node3D.new()
	aircraft_root.name = "Ambient_Regional_Aircraft_3D"
	add_child(aircraft_root)
	var fuselage := _material(Color(0.82, 0.84, 0.83), 0.18, 0.38)
	var wing := _material(Color(0.64, 0.69, 0.72), 0.32, 0.36)
	var glass := _material(Color(0.025, 0.10, 0.16), 0.6, 0.2)
	var accent := _material(Color(0.08, 0.35, 0.52), 0.38, 0.3)
	_box(aircraft_root, "Aircraft_Fuselage", Vector3(2.25, 2.2, 17.0), Vector3.ZERO, fuselage)
	_box(aircraft_root, "Aircraft_Main_Wing", Vector3(28.0, 0.38, 3.5), Vector3(0.0, -0.28, -0.8), wing)
	_box(aircraft_root, "Aircraft_Tail_Wing", Vector3(9.0, 0.26, 1.8), Vector3(0.0, 0.9, -7.0), wing)
	_box(aircraft_root, "Aircraft_Vertical_Fin", Vector3(0.35, 3.2, 2.3), Vector3(0.0, 1.8, -7.0), accent)
	_box(aircraft_root, "Aircraft_Cockpit_Glazing", Vector3(1.7, 0.85, 1.6), Vector3(0.0, 1.15, 7.3), glass)
	_box(aircraft_root, "Aircraft_Nose_Cone", Vector3(1.65, 1.45, 2.0), Vector3(0.0, -0.02, 9.15), accent)
	_box(aircraft_root, "Aircraft_Engine_Left", Vector3(1.35, 1.15, 3.5), Vector3(-7.0, -0.55, -0.65), accent)
	_box(aircraft_root, "Aircraft_Engine_Right", Vector3(1.35, 1.15, 3.5), Vector3(7.0, -0.55, -0.65), accent)
	for side in [-1.0, 1.0]:
		_cylinder(aircraft_root, "Aircraft_Landing_Gear_Strut", 0.09, 1.25, Vector3(side * 4.0, -1.15, 1.2), wing)
		_cylinder(aircraft_root, "Aircraft_Landing_Wheel", 0.42, 0.22, Vector3(side * 4.0, -1.72, 1.2), _material(Color(0.025,0.03,0.035)), Vector3(0,0,PI*0.5))
	_cylinder(aircraft_root, "Aircraft_Nose_Gear", 0.07, 0.85, Vector3(0.0,-1.15,6.8), wing)
	_cylinder(aircraft_root, "Aircraft_Nose_Wheel", 0.30, 0.18, Vector3(0.0,-1.55,6.8), _material(Color(0.025,0.03,0.035)), Vector3(0,0,PI*0.5))
	for window_index in range(9):
		var z := 4.6 - float(window_index) * 1.12
		for side in [-1.0, 1.0]:
			_sphere(aircraft_root, "Passenger_Cabin_Window", Vector3(0.07, 0.16, 0.23), Vector3(side * 1.13, 0.48, z), glass)
	for side in [-1.0, 1.0]:
		_box(aircraft_root, "Engine_Nacelle", Vector3(1.1, 1.0, 3.3), Vector3(side * 7.0, -0.48, -0.6), accent)


func _build_helicopter() -> void:
	helicopter_root = Node3D.new()
	helicopter_root.name = "Ambient_Utility_Helicopter_3D"
	add_child(helicopter_root)
	var paint := _material(Color(0.13, 0.30, 0.24), 0.34, 0.38)
	var glass := _material(Color(0.02, 0.10, 0.15), 0.55, 0.18)
	var metal := _material(Color(0.28, 0.31, 0.32), 0.78, 0.28)
	_sphere(helicopter_root, "Helicopter_Cabin", Vector3(2.2, 1.55, 3.2), Vector3.ZERO, paint)
	_sphere(helicopter_root, "Helicopter_Cockpit_Glass", Vector3(1.8, 1.0, 1.2), Vector3(0.0, 0.25, 2.1), glass)
	_cylinder(helicopter_root, "Tail_Boom", 0.28, 7.0, Vector3(0.0, 0.35, -4.6), paint, Vector3(PI * 0.5, 0.0, 0.0))
	_box(helicopter_root, "Tail_Fin", Vector3(0.22, 1.6, 1.0), Vector3(0.0, 1.0, -7.7), paint)
	var rotor := Node3D.new()
	rotor.name = "Main_Rotor_Spin_Pivot"
	rotor.position.y = 1.85
	helicopter_root.add_child(rotor)
	_box(rotor, "Rotor_Blade_A", Vector3(15.0, 0.10, 0.32), Vector3.ZERO, metal)
	_box(rotor, "Rotor_Blade_B", Vector3(0.32, 0.10, 15.0), Vector3.ZERO, metal)
	_rotors.append(rotor)
	var tail_rotor := Node3D.new()
	tail_rotor.name = "Tail_Rotor_Spin_Pivot"
	tail_rotor.position = Vector3(0.0, 0.75, -7.7)
	helicopter_root.add_child(tail_rotor)
	_box(tail_rotor, "Tail_Rotor_A", Vector3(1.8, 0.12, 0.16), Vector3.ZERO, metal)
	_box(tail_rotor, "Tail_Rotor_B", Vector3(0.16, 1.8, 0.12), Vector3.ZERO, metal)
	_rotors.append(tail_rotor)
	for side in [-1.0, 1.0]:
		_cylinder(helicopter_root, "Landing_Skid", 0.09, 5.2, Vector3(side * 1.6, -1.35, 0.0), metal, Vector3(0.0, 0.0, PI * 0.5))


func _build_watercraft() -> void:
	var hull_colors: Array[Color] = [Color(0.90, 0.30, 0.10), Color(0.08, 0.32, 0.48), Color(0.20, 0.30, 0.22)]
	var names: Array[String] = ["Speedboat", "Passenger_Ferry", "Fishing_Boat"]
	for index in range(3):
		var boat := Node3D.new()
		boat.name = "Ambient_%s_3D" % names[index]
		add_child(boat)
		boat_roots.append(boat)
		var hull := _material(hull_colors[index], 0.38, 0.32)
		var deck := _material(Color(0.72, 0.73, 0.69), 0.18, 0.48)
		var glass := _material(Color(0.025, 0.12, 0.17), 0.58, 0.2)
		var size := Vector3(3.2, 0.7, 8.0) if index == 1 else Vector3(2.1, 0.62, 5.6)
		_box(boat, "Watercraft_Hull", size, Vector3(0.0, 0.0, 0.0), hull)
		var collision_body := AnimatableBody3D.new()
		collision_body.name = "Watercraft_Hull_Collision"
		collision_body.sync_to_physics = true
		boat.add_child(collision_body)
		var collision_shape := CollisionShape3D.new()
		var collision_box := BoxShape3D.new()
		collision_box.size = Vector3(size.x * 0.88, size.y * 0.82, size.z * 0.90)
		collision_shape.shape = collision_box
		collision_body.add_child(collision_shape)
		var wake := MeshInstance3D.new()
		wake.name = "Dynamic_Water_Wake"
		var wake_mesh := PlaneMesh.new()
		wake_mesh.size = Vector2(size.x * 2.5, size.z * 2.4)
		wake.mesh = wake_mesh
		wake.rotation.x = -PI * 0.5
		wake.position = Vector3(0.0, -0.42, size.z * 0.68)
		var wake_material := StandardMaterial3D.new()
		wake_material.albedo_color = Color(0.72, 0.88, 0.94, 0.20)
		wake_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		wake_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		wake.material_override = wake_material
		boat.add_child(wake)
		water_wakes.append(wake)
		_box(boat, "Deck_Surface", Vector3(size.x * 0.86, 0.16, size.z * 0.82), Vector3(0.0, 0.42, -0.12), deck)
		var cabin_size := Vector3(2.3, 1.15, 2.2) if index == 1 else Vector3(1.25, 0.9, 1.5)
		_box(boat, "Cabin_Structure", cabin_size, Vector3(0.0, 1.0, -0.35), deck)
		_box(boat, "Cabin_Windshield", Vector3(cabin_size.x * 0.82, 0.52, 0.06), Vector3(0.0, 1.12, 0.48), glass)
		if index == 2:
			_cylinder(boat, "Fishing_Mast", 0.055, 3.0, Vector3(0.0, 2.4, -0.8), deck)
			_box(boat, "Fishing_Net_Frame", Vector3(2.8, 0.08, 0.08), Vector3(0.0, 2.8, -1.8), hull)
		if index == 1:
			for deck_side in [-1.0, 1.0]:
				for window_index in range(5):
					_box(boat, "Ferry_Passenger_Window", Vector3(0.06, 0.38, 0.55), Vector3(deck_side * 1.18, 1.45, -1.05 + float(window_index) * 0.48), glass)

func _build_road_fleet() -> void:
	# Keep specialised emergency/service silhouettes, then add the authored
	# WorldKit vehicle family as the primary everyday road traffic set.
	var service_specs: Array[Dictionary] = [
		{"id":"Bicycle","kind":"bike","color":Color(0.82,0.12,0.06),"scale":0.7},
		{"id":"Cargo_Truck","kind":"truck","color":Color(0.20,0.28,0.36),"scale":1.55},
		{"id":"Delivery_Van","kind":"van","color":Color(0.82,0.84,0.80),"scale":1.0},
		{"id":"Dhaka_Taxi","kind":"taxi","color":Color(0.88,0.66,0.10),"scale":0.92},
		{"id":"Ambulance","kind":"ambulance","color":Color(0.88,0.90,0.88),"scale":1.0},
		{"id":"Fire_Engine","kind":"fire","color":Color(0.72,0.035,0.025),"scale":1.28},
		{"id":"Police_Motorcycle","kind":"police_bike","color":Color(0.04,0.12,0.22),"scale":0.72}
	]
	for spec in service_specs:
		var actor := Node3D.new()
		actor.name = "Ambient_%s_3D" % spec.id
		actor.scale = Vector3.ONE * float(spec.scale)
		actor.set_meta("traffic_speed_factor", 1.0)
		add_child(actor)
		road_fleet_roots.append(actor)
		_build_road_vehicle_geometry(actor, String(spec.kind), spec.color)

	var authored_specs: Array[Dictionary] = [
		{"id":"Sedan","asset":"Traffic_Sedan","speed":1.00},
		{"id":"SUV","asset":"Traffic_SUV","speed":0.92},
		{"id":"Microbus","asset":"Traffic_Microbus","speed":0.84},
		{"id":"Pickup","asset":"Traffic_Pickup","speed":0.88},
		{"id":"MPV","asset":"Traffic_MPV","speed":0.90},
		{"id":"CityBus","asset":"City_Bus","speed":0.72}
	]
	for spec in authored_specs:
		var actor := Node3D.new()
		actor.name = "Ambient_%s_Authored_GLB" % String(spec.id)
		actor.set_meta("authored_worldkit_asset", String(spec.asset))
		actor.set_meta("traffic_speed_factor", float(spec.speed))
		add_child(actor)
		road_fleet_roots.append(actor)
		var asset_path := "res://Assets/WorldKit/%s.glb" % String(spec.asset)
		var loaded_model: Node3D
		if ResourceLoader.exists(asset_path):
			var packed_asset := load(asset_path) as PackedScene
			if packed_asset != null:
				loaded_model = packed_asset.instantiate() as Node3D
		if loaded_model != null:
			loaded_model.name = String(spec.asset) + "_Production_Model"
			actor.add_child(loaded_model)
			actor.set_meta("production_glb_loaded", true)
		else:
			actor.set_meta("production_glb_loaded", false)
			_build_road_vehicle_geometry(actor, "van", Color(0.12,0.28,0.42))


func _build_road_vehicle_geometry(root: Node3D, kind: String, paint: Color) -> void:
	var body_mat := _material(paint, 0.28, 0.38)
	var dark := _material(Color(0.025,0.03,0.035))
	var glass := _material(Color(0.025,0.12,0.17), 0.55, 0.2)
	var metal := _material(Color(0.45,0.50,0.53), 0.75, 0.28)
	var light := _material(Color(0.95,0.82,0.48), 0.1, 0.24)
	if kind == "bike" or kind == "police_bike":
		for z in [-1.0,1.0]:
			_cylinder(root, "Bicycle_Rubber_Wheel", 0.48, 0.12, Vector3(0,0.58,z), dark, Vector3(0,0,PI*0.5))
			_cylinder(root, "Wheel_Hub", 0.09, 0.14, Vector3(0,0.58,z), metal, Vector3(0,0,PI*0.5))
		_box(root, "Bicycle_Frame_Top", Vector3(0.10,0.10,1.25), Vector3(0,1.0,0), body_mat)
		_box(root, "Bicycle_Frame_Down", Vector3(0.10,0.10,1.0), Vector3(0,0.78,0.12), metal)
		_box(root, "Bicycle_Handlebar", Vector3(0.85,0.08,0.08), Vector3(0,1.15,-0.85), metal)
		_box(root, "Bicycle_Seat", Vector3(0.35,0.09,0.18), Vector3(0,1.15,0.35), dark)
		_sphere(root, "Cyclist_Head", Vector3(0.22,0.25,0.22), Vector3(0,1.95,0.12), _material(Color(0.72,0.48,0.32)))
		_box(root, "Cyclist_Torso", Vector3(0.42,0.55,0.28), Vector3(0,1.55,0.12), body_mat)
		return
	var length := 6.8 if kind == "truck" or kind == "fire" else (5.2 if kind == "van" or kind == "ambulance" else 4.2)
	var width := 2.15 if kind == "truck" or kind == "fire" else 1.85
	_box(root, "Chassis", Vector3(width,0.38,length), Vector3(0,0.58,0), dark)
	_box(root, "Main_Body", Vector3(width,1.05,length*0.88), Vector3(0,1.18,0), body_mat)
	_box(root, "Cabin_Glass", Vector3(width*0.88,0.65,0.06), Vector3(0,1.65,-length*0.35), glass)
	_box(root, "Roof", Vector3(width*0.9,0.12,length*0.30), Vector3(0,2.0,-length*0.22), body_mat)
	# Distinct glazing, door seams, mirrors, bumpers and lamp clusters improve the
	# silhouettes while keeping the ambient fleet inexpensive on Android hardware.
	_box(root, "Front_Windshield", Vector3(width*0.82,0.62,0.055), Vector3(0,1.72,-length*0.39), glass)
	_box(root, "Rear_Window", Vector3(width*0.78,0.48,0.05), Vector3(0,1.68,length*0.39), glass)
	for side in [-1.0,1.0]:
		_box(root, "Side_Window_Front", Vector3(0.045,0.48,length*0.19), Vector3(side*width*0.505,1.70,-length*0.20), glass)
		_box(root, "Side_Window_Rear", Vector3(0.045,0.42,length*0.16), Vector3(side*width*0.505,1.68,length*0.17), glass)
		_box(root, "Door_Seam_Front", Vector3(0.025,0.88,0.035), Vector3(side*width*0.505,1.20,-length*0.08), metal)
		_box(root, "Door_Seam_Rear", Vector3(0.025,0.88,0.035), Vector3(side*width*0.505,1.20,length*0.20), metal)
		_box(root, "Side_Mirror", Vector3(0.20,0.13,0.24), Vector3(side*width*0.59,1.76,-length*0.30), metal)
	_box(root, "Front_Bumper", Vector3(width*1.02,0.16,0.18), Vector3(0,0.76,-length*0.47), metal)
	_box(root, "Rear_Bumper", Vector3(width*1.02,0.16,0.18), Vector3(0,0.76,length*0.47), metal)
	for side in [-1.0,1.0]:
		var headlamp := _box(root, "Headlamp", Vector3(0.28,0.18,0.07), Vector3(side*width*0.34,1.25,-length*0.445), light)
		var headlamp_mat := headlamp.material_override as StandardMaterial3D
		headlamp_mat.emission_enabled = true
		headlamp_mat.emission = Color(1.0,0.82,0.52)
		var tail_lamp := _box(root, "Tail_Lamp", Vector3(0.24,0.25,0.07), Vector3(side*width*0.36,1.25,length*0.445), _material(Color(0.72,0.025,0.015),0.05,0.3))
		var tail_mat := tail_lamp.material_override as StandardMaterial3D
		tail_mat.emission_enabled = true
		tail_mat.emission = Color(0.8,0.015,0.008)
	for z in [-length*0.32,length*0.32]:
		for side in [-1.0,1.0]:
			_cylinder(root,"Road_Tyre",0.48,0.22,Vector3(side*(width*0.5),0.52,z),dark,Vector3(0,0,PI*0.5))
			_cylinder(root,"Alloy_Hub",0.19,0.24,Vector3(side*(width*0.5),0.52,z),metal,Vector3(0,0,PI*0.5))
	if kind == "truck":
		# Dedicated freight body, cab separation, reinforced rails and rear loading hardware.
		_box(root,"Freight_Container",Vector3(width*0.94,2.2,length*0.55),Vector3(0,2.65,length*0.13),body_mat)
		_box(root,"Truck_Cab_Grille",Vector3(width*0.62,0.42,0.07),Vector3(0,1.05,-length*0.455),metal)
		_box(root,"Truck_Cab_Bumper_Guard",Vector3(width*0.92,0.12,0.18),Vector3(0,0.92,-length*0.49),metal)
		_box(root,"Truck_Rear_Loading_Gate",Vector3(width*0.78,1.75,0.10),Vector3(0,2.55,length*0.42),metal)
		for side in [-1.0,1.0]:
			_box(root,"Truck_Reflective_Safety_Stripe",Vector3(0.035,0.12,length*0.50),Vector3(side*width*0.485,1.72,0.13),_material(Color(0.92,0.68,0.10),0.15,0.35))
			for rib in range(7):
				_box(root,"Cargo_Rib",Vector3(0.06,2.0,0.07),Vector3(side*width*0.48,2.65,-1.3+float(rib)*0.48),metal)
	if kind == "van":
		_box(root,"Cargo_Roof",Vector3(width*0.94,0.95,length*0.48),Vector3(0,2.05,0.7),body_mat)
		for side in [-1.0,1.0]:
			_box(root,"Van_Sliding_Door_Rail",Vector3(0.035,0.045,length*0.38),Vector3(side*width*0.515,1.45,0.35),metal)
			_box(root,"Van_Cargo_Door_Handle",Vector3(0.05,0.08,0.24),Vector3(side*width*0.525,1.18,0.35),metal)
			_box(root,"Van_Service_Livery_Band",Vector3(0.035,0.22,length*0.52),Vector3(side*width*0.518,1.12,0.0),_material(Color(0.08,0.34,0.48),0.15,0.45))
	if kind == "ambulance":
		var medical_red := _material(Color(0.78,0.035,0.025),0.05,0.42)
		for side in [-1.0,1.0]:
			_box(root,"Ambulance_Red_Reflective_Band",Vector3(0.045,0.24,length*0.70),Vector3(side*width*0.52,1.08,0.0),medical_red)
			_box(root,"Ambulance_Medical_Cross_Vertical",Vector3(0.06,0.58,0.16),Vector3(side*width*0.535,1.55,0.35),medical_red)
			_box(root,"Ambulance_Medical_Cross_Horizontal",Vector3(0.06,0.16,0.58),Vector3(side*width*0.535,1.55,0.35),medical_red)
			_box(root,"Ambulance_Equipment_Compartment",Vector3(0.05,0.40,0.72),Vector3(side*width*0.535,1.55,1.35),metal)
	if kind == "fire":
		var fire_yellow := _material(Color(0.92,0.68,0.08),0.28,0.34)
		_box(root,"Fire_Engine_Pump_Panel",Vector3(width*0.70,0.62,0.08),Vector3(0,1.65,length*0.43),metal)
		_box(root,"Fire_Engine_Ladder_Rack",Vector3(width*0.58,0.12,length*0.66),Vector3(0,2.85,0.1),fire_yellow)
		for side in [-1.0,1.0]:
			_box(root,"Fire_Engine_Ladder_Rail",Vector3(0.09,0.10,length*0.68),Vector3(side*width*0.28,2.93,0.1),metal)
			_cylinder(root,"Fire_Engine_Hose_Reel",0.38,0.14,Vector3(side*width*0.36,2.05,length*0.20),dark,Vector3(PI*0.5,0,0))
			_cylinder(root,"Fire_Engine_Reel_Hub",0.13,0.16,Vector3(side*width*0.36,2.05,length*0.20),fire_yellow,Vector3(PI*0.5,0,0))
	if kind == "taxi":
		_box(root,"Taxi_Roof_Sign",Vector3(0.65,0.18,0.25),Vector3(0,2.12,0.05),light)
	if kind == "ambulance" or kind == "fire":
		var red_beacon := _box(root,"Emergency_Red_Light",Vector3(width*0.30,0.16,0.32),Vector3(-width*0.17,2.16,-0.1),_material(Color(0.9,0.025,0.015),0.1,0.22))
		var blue_beacon := _box(root,"Emergency_Blue_Light",Vector3(width*0.30,0.16,0.32),Vector3(width*0.17,2.16,-0.1),_material(Color(0.025,0.12,0.95),0.1,0.22))
		for beacon in [red_beacon, blue_beacon]:
			var beacon_mat := beacon.material_override as StandardMaterial3D
			beacon_mat.emission_enabled = true
			beacon_mat.emission = beacon_mat.albedo_color
			beacon_mat.emission_energy_multiplier = 1.35
	if kind == "fire":
		_box(root,"Fire_Engine_Equipment",Vector3(width*0.9,0.7,length*0.42),Vector3(0,2.2,1.2),metal)
		_box(root,"Fire_Engine_Front_Grille",Vector3(width*0.54,0.38,0.06),Vector3(0,1.12,-length*0.46),metal)
		for side in [-1.0,1.0]:
			_box(root,"Fire_Engine_Compartment_Handle",Vector3(0.06,0.10,0.35),Vector3(side*width*0.52,1.75,0.65),light)
	# Emergency lightbars are animated with alternating red/blue phases.
	if kind == "ambulance" or kind == "fire":
		var red_light := root.find_child("Emergency_Red_Light", true, false) as MeshInstance3D
		var blue_light := root.find_child("Emergency_Blue_Light", true, false) as MeshInstance3D
		if is_instance_valid(red_light) and is_instance_valid(blue_light):
			emergency_beacons.append({"red":red_light,"blue":blue_light,"phase":float(emergency_beacons.size())*0.55})



## Start a player-controlled transport session. The caller owns player visibility,
## camera hand-off and touch UI; this fleet owns vehicle motion and handling.
func begin_control(kind: String, pilot_position: Vector3) -> Dictionary:
	if is_instance_valid(controlled_transport):
		return {"success": false, "reason": "another transport is already controlled"}
	var target: Node3D
	match kind:
		"speedboat":
			target = boat_roots[0] if boat_roots.size() > 0 else null
		"passenger_ferry":
			target = boat_roots[1] if boat_roots.size() > 1 else null
		"fishing_boat":
			target = boat_roots[2] if boat_roots.size() > 2 else null
		"aircraft":
			target = aircraft_root
		"helicopter":
			target = helicopter_root
		"train":
			target = train_root
		_:
			return {"success": false, "reason": "unsupported transport"}
	if not is_instance_valid(target):
		return {"success": false, "reason": "transport is not available"}
	if kind != "train":
		target.global_position = pilot_position
	controlled_transport = target
	controlled_transport_kind = kind
	transport_speed = 0.0
	transport_throttle = 0.0
	transport_steer = 0.0
	transport_lift = 0.0
	if kind != "train":
		target.global_position = pilot_position
	target.visible = true
	return {"success": true, "kind": kind, "vehicle": target}


func set_transport_controls(throttle: float, steer: float, lift: float = 0.0) -> void:
	if not is_instance_valid(controlled_transport):
		return
	transport_throttle = clampf(throttle, -1.0, 1.0)
	transport_steer = clampf(steer, -1.0, 1.0)
	transport_lift = clampf(lift, -1.0, 1.0)


func end_control() -> Dictionary:
	if not is_instance_valid(controlled_transport):
		return {"success": false, "reason": "no active transport"}
	var released_kind := controlled_transport_kind
	controlled_transport = null
	controlled_transport_kind = ""
	transport_speed = 0.0
	transport_throttle = 0.0
	transport_steer = 0.0
	transport_lift = 0.0
	return {"success": true, "kind": released_kind}


func get_control_state() -> Dictionary:
	return {"active": is_instance_valid(controlled_transport), "kind": controlled_transport_kind, "speed": transport_speed}


func _update_controlled_transport(delta: float) -> void:
	if not is_instance_valid(controlled_transport):
		return
	if controlled_transport_kind == "train":
		transport_speed = move_toward(transport_speed, transport_throttle * 24.0, 4.5 * delta)
		var next_z := controlled_transport.global_position.z + transport_speed * delta
		if next_z > 450.0:
			next_z = -450.0
		elif next_z < -450.0:
			next_z = 450.0
		controlled_transport.global_position = Vector3(-510.0,1.25,next_z)
		controlled_transport.rotation = Vector3.ZERO
		_set_train_doors(absf(transport_speed) < 0.25)
		return
	var is_plane := controlled_transport_kind == "aircraft"
	var is_air := is_plane or controlled_transport_kind == "helicopter"
	var max_speed := 68.0 if is_plane else (34.0 if is_air else (23.0 if controlled_transport_kind == "speedboat" else 12.0))
	var acceleration := 10.0 if is_air else 7.0
	transport_speed = move_toward(transport_speed, transport_throttle * max_speed, acceleration * delta)
	var speed_ratio := clampf(absf(transport_speed) / max_speed, 0.0, 1.0)
	controlled_transport.rotate_y(-transport_steer * delta * (0.42 if is_air else 0.68) * clampf(absf(transport_speed) / 8.0, 0.18, 1.0))
	var forward := -controlled_transport.global_basis.z
	var proposed := controlled_transport.global_position + forward * transport_speed * delta
	if not is_air:
		# Horizontal sweep prevents a driven vessel from passing through solid banks,
		# piers and shoreline structures. Water remains traversable.
		var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state if get_world_3d() != null else null
		if space != null:
			var query := PhysicsRayQueryParameters3D.create(controlled_transport.global_position + Vector3.UP * 0.30, proposed + forward * 2.6 + Vector3.UP * 0.30)
			query.collide_with_areas = false
			var own_hull := controlled_transport.get_node_or_null("Watercraft_Hull_Collision") as AnimatableBody3D
			if is_instance_valid(own_hull):
				query.exclude = [own_hull.get_rid()]
			var collision := space.intersect_ray(query)
			if not collision.is_empty():
				transport_speed = move_toward(transport_speed, 0.0, 26.0 * delta)
				proposed = controlled_transport.global_position + forward * transport_speed * delta
				watercraft_collision_count += 1
		controlled_transport.global_position = proposed
		controlled_transport.global_position.y = 1.12 + sin(elapsed * 2.2) * 0.055 + sin(elapsed * 3.7) * 0.018
		controlled_transport.rotation.z = lerpf(controlled_transport.rotation.z, -transport_steer * 0.11 * speed_ratio, delta * 2.2)
		controlled_transport.rotation.x = lerpf(controlled_transport.rotation.x, -transport_throttle * 0.035, delta * 1.5)
	elif is_plane:
		# Fixed-wing lift is airspeed-dependent. Below stall speed the aircraft sinks;
		# lift input controls pitch/climb rather than directly teleporting altitude.
		var lift_factor := clampf((absf(transport_speed) - 12.0) / 25.0, 0.0, 1.25)
		var lift_acceleration := lift_factor * 8.2 - 9.81 + transport_lift * 8.0
		aircraft_vertical_speed = clampf(aircraft_vertical_speed + lift_acceleration * delta, -18.0, 12.0)
		if controlled_transport.global_position.y <= 2.2 and aircraft_vertical_speed < 0.0:
			aircraft_vertical_speed = 0.0
			transport_speed = move_toward(transport_speed, 0.0, 5.0 * delta)
		controlled_transport.global_position = proposed
		controlled_transport.global_position.y = clampf(controlled_transport.global_position.y + aircraft_vertical_speed * delta, 2.0, 180.0)
		aircraft_pitch = lerpf(aircraft_pitch, clampf(transport_lift * 0.10 - (1.0 - lift_factor) * 0.08, -0.18, 0.18), delta * 1.8)
		aircraft_bank = lerpf(aircraft_bank, -transport_steer * 0.42 * speed_ratio, delta * 2.2)
		controlled_transport.rotation.x = aircraft_pitch
		controlled_transport.rotation.z = aircraft_bank
	else:
		# Helicopter collective controls vertical speed with inertia and a soft ground clamp.
		aircraft_vertical_speed = move_toward(aircraft_vertical_speed, transport_lift * 7.5, delta * 5.0)
		controlled_transport.global_position = proposed
		controlled_transport.global_position.y = clampf(controlled_transport.global_position.y + aircraft_vertical_speed * delta, 2.8, 95.0)
		controlled_transport.rotation.x = lerpf(controlled_transport.rotation.x, -transport_throttle * 0.06, delta * 1.4)
		controlled_transport.rotation.z = lerpf(controlled_transport.rotation.z, -transport_steer * 0.22, delta * 2.0)
	_update_water_wakes()


func get_road_fleet_audit() -> Dictionary:
	var authored_loaded := 0
	var authored_expected := 0
	var model_children := 0
	var asset_names: Array[String] = []
	for actor in road_fleet_roots:
		if not is_instance_valid(actor):
			continue
		if actor.has_meta("authored_worldkit_asset"):
			authored_expected += 1
			asset_names.append(String(actor.get_meta("authored_worldkit_asset")))
			if bool(actor.get_meta("production_glb_loaded", false)):
				authored_loaded += 1
				model_children += actor.get_child_count()
	return {
		"total_road_actors": road_fleet_roots.size(),
		"authored_expected": authored_expected,
		"authored_loaded": authored_loaded,
		"authored_missing": authored_expected - authored_loaded,
		"model_children": model_children,
		"asset_names": asset_names
	}


func get_transport_physics_audit() -> Dictionary:
	return {"watercraft_collision_count": watercraft_collision_count, "aircraft_vertical_speed": aircraft_vertical_speed, "aircraft_pitch": aircraft_pitch, "aircraft_bank": aircraft_bank, "emergency_beacons": emergency_beacons.size(), "water_wakes": water_wakes.size()}


func _update_emergency_beacons() -> void:
	for entry in emergency_beacons:
		var red := entry.get("red") as MeshInstance3D
		var blue := entry.get("blue") as MeshInstance3D
		if not is_instance_valid(red) or not is_instance_valid(blue):
			continue
		var phase := fposmod(elapsed * 7.5 + float(entry.get("phase", 0.0)), TAU)
		var red_on := sin(phase) > 0.12
		var red_mat := red.material_override as StandardMaterial3D
		var blue_mat := blue.material_override as StandardMaterial3D
		red_mat.emission_energy_multiplier = 3.2 if red_on else 0.08
		blue_mat.emission_energy_multiplier = 3.2 if not red_on else 0.08
		red.scale = Vector3.ONE if red_on else Vector3.ONE * 0.82
		blue.scale = Vector3.ONE if not red_on else Vector3.ONE * 0.82


func _update_water_wakes() -> void:
	for index in range(mini(water_wakes.size(), boat_roots.size())):
		var wake := water_wakes[index]
		if not is_instance_valid(wake):
			continue
		var boat := boat_roots[index]
		var speed_factor := clampf(absf(transport_speed) / 22.0, 0.0, 1.0) if boat == controlled_transport else 0.38
		wake.visible = speed_factor > 0.025
		wake.scale = Vector3(0.35 + speed_factor * 0.9, 1.0, 0.45 + speed_factor * 1.25)
		var mat := wake.material_override as StandardMaterial3D
		if mat != null:
			var wake_color := mat.albedo_color
			wake_color.a = 0.08 + speed_factor * 0.22
			mat.albedo_color = wake_color


