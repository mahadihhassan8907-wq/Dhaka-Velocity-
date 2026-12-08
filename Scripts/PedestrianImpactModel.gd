extends RefCounted
class_name PedestrianImpactModel

# Non-graphic gameplay classification; presentation and recovery are handled by NPC AI.
const MIN_CONTACT_SPEED := 1.2


func evaluate(relative_velocity: Vector3) -> Dictionary:
	var impact_speed := relative_velocity.length()
	if impact_speed < MIN_CONTACT_SPEED:
		return {}
	var severity := clampf((impact_speed - MIN_CONTACT_SPEED) / 22.0, 0.0, 1.0)
	var state := "startled"
	var recovery_time := 3.0
	var emergency_required := false
	var fatal := false
	if impact_speed >= 26.0:
		state = "fatal"
		recovery_time = 45.0
		emergency_required = true
		fatal = true
	elif impact_speed >= 14.0:
		state = "unconscious"
		recovery_time = 30.0
		emergency_required = true
	elif impact_speed >= 7.0:
		state = "seriously_injured"
		recovery_time = 20.0
		emergency_required = true
	elif impact_speed >= 2.5:
		state = "injured"
		recovery_time = 12.0
		emergency_required = true
	return {
		"impact_speed": impact_speed,
		"severity": severity,
		"state": state,
		"recovery_time": recovery_time,
		"emergency_required": emergency_required,
		"fatal": fatal
	}
