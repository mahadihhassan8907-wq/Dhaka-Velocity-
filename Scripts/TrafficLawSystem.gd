extends RefCounted
class_name TrafficLawSystem

const SPEED_LIMIT_KMH := 50.0
const ENFORCEMENT_THRESHOLD_KMH := 55.0
const CAMERA_RANGE := 8.0
const CAMERA_COOLDOWN_SECONDS := 12.0

var cooldown_remaining := 0.0
var total_fines := 0


func tick(delta: float) -> void:
	cooldown_remaining = maxf(0.0, cooldown_remaining - maxf(delta, 0.0))


func check_speed_camera(speed_kmh: float, distance_to_camera: float) -> Dictionary:
	if cooldown_remaining > 0.0 or distance_to_camera > CAMERA_RANGE or speed_kmh <= ENFORCEMENT_THRESHOLD_KMH:
		return {}
	var excess_speed := maxf(0.0, speed_kmh - ENFORCEMENT_THRESHOLD_KMH)
	var fine := mini(120, 35 + int(floor(excess_speed / 5.0)) * 10)
	cooldown_remaining = CAMERA_COOLDOWN_SECONDS
	total_fines += 1
	return {
		"fine": fine,
		"speed_kmh": int(round(speed_kmh)),
		"speed_limit_kmh": int(SPEED_LIMIT_KMH),
		"total_fines": total_fines
	}


func get_save_data() -> Dictionary:
	return {
		"cooldown_remaining": cooldown_remaining,
		"total_fines": total_fines
	}


func load_save_data(data: Dictionary) -> void:
	cooldown_remaining = clampf(float(data.get("cooldown_remaining", 0.0)), 0.0, CAMERA_COOLDOWN_SECONDS)
	total_fines = maxi(0, int(data.get("total_fines", 0)))
