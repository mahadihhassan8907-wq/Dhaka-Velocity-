extends RefCounted
## Lightweight four-corner suspension and tire-response model for the mobile vehicle controller.
## It keeps the existing CharacterBody3D collision model while adding stable tire slip and spring travel.

const SPRING_STIFFNESS := 42.0
const SPRING_DAMPING := 10.0
const MAX_SUSPENSION_TRAVEL := 0.12

var lateral_velocity := 0.0
var suspension_offsets: Array[float] = [0.0, 0.0, 0.0, 0.0]
var suspension_velocities: Array[float] = [0.0, 0.0, 0.0, 0.0]
var wheel_normal_loads: Array[float] = [0.25, 0.25, 0.25, 0.25]
var elapsed := 0.0
var yaw_rate := 0.0
var slip_angle := 0.0
var tire_temperatures: Array[float] = [28.0, 28.0, 28.0, 28.0]
var tire_wear: Array[float] = [0.0, 0.0, 0.0, 0.0]
var brake_temperature := 28.0
var engine_temperature := 78.0
var engine_stress := 0.0
var drivetrain_condition := 1.0


func step(delta: float, speed: float, steering: float, traction: float, braking: bool, throttle: float, drifting: bool, handbrake: bool) -> Dictionary:
	var safe_delta := clampf(delta, 0.0, 0.05)
	var speed_ratio := clampf(absf(speed) / 32.0, 0.0, 1.0)
	var wear_average := 0.0
	for wear_value in tire_wear:
		wear_average += wear_value * 0.25
	var wear_grip_factor := 1.0 - wear_average * 0.38
	var thermal_grip_factor := 1.0 - maxf(0.0, (tire_temperatures.max() - 92.0) / 45.0) * 0.18
	var grip := clampf(traction * wear_grip_factor * thermal_grip_factor * drivetrain_condition, 0.22, 1.25)
	var steer := clampf(steering, -1.0, 1.0)
	var slip_scale := 0.58 if drifting else 0.16
	var target_lateral := steer * speed * slip_scale * (1.0 + (1.0 - grip) * 0.65)
	if handbrake:
		target_lateral *= 1.28
	# Combined longitudinal/lateral tire demand follows a friction-circle limit.
	# Heavy throttle/braking reduces the lateral grip available for cornering.
	var brake_fade := clampf(1.0 - maxf(0.0, brake_temperature - 180.0) / 520.0, 0.48, 1.0)
	var longitudinal_demand := clampf(absf(throttle) * (0.48 + speed_ratio * 0.24) + ((0.72 / brake_fade) if braking else 0.0), 0.0, 1.0)
	if braking:
		brake_temperature = clampf(brake_temperature + (absf(speed) * 0.42 + 28.0) * safe_delta, 20.0, 720.0)
	else:
		brake_temperature = move_toward(brake_temperature, 28.0, safe_delta * (3.5 + maxf(0.0, brake_temperature - 28.0) * 0.025))
	var engine_load := clampf(absf(throttle) * (0.55 + speed_ratio * 0.45), 0.0, 1.0)
	engine_temperature = clampf(engine_temperature + (engine_load * 17.0 - maxf(0.0, engine_temperature - 72.0) * 0.075) * safe_delta, 20.0, 145.0)
	engine_stress = clampf(engine_stress + (maxf(0.0, engine_temperature - 105.0) * 0.002 + maxf(0.0, engine_load - 0.82) * 0.018 - 0.012) * safe_delta, 0.0, 1.0)
	drivetrain_condition = clampf(1.0 - engine_stress * 0.28, 0.68, 1.0)
	var lateral_demand := clampf(absf(steer) * speed_ratio * (0.48 if not drifting else 0.88) * (1.0 + (1.0 - grip) * 0.45), 0.0, 1.0)
	var combined_demand := sqrt(longitudinal_demand * longitudinal_demand + lateral_demand * lateral_demand)
	var friction_budget := 1.0 if combined_demand <= 1.0 else 1.0 / combined_demand
	target_lateral *= friction_budget
	var lateral_response := (2.2 if drifting else 8.0) * grip * friction_budget
	lateral_velocity = lerpf(lateral_velocity, target_lateral, 1.0 - exp(-lateral_response * safe_delta))
	slip_angle = atan2(lateral_velocity, maxf(absf(speed), 0.5))
	var target_yaw_rate := steer * speed_ratio * (1.8 if not drifting else 2.45) * friction_budget
	yaw_rate = lerpf(yaw_rate, target_yaw_rate, 1.0 - exp(-5.5 * safe_delta))
	for wheel_index in range(4):
		var wheel_slip := absf(steer) * speed_ratio * (0.45 if wheel_index < 2 else 0.28) + (0.34 if handbrake else 0.0)
		var corner_load := wheel_normal_loads[wheel_index]
		var heat_input := wheel_slip * (8.0 if drifting else 3.0) * (0.75 + corner_load) + longitudinal_demand * 1.8 * corner_load * 4.0
		tire_temperatures[wheel_index] = clampf(tire_temperatures[wheel_index] + (heat_input - (tire_temperatures[wheel_index] - 24.0) * 0.12) * safe_delta, 20.0, 125.0)
		tire_wear[wheel_index] = clampf(tire_wear[wheel_index] + wheel_slip * safe_delta * 0.0008, 0.0, 1.0)
	if absf(speed) < 0.25:
		lateral_velocity = move_toward(lateral_velocity, 0.0, safe_delta * 8.0)

	elapsed += safe_delta
	var pitch_load := (0.085 if braking else -0.025 * clampf(throttle, 0.0, 1.0)) * speed_ratio
	var roll_load := steer * speed_ratio * grip * (0.055 if not drifting else 0.075)
	# Dynamic axle/corner loading transfers normal force under braking and cornering.
	# The four values are normalized so total tire load remains one vehicle weight.
	var load_front := clampf(0.25 + pitch_load * 0.62, 0.12, 0.38)
	var load_left := clampf(0.25 + roll_load * 0.48, 0.12, 0.38)
	wheel_normal_loads = [
		load_front + (load_left - 0.25),
		load_front - (load_left - 0.25),
		(0.5 - load_front) + (0.25 - load_left),
		(0.5 - load_front) - (0.25 - load_left)
	]
	var load_total := 0.0
	for corner_load in wheel_normal_loads:
		load_total += maxf(0.05, corner_load)
	for wheel_index in range(4):
		wheel_normal_loads[wheel_index] = maxf(0.05, wheel_normal_loads[wheel_index]) / load_total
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
		"wheel_normal_loads": wheel_normal_loads.duplicate(),
		"grip": grip,
		"brake_fade": brake_fade,
		"brake_temperature": brake_temperature,
		"engine_temperature": engine_temperature,
		"engine_stress": engine_stress,
		"drivetrain_condition": drivetrain_condition,
		"average_tire_wear": wear_average,
		"friction_budget": friction_budget,
		"longitudinal_demand": longitudinal_demand,
		"lateral_demand": lateral_demand,
		"yaw_rate": yaw_rate,
		"slip_angle": slip_angle,
		"tire_temperatures": tire_temperatures.duplicate(),
		"tire_wear": tire_wear.duplicate()
	}


