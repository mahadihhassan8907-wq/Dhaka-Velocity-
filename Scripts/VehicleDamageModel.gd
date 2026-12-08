extends RefCounted
class_name VehicleDamageModel

# Lightweight, deterministic damage data. Visual deformation and debris are
# deliberately handled by the presentation layer, not per-panel rigid bodies.
const COMPONENT_MAX_HEALTH := 100.0
const MIN_IMPACT_SPEED := 1.2
const IMPACT_COOLDOWN := 0.28

var component_health: Dictionary = {}
var chassis_health := COMPONENT_MAX_HEALTH
var engine_health := COMPONENT_MAX_HEALTH
var total_wreck := false
var impact_cooldown := 0.0


func _init() -> void:
	reset()


func reset() -> void:
	component_health = {
		"front": COMPONENT_MAX_HEALTH,
		"rear": COMPONENT_MAX_HEALTH,
		"left_side": COMPONENT_MAX_HEALTH,
		"right_side": COMPONENT_MAX_HEALTH,
		"front_left": COMPONENT_MAX_HEALTH,
		"front_right": COMPONENT_MAX_HEALTH,
		"rear_left": COMPONENT_MAX_HEALTH,
		"rear_right": COMPONENT_MAX_HEALTH,
		"roof": COMPONENT_MAX_HEALTH,
		"underbody": COMPONENT_MAX_HEALTH
	}
	chassis_health = COMPONENT_MAX_HEALTH
	engine_health = COMPONENT_MAX_HEALTH
	total_wreck = false
	impact_cooldown = 0.0


func tick(delta: float) -> void:
	impact_cooldown = maxf(0.0, impact_cooldown - maxf(delta, 0.0))


func classify_zone(local_contact: Vector3) -> String:
	if local_contact.y > 0.38:
		return "roof"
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
	return "front"


func apply_impact(local_contact: Vector3, relative_velocity: Vector3, local_normal: Vector3 = Vector3.ZERO) -> Dictionary:
	if total_wreck or impact_cooldown > 0.0:
		return {}
	var impact_speed := relative_velocity.length()
	if impact_speed < MIN_IMPACT_SPEED:
		return {}
	var zone := classify_zone(local_contact)
	var severity := clampf((impact_speed - MIN_IMPACT_SPEED) / 18.0, 0.0, 1.0)
	var component_loss := clampf(pow(severity, 1.28) * 72.0, 0.0, 72.0)
	var chassis_loss := component_loss * 0.42
	component_health[zone] = maxf(0.0, float(component_health.get(zone, COMPONENT_MAX_HEALTH)) - component_loss)
	chassis_health = maxf(0.0, chassis_health - chassis_loss)
	var engine_loss := 0.0
	if zone == "front" or zone == "front_left" or zone == "front_right" or zone == "underbody":
		engine_loss = component_loss * (0.58 if zone == "front" else 0.34)
		engine_health = maxf(0.0, engine_health - engine_loss)
	impact_cooldown = IMPACT_COOLDOWN
	total_wreck = engine_health <= 0.0 or chassis_health <= 0.0
	return {
		"zone": zone,
		"impact_speed": impact_speed,
		"severity": severity,
		"component_loss": component_loss,
		"chassis_loss": chassis_loss,
		"engine_loss": engine_loss,
		"condition_loss": chassis_loss * 0.55 + engine_loss * 0.45,
		"total_wreck": total_wreck,
		"blast_eligible": total_wreck and severity >= 0.92 and engine_health <= 12.0
	}


func get_save_data() -> Dictionary:
	return {
		"component_health": component_health.duplicate(true),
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
	chassis_health = clampf(float(data.get("chassis_health", COMPONENT_MAX_HEALTH)), 0.0, COMPONENT_MAX_HEALTH)
	engine_health = clampf(float(data.get("engine_health", COMPONENT_MAX_HEALTH)), 0.0, COMPONENT_MAX_HEALTH)
	total_wreck = bool(data.get("total_wreck", false)) or chassis_health <= 0.0 or engine_health <= 0.0
