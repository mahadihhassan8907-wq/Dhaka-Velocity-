extends Node
## Layered environmental audio beds. Generated loops are placeholder synthesis;
## replace with licensed/recorded field assets when production recordings exist.
var beds: Dictionary = {}
var weather_state := "clear"
var time_of_day := 0.5
var spatial_beds: Dictionary = {}
var interior_muffle_active := false
var occlusion_scan_timer := 0.0
var occlusion_scan_interval := 0.25
var occluded_spatial_beds := 0
var spatial_occlusion_checks := 0


func _ready() -> void:
	_add_bed("city", 82.0, -22.0, 0.38)
	_add_bed("river", 128.0, -25.0, 0.18)
	_add_bed("wind", 54.0, -27.0, 0.12)
	_add_bed("night_insects", 310.0, -30.0, 0.08)
	_add_spatial_bed("city", null, Vector3.ZERO, 86.0, -25.0, 0.22, 145.0)
	_add_spatial_bed("traffic", null, Vector3(0.0, 0.0, -16.0), 112.0, -24.0, 0.18, 95.0)
	var world_root := get_parent()
	if world_root != null:
		var river_habitat := world_root.find_child("Buriganga_River_Water", true, false) as Node3D
		var port_habitat := world_root.find_child("South_River_Port", true, false) as Node3D
		_add_spatial_bed("river", river_habitat, Vector3(0.0, 0.0, 0.0), 138.0, -27.0, 0.20, 125.0)
		_add_spatial_bed("port", port_habitat, Vector3(0.0, 0.0, 0.0), 174.0, -29.0, 0.15, 105.0)


func _process(delta: float) -> void:
	var parent := get_parent()
	if parent != null:
		if parent.get("time_of_day") != null:
			time_of_day = float(parent.get("time_of_day"))
		var weather_node := parent.get_node_or_null("Weather_Controller")
		if weather_node != null and weather_node.has_method("get_weather_audit"):
			var weather_audit: Dictionary = weather_node.call("get_weather_audit")
			weather_state = "rain" if bool(weather_audit.get("rain_enabled", false)) else "clear"
	var night := clampf((absf(time_of_day - 0.5) - 0.20) * 5.0, 0.0, 1.0)
	interior_muffle_active = parent != null and int(parent.get("active_property_interior_index")) >= 0 if parent != null else false
	occlusion_scan_timer += delta
	if occlusion_scan_timer >= occlusion_scan_interval:
		occlusion_scan_timer = 0.0
		_update_spatial_occlusion(parent)
	if beds.has("night_insects"):
		(beds["night_insects"] as AudioStreamPlayer).volume_db = lerpf(-38.0, -23.0, night)
	if beds.has("wind"):
		(beds["wind"] as AudioStreamPlayer).volume_db = -27.0 + (2.0 if weather_state.contains("rain") or weather_state.contains("storm") else 0.0)
	for key in spatial_beds:
		var spatial_player := spatial_beds[key] as AudioStreamPlayer3D
		if not is_instance_valid(spatial_player):
			continue
		var base_volume := float(spatial_player.get_meta("base_volume_db", -26.0))
		var weather_boost := 1.5 if weather_state.contains("rain") and String(key) in ["river", "port"] else 0.0
		spatial_player.volume_db = base_volume + weather_boost - (11.0 if interior_muffle_active else 0.0)


