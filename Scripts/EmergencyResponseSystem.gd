extends Node3D
class_name EmergencyResponseSystem

signal unit_arrived(pedestrian_name: String, incident_state: String)

const MAX_ACTIVE_UNITS := 2
const MAX_PENDING_CALLS := 8
const RESPONSE_SPEED := 8.5
const ARRIVAL_DISTANCE := 2.2

var pending_calls: Array[Dictionary] = []
var active_units: Array[Dictionary] = []
var response_count := 0


func dispatch(event: Dictionary, spawn_position: Vector3) -> bool:
	if pending_calls.size() >= MAX_PENDING_CALLS:
		return false
	var pedestrian_name := String(event.get("name", "Pedestrian"))
	for existing in pending_calls:
		if String(existing.get("name", "")) == pedestrian_name:
			return false
	for unit in active_units:
		if String(unit.get("pedestrian_name", "")) == pedestrian_name:
			return false
	pending_calls.append({
		"name": pedestrian_name,
		"target": event.get("position", spawn_position),
		"incident_state": String(event.get("state", "injured")),
		"spawn": spawn_position
	})
	_dispatch_waiting_calls()
	return true


func _process(delta: float) -> void:
	_dispatch_waiting_calls()
	for unit_index in range(active_units.size() - 1, -1, -1):
		var unit: Dictionary = active_units[unit_index]
		var vehicle := unit["vehicle"] as Node3D
		if not is_instance_valid(vehicle):
			active_units.remove_at(unit_index)
			continue
		unit["beacon_timer"] = float(unit.get("beacon_timer", 0.0)) + delta
		if float(unit["beacon_timer"]) >= 0.22:
			unit["beacon_timer"] = 0.0
			var flash_on := not bool(unit.get("flash_on", false))
			unit["flash_on"] = flash_on
			(unit["red_light"] as OmniLight3D).visible = flash_on
			(unit["blue_light"] as OmniLight3D).visible = not flash_on
		var phase := String(unit.get("phase", "enroute"))
		if phase == "enroute":
			var target: Vector3 = unit["target"]
			var offset := target - vehicle.global_position
			if offset.length() <= ARRIVAL_DISTANCE:
				unit["phase"] = "onscene"
				unit["scene_timer"] = 4.0
				_set_siren_active(vehicle, false)
				unit_arrived.emit(String(unit["pedestrian_name"]), String(unit["incident_state"]))
			else:
				var direction := offset.normalized()
				vehicle.global_position = vehicle.global_position.move_toward(target, RESPONSE_SPEED * delta)
				if direction.length_squared() > 0.001:
					vehicle.rotation.y = lerp_angle(vehicle.rotation.y, atan2(-direction.x, -direction.z), minf(1.0, delta * 5.0))
		elif phase == "onscene":
			unit["scene_timer"] = maxf(0.0, float(unit.get("scene_timer", 0.0)) - delta)
			if float(unit["scene_timer"]) <= 0.0:
				unit["phase"] = "returning"
		elif phase == "returning":
			var spawn: Vector3 = unit["spawn"]
			var offset := spawn - vehicle.global_position
			if offset.length() <= ARRIVAL_DISTANCE:
				_set_siren_active(vehicle, false)
				vehicle.queue_free()
				active_units.remove_at(unit_index)
			else:
				var direction := offset.normalized()
				vehicle.global_position = vehicle.global_position.move_toward(spawn, RESPONSE_SPEED * delta)
				if direction.length_squared() > 0.001:
					vehicle.rotation.y = lerp_angle(vehicle.rotation.y, atan2(-direction.x, -direction.z), minf(1.0, delta * 5.0))
		_dispatch_waiting_calls()


func _set_siren_active(vehicle: Node3D, active: bool) -> void:
	var siren := vehicle.get_node_or_null("Emergency_Siren") as AudioStreamPlayer3D
	if siren == null:
		return
	if active and not siren.playing:
		siren.play()
	elif not active and siren.playing:
		siren.stop()


func _dispatch_waiting_calls() -> void:
	while not pending_calls.is_empty() and active_units.size() < MAX_ACTIVE_UNITS:
		var call: Dictionary = pending_calls.pop_front()
		var ambulance := _build_ambulance()
		add_child(ambulance)
		ambulance.global_position = call["spawn"]
		var siren := ambulance.get_node_or_null("Emergency_Siren") as AudioStreamPlayer3D
		if siren != null:
			siren.play()
		active_units.append({
			"vehicle": ambulance,
			"pedestrian_name": String(call["name"]),
			"target": call["target"],
			"incident_state": String(call["incident_state"]),
			"spawn": call["spawn"],
			"phase": "enroute",
			"scene_timer": 0.0,
			"beacon_timer": 0.0,
			"flash_on": true,
			"red_light": ambulance.get_node("Emergency_Red_Light"),
			"blue_light": ambulance.get_node("Emergency_Blue_Light")
		})
		response_count += 1


