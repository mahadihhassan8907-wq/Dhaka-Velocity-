extends Node3D
class_name PolicePursuitSystem

# Lightweight arcade pursuit for the Android prototype.
const MAX_POLICE_UNITS := 3
const DISPATCH_INTERVAL := 3.5
const CRIME_DECAY_DELAY := 28.0
const STAR_DECAY_INTERVAL := 12.0
const ARREST_DISTANCE := 3.5
const ARREST_SPEED_LIMIT := 1.5
const ARREST_DURATION := 2.5

signal player_arrested(fine: int)

var wanted_level := 0
var arrest_timer := 0.0
var heat := 0.0
var time_since_crime := 0.0
var dispatch_timer := 0.0
var star_decay_timer := 0.0
var target: Node3D
var police_units: Array[Node3D] = []
var hud_label: Label
var siren_stream: AudioStreamWAV


func _ready() -> void:
	_build_hud()
	siren_stream = _build_siren_stream()


func set_target(value: Node3D) -> void:
	target = value


func report_crime(severity: float = 1.0) -> int:
	if severity <= 0.0:
		return wanted_level
	heat = clampf(heat + severity, 0.0, 5.0)
	wanted_level = clampi(int(ceil(heat)), 0, 5)
	arrest_timer = 0.0
	time_since_crime = 0.0
	star_decay_timer = 0.0
	_update_hud()
	return wanted_level


func clear_wanted() -> void:
	arrest_timer = 0.0
	heat = 0.0
	wanted_level = 0
	time_since_crime = 0.0
	star_decay_timer = 0.0
	for unit in police_units:
		if is_instance_valid(unit):
			unit.queue_free()
	police_units.clear()
	_update_hud()


func _advance_arrest(distance_to_target: float, target_speed: float, delta: float) -> bool:
	if wanted_level <= 0:
		arrest_timer = 0.0
		return false
	if distance_to_target <= ARREST_DISTANCE and target_speed <= ARREST_SPEED_LIMIT:
		arrest_timer += maxf(delta, 0.0)
	else:
		arrest_timer = 0.0
	return arrest_timer >= ARREST_DURATION


func _advance_wanted(delta: float) -> void:
	if wanted_level <= 0:
		return
	var previous_time := time_since_crime
	time_since_crime += maxf(delta, 0.0)
	if time_since_crime < CRIME_DECAY_DELAY:
		return
	var decay_delta := maxf(0.0, time_since_crime - maxf(previous_time, CRIME_DECAY_DELAY))
	star_decay_timer += decay_delta
	while star_decay_timer >= STAR_DECAY_INTERVAL and wanted_level > 0:
		star_decay_timer -= STAR_DECAY_INTERVAL
		heat = maxf(0.0, heat - 1.0)
		wanted_level = clampi(int(ceil(heat)), 0, 5)
		_update_hud()
	if wanted_level == 0:
		clear_wanted()


func _process(delta: float) -> void:
	_advance_wanted(delta)
	if wanted_level <= 0 or not is_instance_valid(target):
		return
	dispatch_timer += delta
	var desired_units := mini(MAX_POLICE_UNITS, 1 + int(floor(float(wanted_level - 1) / 2.0)))
	if police_units.size() < desired_units and dispatch_timer >= DISPATCH_INTERVAL:
		dispatch_timer = 0.0
		_spawn_police_unit()
	_update_police_units(delta)


