extends Node3D
class_name WeatherController

var weather_environment: Environment
var weather_camera: Camera3D
var weather_sun: DirectionalLight3D
var rain_particles: GPUParticles3D
var rain_enabled := false
var weather_mode := "clear"
var base_fog_density := 0.001
var storm_flash: DirectionalLight3D
var storm_clock := 0.0
var storm_flash_time := 0.0
var storm_rng := RandomNumberGenerator.new()
var weather_elapsed := 0.0
var rain_audio_player: AudioStreamPlayer


func configure(environment: Environment, camera: Camera3D, sun: DirectionalLight3D, quality: int) -> void:
	weather_environment = environment
	weather_camera = camera
	weather_sun = sun
	if is_instance_valid(weather_environment):
		base_fog_density = weather_environment.fog_density
	storm_rng.randomize()
	_build_rain_particles(clampi(quality, 0, 2))
	_build_storm_lighting()
	_build_rain_audio()


func _build_rain_particles(quality: int) -> void:
	rain_particles = GPUParticles3D.new()
	rain_particles.name = "RainfallParticles"
	rain_particles.amount = [360, 720, 1050][quality]
	rain_particles.lifetime = 1.35
	rain_particles.explosiveness = 0.0
	rain_particles.emitting = false
	rain_particles.visibility_aabb = AABB(Vector3(-44.0, -22.0, -44.0), Vector3(88.0, 44.0, 88.0))
	var process_material := ParticleProcessMaterial.new()
	process_material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process_material.emission_box_extents = Vector3(38.0, 10.0, 38.0)
	process_material.direction = Vector3(0.0, -1.0, 0.0)
	process_material.spread = 3.0
	process_material.gravity = Vector3(0.0, -26.0, 0.0)
	process_material.initial_velocity_min = 18.0
	process_material.initial_velocity_max = 24.0
	process_material.scale_min = 0.8
	process_material.scale_max = 1.15
	rain_particles.process_material = process_material
	var rain_streak := BoxMesh.new()
	rain_streak.size = Vector3(0.018, 0.62, 0.018)
	var rain_material := StandardMaterial3D.new()
	rain_material.albedo_color = Color(0.68, 0.82, 0.94, 0.62)
	rain_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rain_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rain_material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	rain_streak.material = rain_material
	rain_particles.draw_pass_1 = rain_streak
	add_child(rain_particles)


func _build_storm_lighting() -> void:
	storm_flash = DirectionalLight3D.new()
	storm_flash.name = "Storm_Lightning_Flash"
	storm_flash.light_color = Color(0.72, 0.82, 1.0, 1.0)
	storm_flash.light_energy = 0.0
	storm_flash.shadow_enabled = false
	storm_flash.light_angular_distance = 0.8
	storm_flash.rotation = Vector3(deg_to_rad(-48.0), deg_to_rad(32.0), 0.0)
	add_child(storm_flash)


func set_weather(mode: String) -> void:
	var next_mode := mode.to_lower()
	if not ["clear", "rain", "storm", "fog"].has(next_mode):
		push_warning("Unknown weather mode: " + mode)
		return
	weather_mode = next_mode
	rain_enabled = weather_mode == "rain" or weather_mode == "storm"
	if is_instance_valid(rain_particles):
		rain_particles.emitting = rain_enabled
		rain_particles.visible = rain_enabled
		var rain_process := rain_particles.process_material as ParticleProcessMaterial
		if rain_process != null:
			rain_process.initial_velocity_min = 24.0 if weather_mode == "storm" else 18.0
			rain_process.initial_velocity_max = 32.0 if weather_mode == "storm" else 24.0
			rain_process.gravity = Vector3(5.0, -28.0, 1.5) if weather_mode == "storm" else Vector3(0.0, -26.0, 0.0)
	if is_instance_valid(weather_environment):
		var fog_multiplier := 1.0
		match weather_mode:
			"rain": fog_multiplier = 1.8
			"storm": fog_multiplier = 2.35
			"fog": fog_multiplier = 5.0
		weather_environment.fog_density = base_fog_density * fog_multiplier
		weather_environment.fog_light_color = Color(0.56, 0.62, 0.68) if weather_mode == "fog" else Color(0.62, 0.69, 0.74)
		if weather_environment.volumetric_fog_enabled:
			weather_environment.volumetric_fog_density = 0.0035 if weather_mode == "fog" else (0.0024 if weather_mode == "storm" else 0.0015)
	if is_instance_valid(rain_audio_player):
		if rain_enabled and not rain_audio_player.playing:
			rain_audio_player.play()
		elif not rain_enabled and rain_audio_player.playing:
			rain_audio_player.stop()
	storm_clock = storm_rng.randf_range(5.0, 12.0) if weather_mode == "storm" else 0.0
	storm_flash_time = 0.0
	if is_instance_valid(storm_flash):
		storm_flash.light_energy = 0.0