func _update_spatial_occlusion(world_root: Node) -> void:
	occluded_spatial_beds = 0
	if world_root == null or spatial_beds.is_empty():
		return
	var listener: Node3D = world_root.get("player") as Node3D
	if not is_instance_valid(listener):
		listener = world_root.get("car") as Node3D
	if not is_instance_valid(listener):
		return
	var world := listener.get_world_3d()
	if world == null:
		return
	var excluded: Array[RID] = []
	if listener is CollisionObject3D:
		excluded.append((listener as CollisionObject3D).get_rid())
	var vehicle: Node3D = world_root.get("car") as Node3D
	if is_instance_valid(vehicle) and vehicle is CollisionObject3D and vehicle != listener:
		excluded.append((vehicle as CollisionObject3D).get_rid())
	var listener_point := listener.global_position + Vector3.UP * 1.25
	for key in spatial_beds:
		var spatial_player := spatial_beds[key] as AudioStreamPlayer3D
		if not is_instance_valid(spatial_player):
			continue
		spatial_occlusion_checks += 1
		var source_point := spatial_player.global_position
		var query := PhysicsRayQueryParameters3D.create(listener_point, source_point)
		query.exclude = excluded
		query.collide_with_areas = false
		var blocked := false
		if listener_point.distance_squared_to(source_point) > 1.0:
			blocked = not world.direct_space_state.intersect_ray(query).is_empty()
		if blocked:
			occluded_spatial_beds += 1
		spatial_player.set_meta("occluded", blocked)
		var target_cutoff := 4200.0 if blocked or interior_muffle_active else 20500.0
		var target_attenuation := -8.0 if blocked else 0.0
		# Smooth the acoustic transition to avoid audible filter pumping at doorway edges.
		spatial_player.attenuation_filter_cutoff_hz = move_toward(spatial_player.attenuation_filter_cutoff_hz, target_cutoff, 2600.0)
		spatial_player.attenuation_filter_db = move_toward(spatial_player.attenuation_filter_db, target_attenuation, 2.0)


func _add_bed(key: String, base_frequency: float, volume: float, amplitude: float) -> void:
	var player := AudioStreamPlayer.new()
	player.name = "World_Audio_" + key
	player.volume_db = volume
	player.stream = _build_noise_loop(base_frequency, amplitude, key.hash())
	add_child(player)
	player.play()
	beds[key] = player


func _add_spatial_bed(key: String, anchor: Node3D, fallback_position: Vector3, frequency: float, volume: float, amplitude: float, max_distance: float) -> void:
	var parent := anchor if is_instance_valid(anchor) else get_parent()
	if parent == null:
		parent = self
	var player := AudioStreamPlayer3D.new()
	player.name = "World_Spatial_Audio_" + key
	player.stream = _build_noise_loop(frequency, amplitude, key.hash() + 7919)
	player.volume_db = volume
	player.set_meta("base_volume_db", volume)
	player.max_distance = max_distance
	player.unit_size = 12.0
	player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	player.position = Vector3.ZERO if is_instance_valid(anchor) else fallback_position
	parent.add_child(player)
	player.play()
	spatial_beds[key] = player


func _build_noise_loop(base_frequency: float, amplitude: float, seed_value: int) -> AudioStreamWAV:
	var sample_rate := 22050
	var sample_count := sample_rate * 4
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var bytes := PackedByteArray()
	bytes.resize(sample_count * 2)
	for i in range(sample_count):
		var t := float(i) / sample_rate
		var envelope := 0.65 + 0.2 * sin(TAU * t / 4.0)
		var harmonic := sin(TAU * base_frequency * t) * 0.34 + sin(TAU * base_frequency * 1.51 * t + 0.7) * 0.22 + sin(TAU * base_frequency * 2.13 * t + 1.1) * 0.12
		var noise := rng.randf_range(-1.0, 1.0) * 0.12
		var sample := int(clampf((harmonic + noise) * envelope * amplitude * 32767.0, -32767.0, 32767.0))
		bytes.encode_s16(i * 2, sample)
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.stereo = false
	stream.data = bytes
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = sample_count
	return stream


func get_audit() -> Dictionary:
	return {"beds": beds.size(), "keys": beds.keys(), "spatial_beds": spatial_beds.size(), "spatial_keys": spatial_beds.keys(), "interior_muffle_active": interior_muffle_active, "weather_state": weather_state, "time_of_day": time_of_day, "occluded_spatial_beds": occluded_spatial_beds, "spatial_occlusion_checks": spatial_occlusion_checks}
