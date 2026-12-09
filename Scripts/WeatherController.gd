extends Node3D
class_name WeatherController

var weather_environment: Environment
var weather_camera: Camera3D
var weather_sun: DirectionalLight3D
var rain_particles: GPUParticles3D
var rain_enabled := false
var base_fog_density := 0.001
var base_ambient_energy := 0.8
var base_sun_energy := 1.2


func configure(environment: Environment, camera: Camera3D, sun: DirectionalLight3D, quality: int) -> void:
	weather_environment = environment
	weather_camera = camera
	weather_sun = sun
	if is_instance_valid(weather_environment):
		base_fog_density = weather_environment.fog_density
		base_ambient_energy = weather_environment.ambient_light_energy
	if is_instance_valid(weather_sun):
		base_sun_energy = weather_sun.light_energy
	_build_rain_particles(clampi(quality, 0, 2))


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


func set_rain(enabled: bool) -> void:
	rain_enabled = enabled
	if is_instance_valid(rain_particles):
		rain_particles.emitting = rain_enabled
		rain_particles.visible = rain_enabled
	if is_instance_valid(weather_environment):
		weather_environment.fog_density = base_fog_density * (2.0 if rain_enabled else 1.0)
		weather_environment.fog_light_color = Color(0.43, 0.51, 0.59) if rain_enabled else Color(0.62, 0.69, 0.74)
		weather_environment.ambient_light_energy = base_ambient_energy * (0.78 if rain_enabled else 1.0)
	if is_instance_valid(weather_sun):
		weather_sun.light_energy = base_sun_energy * (0.72 if rain_enabled else 1.0)


func _process(_delta: float) -> void:
	if rain_enabled and is_instance_valid(weather_camera) and is_instance_valid(rain_particles):
		rain_particles.global_position = weather_camera.global_position + Vector3(0.0, 8.0, 0.0)
