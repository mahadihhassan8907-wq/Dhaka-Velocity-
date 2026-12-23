extends Node3D
class_name WeatherController

var weather_environment: Environment
var weather_camera: Camera3D
var weather_sun: DirectionalLight3D
var rain_particles: GPUParticles3D
var rain_enabled := false
var base_fog_density := 0.001
var storm_flash: DirectionalLight3D
var storm_clock := 0.0
var storm_flash_time := 0.0
var storm_rng := RandomNumberGenerator.new()
var weather_elapsed := 0.0


func configure(environment: Environment, camera: Camera3D, sun: DirectionalLight3D, quality: int) -> void:
	weather_environment = environment
	weather_camera = camera
	weather_sun = sun
	if is_instance_valid(weather_environment):
		base_fog_density = weather_environment.fog_density
	storm_rng.randomize()
	_build_rain_particles(clampi(quality, 0, 2))
	_build_storm_lighting()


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


func set_rain(enabled: bool) -> void:
	rain_enabled = enabled
	if is_instance_valid(rain_particles):
		rain_particles.emitting = rain_enabled
		rain_particles.visible = rain_enabled
	if is_instance_valid(weather_environment):
		weather_environment.fog_density = base_fog_density * (2.0 if rain_enabled else 1.0)
	storm_clock = storm_rng.randf_range(7.0, 16.0) if rain_enabled else 0.0
	storm_flash_time = 0.0
	if is_instance_valid(storm_flash):
		storm_flash.light_energy = 0.0


func get_traction_multiplier() -> float:
	return 0.78 if rain_enabled else 1.0


func _process(delta: float) -> void:
	weather_elapsed += delta
	if rain_enabled and is_instance_valid(weather_camera) and is_instance_valid(rain_particles):
		rain_particles.global_position = weather_camera.global_position + Vector3(0.0, 8.0, 0.0)
		var rain_material := rain_particles.process_material as ParticleProcessMaterial
		if rain_material != null:
			var wind := Vector3(0.18 * sin(weather_elapsed * 0.31), -1.0, 0.12 * cos(weather_elapsed * 0.23)).normalized()
			rain_material.direction = wind
	if not is_instance_valid(storm_flash):
		return
	if rain_enabled:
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
		"rain_particles": rain_particles.amount if is_instance_valid(rain_particles) else 0,
		"lightning_enabled": is_instance_valid(storm_flash),
		"wind_animation": is_instance_valid(rain_particles) and rain_particles.process_material is ParticleProcessMaterial
	}