func set_rain(enabled: bool) -> void:
	set_weather("rain" if enabled else "clear")


func refresh_base_fog_density(value: float) -> void:
	var multiplier := 1.0
	match weather_mode:
		"rain": multiplier = 1.8
		"storm": multiplier = 2.35
		"fog": multiplier = 5.0
	base_fog_density = maxf(0.0001, value / multiplier)
	set_weather(weather_mode)


func get_traction_multiplier() -> float:
	return 0.78 if rain_enabled else 1.0


func _process(delta: float) -> void:
	weather_elapsed += delta
	if rain_enabled and is_instance_valid(weather_camera) and is_instance_valid(rain_particles):
		rain_particles.global_position = weather_camera.global_position + Vector3(0.0, 8.0, 0.0)
		var rain_material := rain_particles.process_material as ParticleProcessMaterial
		if rain_material != null:
			var wind_strength := 0.58 if weather_mode == "storm" else 0.18
			var wind := Vector3(wind_strength * sin(weather_elapsed * 0.31), -1.0, wind_strength * 0.72 * cos(weather_elapsed * 0.23)).normalized()
			rain_material.direction = wind
	if not is_instance_valid(storm_flash):
		return
	if weather_mode == "storm":
		storm_clock -= delta
		if storm_clock <= 0.0 and storm_flash_time <= 0.0:
			storm_flash_time = 0.42
			storm_clock = storm_rng.randf_range(9.0, 22.0)
		storm_flash_time = maxf(0.0, storm_flash_time - delta)
		if storm_flash_time > 0.0:
			var pulse := 0.55 + 0.45 * absf(sin(storm_flash_time * 31.0))
			storm_flash.light_energy = 2.2 * pulse
		else:
			storm_flash.light_energy = 0.0
	else:
		storm_flash.light_energy = 0.0


func get_weather_audit() -> Dictionary:
	return {
		"rain_enabled": rain_enabled,
		"weather_mode": weather_mode,
		"rain_particles": rain_particles.amount if is_instance_valid(rain_particles) else 0,
		"lightning_enabled": is_instance_valid(storm_flash),
		"wind_animation": is_instance_valid(rain_particles) and rain_particles.process_material is ParticleProcessMaterial,
		"rain_audio": is_instance_valid(rain_audio_player) and rain_audio_player.playing
	}


func _build_rain_audio() -> void:
	var wav := AudioStreamWAV.new()
	var sample_rate := 22050
	var sample_count := sample_rate * 2
	var samples := PackedByteArray()
	samples.resize(sample_count * 2)
	for sample_index in range(sample_count):
		var time := float(sample_index) / float(sample_rate)
		var texture := sin(TAU * 173.0 * time) * 0.18 + sin(TAU * 421.0 * time) * 0.13 + sin(TAU * 997.0 * time) * 0.08 + sin(TAU * 1831.0 * time) * 0.05
		var modulation := 0.72 + 0.28 * sin(TAU * 0.37 * time)
		var value := int(round(clampf(texture * modulation, -0.9, 0.9) * 5100.0))
		samples.encode_s16(sample_index * 2, value)
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sample_rate
	wav.stereo = false
	wav.data = samples
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = sample_count
	rain_audio_player = AudioStreamPlayer.new()
	rain_audio_player.name = "World_Rain_Ambience"
	rain_audio_player.stream = wav
	rain_audio_player.volume_db = -13.0
	add_child(rain_audio_player)