func _spawn_police_unit() -> void:
	if not is_instance_valid(target) or police_units.size() >= MAX_POLICE_UNITS:
		return
	var unit := Node3D.new()
	unit.name = "Police_Pursuit_Unit_%02d" % (police_units.size() + 1)
	var angle := float(police_units.size()) * 2.2 + 1.0
	unit.position = target.global_position + Vector3(cos(angle) * 22.0, 0.0, sin(angle) * 22.0)
	add_child(unit)
	unit.set_meta("pursuit_role", police_units.size())
	_build_police_vehicle(unit)
	var officer_asset_path := "res://Assets/WorldKit/Character_Police_Officer.glb"
	if ResourceLoader.exists(officer_asset_path):
		var officer_scene := load(officer_asset_path) as PackedScene
		if officer_scene != null:
			var officer := officer_scene.instantiate()
			officer.name = "Authored_Police_Officer"
			officer.position = Vector3(0.0, 0.12, -0.18)
			officer.scale = Vector3.ONE * 0.48
			unit.add_child(officer)
			unit.set_meta("authored_police_occupant", true)
	police_units.append(unit)


func _build_police_vehicle(root: Node3D) -> void:
	var body_material := _make_material(Color(0.035, 0.075, 0.14))
	var white_material := _make_material(Color(0.88, 0.91, 0.93))
	var glass_material := _make_material(Color(0.025, 0.10, 0.16))
	_add_box(root, Vector3(1.9, 0.62, 3.8), Vector3(0.0, 0.62, 0.0), body_material)
	_add_box(root, Vector3(1.48, 0.68, 1.8), Vector3(0.0, 1.22, -0.12), glass_material)
	_add_box(root, Vector3(1.92, 0.18, 1.12), Vector3(0.0, 0.78, 0.0), white_material)
	for side in [-1.0, 1.0]:
		for axle in [-1.25, 1.25]:
			var wheel := MeshInstance3D.new()
			var wheel_mesh := CylinderMesh.new()
			wheel_mesh.top_radius = 0.32
			wheel_mesh.bottom_radius = 0.32
			wheel_mesh.height = 0.18
			wheel.mesh = wheel_mesh
			wheel.rotation.z = PI * 0.5
			wheel.position = Vector3(side * 0.98, 0.32, axle)
			wheel.material_override = _make_material(Color(0.018, 0.022, 0.028))
			root.add_child(wheel)
	var bar := _add_box(root, Vector3(0.88, 0.12, 0.25), Vector3(0.0, 1.67, -0.12), body_material)
	bar.name = "Police_Lightbar"
	var red := OmniLight3D.new()
	red.name = "Police_Red_Light"
	red.position = Vector3(-0.28, 1.78, -0.12)
	red.light_color = Color(1.0, 0.025, 0.015)
	red.light_energy = 1.7
	red.omni_range = 6.5
	root.add_child(red)
	var blue := OmniLight3D.new()
	blue.name = "Police_Blue_Light"
	blue.position = Vector3(0.28, 1.78, -0.12)
	blue.light_color = Color(0.025, 0.18, 1.0)
	blue.light_energy = 1.7
	blue.omni_range = 6.5
	root.add_child(blue)
	root.set_meta("red_light", red)
	root.set_meta("blue_light", blue)
	root.set_meta("flash_timer", 0.0)
	var siren := AudioStreamPlayer3D.new()
	siren.name = "Police_Emergency_Siren"
	siren.stream = siren_stream
	siren.unit_size = 18.0
	siren.max_distance = 110.0
	siren.volume_db = -8.0
	root.add_child(siren)
	siren.play()


