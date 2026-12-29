extends RefCounted
## Four-corner suspension and friction-limited tire model for Dhaka Velocity.
## This remains integrated with the existing CharacterBody controller; it is not a
## full rigid-body/solver simulation, but provides deterministic load transfer,
## tire-force saturation, damped suspension and stability feedback.

const SPRING_STIFFNESS := 48.0
const SPRING_DAMPING := 12.5
const MAX_SUSPENSION_TRAVEL := 0.16
const GRAVITY := 9.81
const VEHICLE_MASS_KG := 1480.0
const WHEELBASE_M := 2.72
const TRACK_WIDTH_M := 1.58
const CORNERING_STIFFNESS := 5.8

var lateral_velocity := 0.0
var yaw_rate := 0.0
var longitudinal_slip := 0.0
var suspension_offsets: Array[float] = [0.0, 0.0, 0.0, 0.0]
var suspension_velocities: Array[float] = [0.0, 0.0, 0.0, 0.0]
var wheel_loads: Array[float] = [0.25, 0.25, 0.25, 0.25]
var elapsed := 0.0


func step(delta: float, speed: float, steering: float, traction: float, braking: bool, throttle: float, drifting: bool, handbrake: bool) -> Dictionary:
	var dt := clampf(delta, 0.0, 0.05)
	var speed_ratio := clampf(absf(speed) / 32.0, 0.0, 1.0)
	var grip := clampf(traction, 0.22, 1.25)
	var steer := clampf(steering, -1.0, 1.0)
	var speed_sign := -1.0 if speed < -0.05 else 1.0
	var steer_angle := steer * deg_to_rad(31.0) * (1.0 - speed_ratio * 0.48)
	var yaw_target := speed / WHEELBASE_M * tan(steer_angle)
	if drifting or handbrake:
		yaw_target *= 1.0 + (0.38 if handbrake else 0.20)
	var yaw_response := 3.8 if drifting or handbrake else 6.5
	yaw_rate = move_toward(yaw_rate, yaw_target, yaw_response * dt)

	# Tire lateral force is limited by the available friction circle.
	var desired_lateral := yaw_rate * maxf(absf(speed), 0.0)
	var lateral_limit := GRAVITY * grip * (1.0 if not handbrake else 0.72)
	if drifting:
		lateral_limit *= 1.18
	desired_lateral = clampf(desired_lateral, -lateral_limit, lateral_limit)
	var lateral_response := 5.2 if drifting else 9.0
	lateral_velocity = move_toward(lateral_velocity, desired_lateral, lateral_response * dt)
	if absf(speed) < 0.25:
		lateral_velocity = move_toward(lateral_velocity, 0.0, 8.0 * dt)
		yaw_rate = move_toward(yaw_rate, 0.0, 4.0 * dt)

	# Estimate longitudinal tire slip and traction-control cut.
	var throttle_load := clampf(absf(throttle), 0.0, 1.0)
	var longitudinal_demand := throttle_load * (1.0 - minf(grip, 1.0))
	if braking:
		longitudinal_demand = maxf(longitudinal_demand, 0.12 + speed_ratio * 0.22)
	if handbrake:
		longitudinal_demand = maxf(longitudinal_demand, 0.72)
	longitudinal_slip = move_toward(longitudinal_slip, clampf(longitudinal_demand, 0.0, 1.0), dt * 4.5)

	# Load transfer: braking loads the front axle; acceleration loads the rear;
	# steering transfers load to the outside wheels.
	var longitudinal_transfer := (0.095 if braking else -0.045 * throttle_load) * speed_ratio
	var lateral_transfer := clampf(steer * speed_ratio * 0.075, -0.11, 0.11)
	var targets: Array[float] = [
		0.25 + longitudinal_transfer + lateral_transfer,
		0.25 + longitudinal_transfer - lateral_transfer,
		0.25 - longitudinal_transfer + lateral_transfer,
		0.25 - longitudinal_transfer - lateral_transfer
	]
	elapsed += dt
	for i in range(4):
		var road_wave := sin(elapsed * (5.0 + speed_ratio * 9.0) + float(i % 2) * PI) * speed_ratio * 0.009
		var target_offset := clampf((targets[i] - 0.25) * 0.34 + road_wave, -MAX_SUSPENSION_TRAVEL, MAX_SUSPENSION_TRAVEL)
		var spring_force := (target_offset - suspension_offsets[i]) * SPRING_STIFFNESS
		var damper_force := suspension_velocities[i] * SPRING_DAMPING
		suspension_velocities[i] += (spring_force - damper_force) * dt
		suspension_offsets[i] = clampf(suspension_offsets[i] + suspension_velocities[i] * dt, -MAX_SUSPENSION_TRAVEL, MAX_SUSPENSION_TRAVEL)
		wheel_loads[i] = maxf(0.08, targets[i])

	var load_total := 0.0
	for load in wheel_loads:
		load_total += load
	if load_total > 0.001:
		for i in range(4):
			wheel_loads[i] /= load_total

	return {
		"lateral_velocity": lateral_velocity,
		"yaw_rate": yaw_rate,
		"steer_angle": steer_angle,
		"longitudinal_slip": longitudinal_slip,
		"suspension_offsets": suspension_offsets.duplicate(),
		"wheel_loads": wheel_loads.duplicate(),
		"grip": grip,
		"friction_limit": lateral_limit
	}


func get_suspension_offsets() -> Array[float]:
	return suspension_offsets.duplicate()


func get_wheel_loads() -> Array[float]:
	return wheel_loads.duplicate()


func get_tire_state() -> Dictionary:
	return {
		"lateral_velocity": lateral_velocity,
		"yaw_rate": yaw_rate,
		"longitudinal_slip": longitudinal_slip,
		"wheel_loads": wheel_loads.duplicate()
	}


func reset() -> void:
	lateral_velocity = 0.0
	yaw_rate = 0.0
	longitudinal_slip = 0.0
	suspension_offsets = [0.0, 0.0, 0.0, 0.0]
	suspension_velocities = [0.0, 0.0, 0.0, 0.0]
	wheel_loads = [0.25, 0.25, 0.25, 0.25]
	elapsed = 0.0


func get_control_assist(speed: float, traction: float, braking: bool, throttle: float, drifting: bool, handbrake: bool) -> Dictionary:
	var speed_ratio := clampf(absf(speed) / 16.0, 0.0, 1.0)
	var grip := clampf(traction, 0.22, 1.25)
	var throttle_load := clampf(absf(throttle), 0.0, 1.0)
	var wheel_spin_risk := clampf(throttle_load * speed_ratio * (1.0 - minf(grip, 1.0)) * 2.4 + longitudinal_slip * 0.18, 0.0, 1.0)
	var traction_cut := wheel_spin_risk * 0.42 if not drifting and not handbrake else 0.0
	var abs_factor := 1.0
	if braking and absf(speed) > 2.0 and grip < 0.92:
		abs_factor = lerpf(1.0, 0.78, clampf((0.92 - grip) / 0.70, 0.0, 1.0))
	return {
		"traction_cut": traction_cut,
		"engine_torque_factor": 1.0 - traction_cut,
		"abs_brake_factor": abs_factor,
		"wheel_spin_risk": wheel_spin_risk
	}
