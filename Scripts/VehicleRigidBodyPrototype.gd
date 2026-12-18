extends RigidBody3D
## Experimental four-wheel RigidBody vehicle with per-wheel ray suspension and
## combined longitudinal/lateral tire forces. Kept separate from the live
## CharacterBody controller until device and handling acceptance tests pass.

@export var vehicle_mass := 1450.0
@export var wheel_radius := 0.34
@export var suspension_rest_length := 0.42
@export var spring_strength := 32000.0
@export var damper_strength := 4300.0
@export var engine_force := 9200.0
@export var brake_force := 14500.0
@export var tire_friction := 1.18
@export var lateral_grip := 8.5
@export var max_steer_angle := 0.48
@export var steering_response := 4.5

const WHEEL_OFFSETS: Array[Vector3] = [
	Vector3(-0.82, 0.76, -1.34),
	Vector3(0.82, 0.76, -1.34),
	Vector3(-0.82, 0.76, 1.34),
	Vector3(0.82, 0.76, 1.34)
]

var throttle_input := 0.0
var brake_input := 0.0
var steering_input := 0.0
var handbrake_input := 0.0
var _steering_angle := 0.0
var _wheel_rays: Array[RayCast3D] = []
var _wheel_visuals: Array[Node3D] = []


func _ready() -> void:
	mass = vehicle_mass
	gravity_scale = 1.0
	linear_damp = 0.035
	angular_damp = 1.25
	_build_wheel_rays()
	_build_wheel_visuals()


func set_vehicle_controls(throttle: float, brake: float, steering: float, handbrake: float = 0.0) -> void:
	throttle_input = clampf(throttle, 0.0, 1.0)
	brake_input = clampf(brake, 0.0, 1.0)
	steering_input = clampf(steering, -1.0, 1.0)
	handbrake_input = clampf(handbrake, 0.0, 1.0)


func _build_wheel_rays() -> void:
	for index in range(WHEEL_OFFSETS.size()):
		var ray := RayCast3D.new()
		ray.name = "WheelContact_%d" % index
		ray.position = WHEEL_OFFSETS[index]
		ray.target_position = Vector3(0.0, -(suspension_rest_length + wheel_radius + 0.16), 0.0)
		ray.collision_mask = 1
		ray.exclude_parent = true
		ray.enabled = true
		add_child(ray)
		_wheel_rays.append(ray)


func _build_wheel_visuals() -> void:
	var rubber := StandardMaterial3D.new()
	rubber.albedo_color = Color(0.018, 0.022, 0.026)
	rubber.roughness = 0.92
	for index in range(WHEEL_OFFSETS.size()):
		var wheel := MeshInstance3D.new()
		wheel.name = "WheelVisual_%d" % index
		var cylinder := CylinderMesh.new()
		cylinder.top_radius = wheel_radius
		cylinder.bottom_radius = wheel_radius
		cylinder.height = 0.22
		wheel.mesh = cylinder
		wheel.material_override = rubber
		wheel.position = WHEEL_OFFSETS[index] + Vector3(0.0, -suspension_rest_length, 0.0)
		wheel.rotation.z = PI * 0.5
		add_child(wheel)
		_wheel_visuals.append(wheel)


func _physics_process(delta: float) -> void:
	_steering_angle = move_toward(_steering_angle, steering_input * max_steer_angle, steering_response * delta)
	for index in range(_wheel_rays.size()):
		var ray := _wheel_rays[index]
		if index < 2:
			ray.rotation.y = _steering_angle
		ray.force_raycast_update()
		if not ray.is_colliding():
			continue
		var contact_point := ray.get_collision_point()
		var surface_normal := ray.get_collision_normal().normalized()
		var suspension_distance := ray.global_position.distance_to(contact_point) - wheel_radius
		var compression := clampf(suspension_rest_length - suspension_distance, 0.0, suspension_rest_length)
		var point_offset := contact_point - global_position
		var contact_velocity := linear_velocity + angular_velocity.cross(point_offset)
		var spring_force := maxf(0.0, compression * spring_strength - contact_velocity.dot(surface_normal) * damper_strength)
		apply_force(surface_normal * spring_force, point_offset)
		var wheel_basis := ray.global_basis
		var wheel_forward := -wheel_basis.z.normalized()
		var wheel_right := wheel_basis.x.normalized()
		var longitudinal_speed := contact_velocity.dot(wheel_forward)
		var lateral_speed := contact_velocity.dot(wheel_right)
		var drive_force := engine_force * throttle_input if index >= 2 else 0.0
		var braking := brake_force * brake_input
		if absf(longitudinal_speed) > 0.15:
			drive_force -= signf(longitudinal_speed) * braking
		var lateral_strength := lateral_grip * (0.35 if index >= 2 and handbrake_input > 0.1 else 1.0)
		var lateral_force := -lateral_speed * lateral_strength * vehicle_mass / 4.0
		var combined_force := Vector2(drive_force, lateral_force)
		var traction_limit := spring_force * tire_friction
		if combined_force.length() > traction_limit and traction_limit > 0.0:
			combined_force = combined_force.normalized() * traction_limit
		var applied_tire_force := wheel_forward * combined_force.x + wheel_right * combined_force.y
		apply_force(applied_tire_force, point_offset)
		var visual := _wheel_visuals[index]
		visual.global_position = contact_point + surface_normal * wheel_radius
		if index < 2:
			visual.rotation.y = _steering_angle