func _make_siren_stream() -> AudioStreamWAV:
	# A compact, generated two-tone emergency siren; no external audio asset required.
	var sample_rate := 22050
	var duration := 1.0
	var frames := int(sample_rate * duration)
	var bytes := PackedByteArray()
	bytes.resize(frames * 2)
	for sample_index in range(frames):
		var time := float(sample_index) / float(sample_rate)
		var cycle_time := fposmod(time, 1.0)
		var frequency := 780.0 if cycle_time < 0.5 else 980.0
		var phase := TAU * frequency * time
		var sample := (sin(phase) * 0.72 + sin(phase * 2.0) * 0.12) * 0.24
		bytes.encode_s16(sample_index * 2, int(clampf(sample, -1.0, 1.0) * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.stereo = false
	stream.data = bytes
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = frames
	return stream


func _build_ambulance() -> Node3D:
	var vehicle := Node3D.new()
	vehicle.name = "Dhaka_Emergency_Ambulance"
	var body := _box(vehicle, Vector3(1.85, 0.72, 3.8), Vector3(0.0, 0.66, 0.0), Color(0.88, 0.90, 0.88))
	body.name = "Ambulance_Body"
	_box(vehicle, Vector3(1.55, 0.68, 1.72), Vector3(0.0, 1.30, -0.28), Color(0.12, 0.20, 0.25))
	_box(vehicle, Vector3(1.92, 0.16, 0.14), Vector3(0.0, 0.72, -1.94), Color(0.82, 0.035, 0.035))
	_box(vehicle, Vector3(1.92, 0.16, 0.14), Vector3(0.0, 0.72, 1.94), Color(0.82, 0.035, 0.035))
	for side in [-1.0, 1.0]:
		_box(vehicle, Vector3(0.055, 0.18, 2.5), Vector3(side * 0.94, 0.72, 0.0), Color(0.82, 0.035, 0.035))
		for z in [-1.18, 1.18]:
			var wheel := MeshInstance3D.new()
			var wheel_mesh := CylinderMesh.new()
			wheel_mesh.top_radius = 0.31
			wheel_mesh.bottom_radius = 0.31
			wheel_mesh.height = 0.18
			wheel.mesh = wheel_mesh
			wheel.rotation.z = PI * 0.5
			wheel.position = Vector3(side * 0.96, 0.32, z)
			wheel.material_override = _material(Color(0.025, 0.03, 0.035))
			vehicle.add_child(wheel)
	var siren := AudioStreamPlayer3D.new()
	siren.name = "Emergency_Siren"
	siren.stream = _make_siren_stream()
	siren.volume_db = -8.0
	siren.unit_size = 7.0
	siren.max_distance = 58.0
	siren.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	vehicle.add_child(siren)
	var roof_bar := _box(vehicle, Vector3(1.0, 0.10, 0.24), Vector3(0.0, 1.72, -0.18), Color(0.08, 0.10, 0.12))
	roof_bar.name = "Emergency_Lightbar"
	var red_light := OmniLight3D.new()
	red_light.name = "Emergency_Red_Light"
	red_light.position = Vector3(-0.28, 1.82, -0.18)
	red_light.light_color = Color(1.0, 0.025, 0.015)
	red_light.light_energy = 1.8
	red_light.omni_range = 7.0
	vehicle.add_child(red_light)
	var blue_light := OmniLight3D.new()
	blue_light.name = "Emergency_Blue_Light"
	blue_light.position = Vector3(0.28, 1.82, -0.18)
	blue_light.light_color = Color(0.025, 0.18, 1.0)
	blue_light.light_energy = 1.8
	blue_light.omni_range = 7.0
	blue_light.visible = false
	vehicle.add_child(blue_light)
	var cross_material := _material(Color(0.80, 0.035, 0.035))
	cross_material.emission_enabled = true
	cross_material.emission = Color(0.35, 0.008, 0.008)
	cross_material.emission_energy_multiplier = 0.2
	var cross_vertical := _box(vehicle, Vector3(0.14, 0.54, 0.035), Vector3(0.0, 0.92, -1.99), Color.WHITE)
	cross_vertical.material_override = cross_material
	var cross_horizontal := _box(vehicle, Vector3(0.62, 0.14, 0.035), Vector3(0.0, 0.92, -1.99), Color.WHITE)
	cross_horizontal.material_override = cross_material
	return vehicle


func _box(parent: Node3D, size: Vector3, position: Vector3, color: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = position
	instance.material_override = _material(color)
	parent.add_child(instance)
	return instance


func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.62
	return material
