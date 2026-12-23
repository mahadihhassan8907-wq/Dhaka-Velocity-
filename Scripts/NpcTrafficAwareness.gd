extends Node
## Local perception layer for pedestrian/NPC actors. It computes safe lateral
## steering around nearby vehicles and exposes an auditable avoidance decision.
const HORIZON := 9.0
const SIDE_STEP := 2.8
var decisions: Dictionary = {}
var scan_clock := 0.0


func _physics_process(delta: float) -> void:
	scan_clock += delta
	if scan_clock < 0.12:
		return
	scan_clock = 0.0
	var root := get_parent()
	if root == null:
		return
	var vehicles: Array[Node3D] = []
	var pedestrians: Array[Node3D] = []
	for candidate in root.find_children("*", "Node3D", true, false):
		if not is_instance_valid(candidate):
			continue
		if candidate.has_meta("traffic_vehicle") or candidate.name.to_lower().contains("traffic"):
			vehicles.append(candidate)
		elif candidate.has_meta("pedestrian_actor") or candidate.has_meta("protagonist_life_actor"):
			pedestrians.append(candidate)
	for pedestrian in pedestrians:
		var velocity := Vector3.ZERO
		if pedestrian is CharacterBody3D:
			velocity = (pedestrian as CharacterBody3D).velocity
		var forward := velocity.normalized() if velocity.length_squared() > 0.04 else -pedestrian.global_transform.basis.z
		var best_score := 0.0
		var chosen := Vector3.ZERO
		var hazard_name := ""
		for vehicle in vehicles:
			var offset := vehicle.global_position - pedestrian.global_position
			offset.y = 0.0
			var distance := offset.length()
			if distance < 0.1 or distance > HORIZON:
				continue
			var alignment := forward.dot(offset.normalized())
			if alignment < 0.35:
				continue
			var score := alignment * (1.0 - distance / HORIZON)
			if score > best_score:
				best_score = score
				var side := forward.cross(Vector3.UP).normalized()
				chosen = side * (SIDE_STEP if pedestrian.global_position.dot(side) >= vehicle.global_position.dot(side) else -SIDE_STEP)
				hazard_name = vehicle.name
		var key := str(pedestrian.get_instance_id())
		decisions[key] = {"hazard": hazard_name, "avoidance": chosen, "risk": best_score, "updated": Time.get_ticks_msec()}
		pedestrian.set_meta("traffic_avoidance_vector", chosen)
		pedestrian.set_meta("traffic_collision_risk", best_score)
	if decisions.size() > 512:
		decisions.clear()


func get_decision(actor: Node3D) -> Dictionary:
	if not is_instance_valid(actor):
		return {}
	return (decisions.get(str(actor.get_instance_id()), {}) as Dictionary).duplicate(true)


func get_audit() -> Dictionary:
	var active_risks := 0
	for decision in decisions.values():
		if float(decision.get("risk", 0.0)) > 0.2:
			active_risks += 1
	return {"tracked_actors": decisions.size(), "active_avoidance_decisions": active_risks}
