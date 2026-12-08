extends RefCounted
class_name VehicleDamageModel

# Deterministic, low-cost damage state. Panel deformation and breakable visuals
# are owned by the vehicle presentation layer.
const COMPONENT_MAX_HEALTH := 100.0
const MIN_IMPACT_SPEED := 1.2
const IMPACT_COOLDOWN := 0.28

var component_health: Dictionary = {}
var part_health: Dictionary = {}
var panel_deformation: Dictionary = {}
var chassis_health := COMPONENT_MAX_HEALTH
var engine_health := COMPONENT_MAX_HEALTH
var total_wreck := false
var impact_cooldown := 0.0


func _init() -> void:
	reset()


func reset() -> void:
	component_health = {
		"front": COMPONENT_MAX_HEALTH, "rear": COMPONENT_MAX_HEALTH,
		"left_side": COMPONENT_MAX_HEALTH, "right_side": COMPONENT_MAX_HEALTH,
		"front_left": COMPONENT_MAX_HEALTH, "front_right": COMPONENT_MAX_HEALTH,
		"rear_left": COMPONENT_MAX_HEALTH, "rear_right": COMPONENT_MAX_HEALTH,
		"roof": COMPONENT_MAX_HEALTH, "underbody": COMPONENT_MAX_HEALTH
	}
	part_health = {}
	panel_deformation = {}
	for zone in component_health.keys():
		panel_deformation[zone] = 0.0
	for part in [
		"driver_door", "passenger_door", "driver_mirror", "passenger_mirror",
		"front_windshield", "rear_windshield", "driver_window", "passenger_window",
		"front_left_headlamp", "front_right_headlamp", "rear_left_lamp", "rear_right_lamp",
		"front_bumper", "rear_bumper"
	]:
		part_health[part] = COMPONENT_MAX_HEALTH
	chassis_health = COMPONENT_MAX_HEALTH
	engine_health = COMPONENT_MAX_HEALTH
	total_wreck = false
	impact_cooldown = 0.0


func tick(delta: float) -> void:
	impact_cooldown = maxf(0.0, impact_cooldown - maxf(delta, 0.0))


func classify_zone(local_contact: Vector3) -> String:
	# Resolve the contacted exterior panel before height. Mirrors, upper doors and
	# windshields sit high on the vehicle but must not be misclassified as roof hits.
	if local_contact.y < -0.28:
		return "underbody"
	var front := local_contact.z < -0.72
	var rear := local_contact.z > 0.72
	var left := local_contact.x < -0.42
	var right := local_contact.x > 0.42
	if front and left:
		return "front_left"
	if front and right:
		return "front_right"
	if rear and left:
		return "rear_left"
	if rear and right:
		return "rear_right"
	if front:
		return "front"
	if rear:
		return "rear"
	if left:
		return "left_side"
	if right:
		return "right_side"
	if local_contact.y > 0.38:
		return "roof"
	return "front"


func classify_part(local_contact: Vector3) -> String:
	var left := local_contact.x < 0.0
	var side := "driver" if left else "passenger"
	var abs_x := absf(local_contact.x)
	var y := local_contact.y
	var z := local_contact.z
	# Small exterior parts are tested before the larger door/glass regions.
	if abs_x > 0.68 and y > 0.34 and z > -1.12 and z < -0.48:
		return side + "_mirror"
	if z < -1.72 and abs_x > 0.24 and y > -0.12 and y < 0.62:
		return "front_left_headlamp" if left else "front_right_headlamp"
	if z > 1.72 and abs_x > 0.24 and y > -0.12 and y < 0.62:
		return "rear_left_lamp" if left else "rear_right_lamp"
	if z < -1.78 and y <= 0.12:
		return "front_bumper"
	if z > 1.78 and y <= 0.12:
		return "rear_bumper"
	if z < -0.72 and z > -1.48 and y > 0.48:
		return "front_windshield"
	if z > 0.72 and z < 1.48 and y > 0.48:
		return "rear_windshield"
	if abs_x > 0.68 and y > 0.42 and z > -1.22 and z < 1.12:
		return side + "_window"
	if abs_x > 0.78 and z > -1.48 and z < 1.25:
		return side + "_door"
	return ""


