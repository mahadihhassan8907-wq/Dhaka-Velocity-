extends RefCounted
## Lightweight four-corner suspension and tire-response model for the mobile vehicle controller.
## It keeps the existing CharacterBody3D collision model while adding stable tire slip and spring travel.

const SPRING_STIFFNESS := 42.0
const SPRING_DAMPING := 10.0
const MAX_SUSPENSION_TRAVEL := 0.12

var lateral_velocity := 0.0
var suspension_offsets: Array[float] = [0.0, 0.0, 0.0, 0.0]
var suspension_velocities: Array[float] = [0.0, 0.0, 0.0, 0.0]
var elapsed := 0.0


func step(delta: float, speed: float, steering: float, traction: float, braking: bool, throttle: float, drifting: bool, handbrake: bool) -> Dictionary:
	var safe_delta := clampf(delta, 0.0, 0.05)
	var speed_ratio := clampf(absf(speed) / 32.0, 0.0, 1.0)
	var grip := clampf(traction, 0.35, 1.25)
	var steer := clampf(steering, -1.0, 1.0)
	var slip_scale := 0.58 if drifting else 0.16
	var target_lateral := steer * absf(speed) * slip_scale * (1.0 + (1.0 - grip) * 0.65)
	if handbrake:
		target_lateral *= 1.28
	var lateral_response := (2.2 if drifting else 8.0) * grip
	lateral_velocity = move_toward(lateral_velocity, target_lateral, safe_delta * lateral_response * maxf(absf(speed), 2.0))
	if absf(speed) < 0.25:
		lateral_velocity = move_toward(lateral_velocity, 0.0, safe_delta * 8.0)

	elapsed += safe_delta
	var pitch_load := (0.085 if braking else -0.025 * clampf(throttle, 0.0, 1.0)) * speed_ratio
	var roll_load := steer * speed_ratio * grip * (0.055 if not drifting else 0.075)
	var targets: Array[float] = [
		pitch_load + roll_load,
		pitch_load - roll_load,
		-pitch_load + roll_load,
		-pitch_load - roll_load
	]
	for wheel_index in range(4):
		var road_input := sin(elapsed * (5.0 + speed_ratio * 8.0) + float(wheel_index % 2) * PI) * speed_ratio * 0.008
		var target_offset := clampf(targets[wheel_index] + road_input, -MAX_SUSPENSION_TRAVEL, MAX_SUSPENSION_TRAVEL)
		var spring_force := (target_offset - suspension_offsets[wheel_index]) * SPRING_STIFFNESS
		var damper_force := suspension_velocities[wheel_index] * SPRING_DAMPING
		suspension_velocities[wheel_index] += (spring_force - damper_force) * safe_delta
		suspension_offsets[wheel_index] = clampf(
			suspension_offsets[wheel_index] + suspension_velocities[wheel_index] * safe_delta,
			-MAX_SUSPENSION_TRAVEL,
			MAX_SUSPENSION_TRAVEL
		)
	return {
		"lateral_velocity": lateral_velocity,
		"suspension_offsets": suspension_offsets.duplicate(),
		"grip": grip
	}


func get_suspension_offsets() -> Array[float]:
	return suspension_offsets.duplicate()


func reset() -> void:
	lateral_velocity = 0.0
	suspension_offsets = [0.0, 0.0, 0.0, 0.0]
	suspension_velocities = [0.0, 0.0, 0.0, 0.0]
	elapsed = 0.0