func _update_police_units(delta: float) -> void:
	var closest_distance := INF
	for index in range(police_units.size() - 1, -1, -1):
		var unit := police_units[index]
		if not is_instance_valid(unit):
			police_units.remove_at(index)
			continue
		var target_velocity := Vector3.ZERO
		if target is CharacterBody3D:
			target_velocity = (target as CharacterBody3D).velocity
		var role := int(unit.get_meta("pursuit_role", 0))
		var forward := -target.global_basis.z
		forward.y = 0.0
		if forward.length_squared() < 0.01:
			forward = Vector3.FORWARD
		forward = forward.normalized()
		var side := Vector3.UP.cross(forward).normalized()
		var slot_offset := Vector3.ZERO
		if role == 1:
			slot_offset = -side * 7.0 - forward * 2.0
		elif role >= 2:
			slot_offset = side * 7.0 - forward * 2.0
		var intercept_point := target.global_position + target_velocity * 0.72 + slot_offset
		var offset := intercept_point - unit.global_position
		var distance := offset.length()
		if distance > 0.05:
			var direction := offset / distance
			var chase_speed := 7.0 + float(wanted_level) * 1.25
			var movement := direction * minf(chase_speed * delta, distance)
			unit.global_position += movement
			if movement.length_squared() > 0.0001:
				unit.rotation.y = lerp_angle(unit.rotation.y, atan2(-direction.x, -direction.z), minf(1.0, delta * 4.2))
		closest_distance = minf(closest_distance, unit.global_position.distance_to(target.global_position))
		var flash_timer := float(unit.get_meta("flash_timer", 0.0)) + delta
		if flash_timer >= 0.22:
			flash_timer = 0.0
			var red_on := not bool(unit.get_meta("red_on", false))
			unit.set_meta("red_on", red_on)
			var red := unit.get_meta("red_light") as OmniLight3D
			var blue := unit.get_meta("blue_light") as OmniLight3D
			if is_instance_valid(red):
				red.visible = red_on
			if is_instance_valid(blue):
				blue.visible = not red_on
		unit.set_meta("flash_timer", flash_timer)
	var target_speed := INF
	if target is CharacterBody3D:
		target_speed = (target as CharacterBody3D).velocity.length()
	if _advance_arrest(closest_distance, target_speed, delta):
		var arrest_fine := 150 + wanted_level * 75
		player_arrested.emit(arrest_fine)
		clear_wanted()


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.name = "Police_Wanted_HUD"
	layer.layer = 8
	add_child(layer)
	hud_label = Label.new()
	hud_label.name = "Wanted_Stars"
	hud_label.position = Vector2(18.0, 18.0)
	hud_label.add_theme_font_size_override("font_size", 28)
	hud_label.add_theme_color_override("font_color", Color(1.0, 0.82, 0.22))
	hud_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.9))
	hud_label.add_theme_constant_override("shadow_offset_x", 2)
	hud_label.add_theme_constant_override("shadow_offset_y", 2)
	layer.add_child(hud_label)
	_update_hud()


func _update_hud() -> void:
	if not is_instance_valid(hud_label):
		return
	hud_label.text = "WANTED  " + ("★".repeat(wanted_level) if wanted_level > 0 else "—")


func _add_box(parent: Node3D, size: Vector3, position: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = position
	instance.material_override = material
	parent.add_child(instance)
	return instance


func _make_material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.48
	return material

func _build_siren_stream() -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	var sample_rate := 22050
	var sample_count := sample_rate
	var samples := PackedByteArray()
	samples.resize(sample_count * 2)
	for sample_index in range(sample_count):
		var time := float(sample_index) / float(sample_rate)
		var sweep_phase := fposmod(time, 0.72) / 0.72
		var frequency := lerpf(610.0, 1040.0, sweep_phase) if sweep_phase < 0.5 else lerpf(1040.0, 610.0, (sweep_phase - 0.5) / 0.5)
		var value := int(round(sin(TAU * frequency * time) * 6200.0))
		samples.encode_s16(sample_index * 2, value)
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sample_rate
	wav.stereo = false
	wav.data = samples
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = sample_count
	return wav


func get_pursuit_audit() -> Dictionary:
	var active_sirens := 0
	var roles: Array[int] = []
	for unit in police_units:
		if not is_instance_valid(unit):
			continue
		var siren := unit.get_node_or_null("Police_Emergency_Siren") as AudioStreamPlayer3D
		if is_instance_valid(siren) and siren.playing:
			active_sirens += 1
		roles.append(int(unit.get_meta("pursuit_role", -1)))
	return {
		"wanted_level": wanted_level,
		"active_units": police_units.size(),
		"active_sirens": active_sirens,
		"pursuit_roles": roles,
		"max_units": MAX_POLICE_UNITS
	}