func apply_impact(local_contact: Vector3, relative_velocity: Vector3, local_normal: Vector3 = Vector3.ZERO) -> Dictionary:
	if total_wreck or impact_cooldown > 0.0:
		return {}
	var impact_speed := relative_velocity.length()
	if impact_speed < MIN_IMPACT_SPEED:
		return {}
	var zone := classify_zone(local_contact)
	var part := classify_part(local_contact)
	var severity := clampf((impact_speed - MIN_IMPACT_SPEED) / 18.0, 0.0, 1.0)
	var component_loss := clampf(pow(severity, 1.28) * 72.0, 0.0, 72.0)
	var chassis_loss := component_loss * 0.42
	component_health[zone] = maxf(0.0, float(component_health.get(zone, COMPONENT_MAX_HEALTH)) - component_loss)
	var part_loss := 0.0
	if not part.is_empty():
		part_loss = component_loss
		part_health[part] = maxf(0.0, float(part_health.get(part, COMPONENT_MAX_HEALTH)) - part_loss)
	chassis_health = maxf(0.0, chassis_health - chassis_loss)
	var engine_loss := 0.0
	if zone == "front" or zone == "front_left" or zone == "front_right" or zone == "underbody":
		engine_loss = component_loss * (0.58 if zone == "front" else 0.34)
		engine_health = maxf(0.0, engine_health - engine_loss)
	impact_cooldown = IMPACT_COOLDOWN
	total_wreck = engine_health <= 0.0 or chassis_health <= 0.0
	return {
		"zone": zone, "part": part, "part_loss": part_loss,
		"part_broken": not part.is_empty() and float(part_health[part]) <= 0.0,
		"impact_speed": impact_speed, "severity": severity,
		"component_loss": component_loss, "chassis_loss": chassis_loss,
		"engine_loss": engine_loss,
		"condition_loss": chassis_loss * 0.55 + engine_loss * 0.45,
		"deformation": _record_deformation(zone, severity),
		"sparks": severity >= 0.16,
		"debris_count": _debris_count(part, severity),
		"total_wreck": total_wreck,
		"blast_eligible": total_wreck and severity >= 0.92 and engine_health <= 12.0
	}


func _record_deformation(zone: String, severity: float) -> float:
	var current := float(panel_deformation.get(zone, 0.0))
	var added := pow(severity, 1.15) * 0.34
	var result := clampf(current + added, 0.0, 1.0)
	panel_deformation[zone] = result
	return result


func _debris_count(part: String, severity: float) -> int:
	if part.ends_with("_window") or part.ends_with("_windshield"):
		return 0 if severity < 0.22 else int(ceil(severity * 10.0))
	if part.ends_with("_mirror") or part.ends_with("_lamp"):
		return 0 if severity < 0.18 else int(ceil(severity * 4.0))
	return 0


func get_part_repair_cost(part: String) -> int:
	if not part_health.has(part):
		return -1
	var missing := COMPONENT_MAX_HEALTH - float(part_health[part])
	var base_cost := 0
	if part.ends_with("_windshield"):
		base_cost = 420
	elif part.ends_with("_window"):
		base_cost = 180
	elif part.ends_with("_mirror"):
		base_cost = 240
	elif part.ends_with("_headlamp") or part.ends_with("_lamp"):
		base_cost = 320
	elif part.ends_with("_bumper"):
		base_cost = 500
	elif part.ends_with("_door"):
		base_cost = 650
	return int(ceil(float(base_cost) * missing / COMPONENT_MAX_HEALTH))


func get_repair_quote(parts: Array = []) -> Dictionary:
	var quote := {}
	var total := 0
	var selected: Array = parts if not parts.is_empty() else part_health.keys()
	for part_value in selected:
		var part := String(part_value)
		var cost := get_part_repair_cost(part)
		if cost >= 0 and cost > 0:
			quote[part] = cost
			total += cost
	return {"parts": quote, "total": total}


func repair_parts(parts: Array = []) -> Dictionary:
	var quote := get_repair_quote(parts)
	for part in quote["parts"].keys():
		part_health[part] = COMPONENT_MAX_HEALTH
	return quote


func get_save_data() -> Dictionary:
	return {
		"component_health": component_health.duplicate(true),
		"part_health": part_health.duplicate(true),
		"panel_deformation": panel_deformation.duplicate(true),
		"chassis_health": chassis_health,
		"engine_health": engine_health,
		"total_wreck": total_wreck
	}


func load_save_data(data: Dictionary) -> void:
	reset()
	var saved_components: Variant = data.get("component_health", {})
	if saved_components is Dictionary:
		for key in component_health.keys():
			if saved_components.has(key):
				component_health[key] = clampf(float(saved_components[key]), 0.0, COMPONENT_MAX_HEALTH)
	var saved_parts: Variant = data.get("part_health", {})
	if saved_parts is Dictionary:
		for key in part_health.keys():
			if saved_parts.has(key):
				part_health[key] = clampf(float(saved_parts[key]), 0.0, COMPONENT_MAX_HEALTH)
	var saved_deformation: Variant = data.get("panel_deformation", {})
	if saved_deformation is Dictionary:
		for key in panel_deformation.keys():
			if saved_deformation.has(key):
				panel_deformation[key] = clampf(float(saved_deformation[key]), 0.0, 1.0)
	chassis_health = clampf(float(data.get("chassis_health", COMPONENT_MAX_HEALTH)), 0.0, COMPONENT_MAX_HEALTH)
	engine_health = clampf(float(data.get("engine_health", COMPONENT_MAX_HEALTH)), 0.0, COMPONENT_MAX_HEALTH)
	total_wreck = bool(data.get("total_wreck", false)) or chassis_health <= 0.0 or engine_health <= 0.0