func get_suspension_offsets() -> Array[float]:
	return suspension_offsets.duplicate()


func reset() -> void:
	lateral_velocity = 0.0
	suspension_offsets = [0.0, 0.0, 0.0, 0.0]
	suspension_velocities = [0.0, 0.0, 0.0, 0.0]
	wheel_normal_loads = [0.25, 0.25, 0.25, 0.25]
	elapsed = 0.0
	yaw_rate = 0.0
	slip_angle = 0.0
	tire_temperatures = [28.0, 28.0, 28.0, 28.0]
	tire_wear = [0.0, 0.0, 0.0, 0.0]
	brake_temperature = 28.0
	engine_temperature = 78.0
	engine_stress = 0.0
	drivetrain_condition = 1.0


func get_control_assist(speed: float, traction: float, braking: bool, throttle: float, drifting: bool, handbrake: bool) -> Dictionary:
	# Lightweight electronic aids: reduce engine torque when driven wheels would spin,
	# and pulse braking on low-grip surfaces instead of pretending the tires have infinite grip.
	var speed_ratio := clampf(absf(speed) / 16.0, 0.0, 1.0)
	var grip := clampf(traction, 0.25, 1.25)
	var throttle_load := clampf(absf(throttle), 0.0, 1.0)
	var wheel_spin_risk := clampf(throttle_load * speed_ratio * (1.0 - minf(grip, 1.0)) * 2.2, 0.0, 1.0)
	var traction_cut := wheel_spin_risk * 0.34 if not drifting and not handbrake else 0.0
	var abs_factor := 1.0
	if braking and absf(speed) > 2.0 and grip < 0.92:
		abs_factor = lerpf(1.0, 0.84, clampf((0.92 - grip) / 0.67, 0.0, 1.0))
	return {
		"traction_cut": traction_cut,
		"engine_torque_factor": 1.0 - traction_cut,
		"abs_brake_factor": abs_factor,
		"wheel_spin_risk": wheel_spin_risk
	}


func get_tire_state() -> Dictionary:
	return {
		"temperatures": tire_temperatures.duplicate(),
		"wear": tire_wear.duplicate(),
		"yaw_rate": yaw_rate,
		"slip_angle": slip_angle,
		"brake_temperature": brake_temperature,
		"engine_temperature": engine_temperature,
		"engine_stress": engine_stress,
		"drivetrain_condition": drivetrain_condition,
		"wheel_normal_loads": wheel_normal_loads.duplicate()
	}
