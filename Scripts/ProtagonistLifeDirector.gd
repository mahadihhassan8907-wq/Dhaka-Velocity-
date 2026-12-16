extends Node3D
## Lightweight, persistent daily-life simulation for the two protagonists not currently controlled.
## The active protagonist remains under the normal player controller; switching hands off their
## last position to this director and takes control of the selected protagonist's current position.

const CHARACTER_NAMES: Array[String] = ["Marcus", "Felix", "Damian"]
const ROUTE_OFFSETS: Array = [
	[Vector3(-8.0, 0.0, -12.0), Vector3(17.0, 0.0, -9.0), Vector3(13.0, 0.0, 16.0), Vector3(0.0, 0.0, -7.0)],
	[Vector3(-14.0, 0.0, -9.0), Vector3(-20.0, 0.0, 13.0), Vector3(12.0, 0.0, 19.0), Vector3(0.0, 0.0, -7.0)],
	[Vector3(14.0, 0.0, -11.0), Vector3(21.0, 0.0, 8.0), Vector3(-15.0, 0.0, 18.0), Vector3(0.0, 0.0, -7.0)]
]
const WALK_SPEEDS: Array[float] = [1.85, 2.05, 1.72]
const GRAVITY: float = 20.0

var active_index: int = 0
var positions: Array[Vector3] = []
var homes: Array[Vector3] = []
var actors: Dictionary = {}
var player_ref: Node3D
var initialized: bool = false
var simulation_clock: float = 0.0
var social_encounters: int = 0
var phone_interactions: int = 0
var relationship_scores: Dictionary = {}


func initialize(selected_index: int, saved_positions: Array, home_positions: Array, visual_sources: Array, controlled_player: Node3D, saved_relationships: Dictionary = {}) -> void:
	relationship_scores = saved_relationships.duplicate(true)
	active_index = clampi(selected_index, 0, 2)
	player_ref = controlled_player
	positions.clear()
	homes.clear()
	for index in range(3):
		var saved_position: Vector3 = saved_positions[index] if index < saved_positions.size() else Vector3.ZERO
		var home_position: Vector3 = home_positions[index] if index < home_positions.size() else Vector3.ZERO
		positions.append(saved_position)
		homes.append(home_position)
	for index in range(3):
		if index != active_index:
			var spawn_position: Vector3 = positions[index]
			if spawn_position.length() < 0.1:
				spawn_position = homes[index] + Vector3(0.0, 1.0, -7.0)
			_spawn_actor(index, spawn_position, visual_sources)
	initialized = true


func _spawn_actor(index: int, spawn_position: Vector3, visual_sources: Array) -> void:
	if actors.has(index):
		return
	var body := CharacterBody3D.new()
	body.name = "Autonomous_" + CHARACTER_NAMES[index]
	body.position = Vector3(spawn_position.x, maxf(1.0, spawn_position.y), spawn_position.z)
	body.collision_layer = 4
	body.collision_mask = 1
	body.floor_snap_length = 0.28
	body.safe_margin = 0.04
	body.set_meta("protagonist_life_actor", true)
	body.set_meta("protagonist_index", index)
	var capsule := CollisionShape3D.new()
	var capsule_shape := CapsuleShape3D.new()
	capsule_shape.radius = 0.30
	capsule_shape.height = 1.82
	capsule.shape = capsule_shape
	body.add_child(capsule)
	add_child(body)
	var phone := MeshInstance3D.new()
	phone.name = "Autonomous_Phone"
	var phone_mesh := BoxMesh.new()
	phone_mesh.size = Vector3(0.075, 0.13, 0.012)
	phone.mesh = phone_mesh
	var phone_material := StandardMaterial3D.new()
	phone_material.albedo_color = Color(0.025, 0.035, 0.05)
	phone_material.metallic = 0.35
	phone_material.roughness = 0.28
	phone.material_override = phone_material
	phone.position = Vector3(0.34, 1.13, -0.18)
	phone.visible = false
	body.add_child(phone)
	var commuter_vehicle := Node3D.new()
	commuter_vehicle.name = "Autonomous_Commuter_Vehicle"
	commuter_vehicle.position = Vector3(0.0, -0.48, 0.0)
	var vehicle_paint := StandardMaterial3D.new()
	vehicle_paint.albedo_color = [Color(0.12, 0.22, 0.34), Color(0.68, 0.12, 0.08), Color(0.18, 0.24, 0.19)][index]
	vehicle_paint.metallic = 0.58
	vehicle_paint.roughness = 0.27
	vehicle_paint.clearcoat_enabled = true
	vehicle_paint.clearcoat = 0.35
	var glass_paint := StandardMaterial3D.new()
	glass_paint.albedo_color = Color(0.035, 0.075, 0.105, 0.88)
	glass_paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_paint.metallic = 0.2
	glass_paint.roughness = 0.16
	var car_body := MeshInstance3D.new()
	var car_body_mesh := BoxMesh.new()
	car_body_mesh.size = Vector3(1.78, 0.48, 3.35)
	car_body.mesh = car_body_mesh
	car_body.material_override = vehicle_paint
	car_body.position.y = 0.47
	commuter_vehicle.add_child(car_body)
	var cabin := MeshInstance3D.new()
	var cabin_mesh := BoxMesh.new()
	cabin_mesh.size = Vector3(1.48, 0.58, 1.72)
	cabin.mesh = cabin_mesh
	cabin.material_override = glass_paint
	cabin.position = Vector3(0.0, 0.91, -0.12)
	commuter_vehicle.add_child(cabin)
	for wheel_x in [-0.88, 0.88]:
		for wheel_z in [-1.08, 1.08]:
			var wheel := MeshInstance3D.new()
			var wheel_mesh := CylinderMesh.new()
			wheel_mesh.top_radius = 0.32
			wheel_mesh.bottom_radius = 0.32
			wheel_mesh.height = 0.18
			wheel.mesh = wheel_mesh
			wheel.rotation.z = PI * 0.5
			wheel.position = Vector3(wheel_x, 0.27, wheel_z)
			var rubber := StandardMaterial3D.new()
			rubber.albedo_color = Color(0.025, 0.028, 0.032)
			wheel.material_override = rubber
			commuter_vehicle.add_child(wheel)
	commuter_vehicle.visible = false
	body.add_child(commuter_vehicle)

	var model := _instantiate_protagonist_model(index)
	if model == null and index < visual_sources.size() and visual_sources[index] is Node3D:
		# Only the lightweight procedural fallback is duplicated. Imported GLBs are
		# instantiated from their PackedScene to avoid Node.duplicate cache warnings.
		model = (visual_sources[index] as Node3D).duplicate() as Node3D
	if model != null:
		model.name = CHARACTER_NAMES[index] + "_Autonomous_Model"
		model.visible = true
		body.add_child(model)
		model.set_meta("autonomous_visual", true)
	else:
		push_warning("No visual source found for autonomous protagonist " + CHARACTER_NAMES[index])

	var animator: AnimationPlayer
	if model != null:
		var animation_nodes := model.find_children("*", "AnimationPlayer", true, false)
		if not animation_nodes.is_empty():
			animator = animation_nodes[0] as AnimationPlayer
			_play_animation(animator, "idle")
	var rng := RandomNumberGenerator.new()
	rng.seed = 74021 + index * 7919
	var slot := _get_schedule_slot(_get_world_hour())
	var target := _get_schedule_target(index, slot)
	var data := {
		"index": index,
		"body": body,
		"model": model,
		"animator": animator,
		"rng": rng,
		"slot": slot,
		"anchor": target,
		"target": target,
		"wait": rng.randf_range(1.0, 4.0),
		"stuck": 0.0,
		"last_position": body.global_position,
		"activity_steps": 0,
		"phase": rng.randf_range(0.0, TAU),
		"clip": "idle",
		"phone": phone,
		"vehicle": commuter_vehicle,
		"activity": "settling_in",
		"activity_timer": rng.randf_range(5.0, 12.0),
		"social_cooldown": 0.0
	}
	actors[index] = data
	positions[index] = body.global_position


func _instantiate_protagonist_model(index: int) -> Node3D:
	var model_path := "res://Assets/Characters/%s_Original.glb" % CHARACTER_NAMES[index]
	if not ResourceLoader.exists(model_path):
		return null
	var packed_model := load(model_path) as PackedScene
	if packed_model == null:
		return null
	var instance := packed_model.instantiate() as Node3D
	if instance == null:
		return null
	instance.position = Vector3(0.0, -1.0, 0.0)
	instance.set_meta("production_character_glb", true)
	var animation_nodes := instance.find_children("*", "AnimationPlayer", true, false)
	for animation_node in animation_nodes:
		var animator := animation_node as AnimationPlayer
		var idle_clip := ""
		for clip_name in animator.get_animation_list():
			var clip := animator.get_animation(clip_name)
			if clip != null:
				clip.loop_mode = Animation.LOOP_LINEAR
			if String(clip_name).to_lower().contains("idle"):
				idle_clip = String(clip_name)
		if not idle_clip.is_empty():
			animator.play(idle_clip)
	return instance


func _physics_process(delta: float) -> void:
	if not initialized:
		return
	simulation_clock += delta
	var world_hour := _get_world_hour()
	for index_variant in actors.keys():
		var index := int(index_variant)
		var data: Dictionary = actors[index]
		var body := data.get("body") as CharacterBody3D
		if not is_instance_valid(body):
			continue
		var slot := _get_schedule_slot(world_hour)
		if slot != int(data.get("slot", -1)):
			data["slot"] = slot
			var new_anchor := _get_schedule_target(index, slot)
			data["anchor"] = new_anchor
			data["target"] = new_anchor
			data["wait"] = 0.5
			data["activity_steps"] = 0
			data["stuck"] = 0.0
			data["activity"] = _activity_for_slot(slot)
		data["social_cooldown"] = maxf(0.0, float(data.get("social_cooldown", 0.0)) - delta)
		var wait_time := float(data.get("wait", 0.0))
		if wait_time > 0.0:
			data["wait"] = maxf(0.0, wait_time - delta)
			body.velocity.x = move_toward(body.velocity.x, 0.0, delta * 8.0)
			body.velocity.z = move_toward(body.velocity.z, 0.0, delta * 8.0)
			var activity_timer := float(data.get("activity_timer", 0.0)) - delta
			data["activity_timer"] = activity_timer
			var phone_prop := data.get("phone") as MeshInstance3D
			if activity_timer <= 0.0:
				var activity_rng := data.get("rng") as RandomNumberGenerator
				if activity_rng.randf() < 0.28:
					data["activity"] = "checking_phone"
					if is_instance_valid(phone_prop):
						phone_prop.visible = true
					phone_interactions += 1
				else:
					data["activity"] = "taking_a_break"
					if is_instance_valid(phone_prop):
						phone_prop.visible = false
				data["activity_timer"] = activity_rng.randf_range(3.0, 7.0)
			elif String(data.get("activity", "")) != "checking_phone" and is_instance_valid(phone_prop):
				phone_prop.visible = false
			_set_actor_animation(data, "idle")
		else:
			var target: Vector3 = data.get("target", body.global_position)
			var to_target := target - body.global_position
			to_target.y = 0.0
			if to_target.length() <= 1.45:
				var rng := data.get("rng") as RandomNumberGenerator
				data["wait"] = rng.randf_range(7.0, 18.0)
				var parked_vehicle := data.get("vehicle") as Node3D
				if is_instance_valid(parked_vehicle):
					parked_vehicle.visible = false
				var visible_model := data.get("model") as Node3D
				if is_instance_valid(visible_model):
					visible_model.visible = true
				data["activity_steps"] = int(data.get("activity_steps", 0)) + 1
				if int(data["activity_steps"]) >= 3:
					data["target"] = data["anchor"]
					data["activity_steps"] = 0
				else:
					var wander := Vector3(rng.randf_range(-4.5, 4.5), 0.0, rng.randf_range(-4.5, 4.5))
					data["target"] = data["anchor"] + wander
				_set_actor_animation(data, "idle")
			else:
				var social_partner: Dictionary = {}
				for other_variant in actors.keys():
					var other_index := int(other_variant)
					if other_index == index:
						continue
					var other_data: Dictionary = actors[other_index]
					var other_body := other_data.get("body") as CharacterBody3D
					if is_instance_valid(other_body) and body.global_position.distance_to(other_body.global_position) < 3.2 and float(data.get("social_cooldown", 0.0)) <= 0.0:
						social_partner = other_data
						break
				if not social_partner.is_empty():
					var partner_body := social_partner.get("body") as CharacterBody3D
					if is_instance_valid(partner_body):
						var face_partner := partner_body.global_position - body.global_position
						face_partner.y = 0.0
						if face_partner.length_squared() > 0.01:
							body.rotation.y = lerp_angle(body.rotation.y, atan2(-face_partner.x, -face_partner.z), minf(1.0, delta * 4.0))
							partner_body.rotation.y = lerp_angle(partner_body.rotation.y, atan2(face_partner.x, face_partner.z), minf(1.0, delta * 4.0))
					body.velocity.x = move_toward(body.velocity.x, 0.0, delta * 10.0)
					body.velocity.z = move_toward(body.velocity.z, 0.0, delta * 10.0)
					data["activity"] = "socializing"
					data["wait"] = 2.5
					data["social_cooldown"] = 18.0
					var pair_key := "%d-%d" % [mini(index, other_index), maxi(index, other_index)]
					relationship_scores[pair_key] = mini(100, int(relationship_scores.get(pair_key, 0)) + 1)
					social_partner["activity"] = "socializing"
					social_partner["wait"] = 2.5
					social_partner["social_cooldown"] = 18.0
					data["activity_timer"] = 2.5
					var phone_social := data.get("phone") as MeshInstance3D
					if is_instance_valid(phone_social):
						phone_social.visible = false
					social_encounters += 1
					_set_actor_animation(data, "idle")
				else:
					data["activity"] = "commuting_on_foot"
					var direction := to_target.normalized()
					if is_instance_valid(player_ref) and body.global_position.distance_to(player_ref.global_position) < 3.2:
						var away := body.global_position - player_ref.global_position
						away.y = 0.0
						if away.length_squared() > 0.01:
							data["target"] = body.global_position + away.normalized() * 7.0
							target = data["target"]
							to_target = target - body.global_position
							to_target.y = 0.0
							direction = to_target.normalized()
					var commute_vehicle := data.get("vehicle") as Node3D
					var commuting_by_vehicle := int(data.get("slot", 0)) == 1 and body.global_position.distance_to(data.get("target", body.global_position)) > 12.0 and is_instance_valid(commute_vehicle)
					if is_instance_valid(commute_vehicle):
						commute_vehicle.visible = commuting_by_vehicle
					var actor_model := data.get("model") as Node3D
					if is_instance_valid(actor_model):
						actor_model.visible = not commuting_by_vehicle
					var travel_speed := 6.2 if commuting_by_vehicle else WALK_SPEEDS[index]
					body.velocity.x = direction.x * travel_speed
					body.velocity.z = direction.z * travel_speed
					var wanted_yaw := atan2(-direction.x, -direction.z)
					body.rotation.y = lerp_angle(body.rotation.y, wanted_yaw, minf(1.0, delta * 5.5))
					_set_actor_animation(data, "walk")
		if body.is_on_floor():
			body.velocity.y = 0.0
		else:
			body.velocity.y -= GRAVITY * delta
		body.move_and_slide()
		var previous_position: Vector3 = data.get("last_position", body.global_position)
		var moved_distance := Vector2(body.global_position.x - previous_position.x, body.global_position.z - previous_position.z).length()
		var desired_target: Vector3 = data.get("target", body.global_position)
		if moved_distance < 0.025 and body.global_position.distance_to(desired_target) > 2.0 and float(data.get("wait", 0.0)) <= 0.0:
			data["stuck"] = float(data.get("stuck", 0.0)) + delta
		else:
			data["stuck"] = 0.0
		if float(data.get("stuck", 0.0)) > 2.2:
			var rng_stuck := data.get("rng") as RandomNumberGenerator
			var escape_offset := Vector3(rng_stuck.randf_range(-9.0, 9.0), 0.0, rng_stuck.randf_range(-9.0, 9.0))
			data["target"] = data["anchor"] + escape_offset
			data["stuck"] = 0.0
		data["last_position"] = body.global_position
		positions[index] = body.global_position
		if data.get("model") is Node3D and data.get("animator") == null:
			var fallback_model := data["model"] as Node3D
			var base_y := float(fallback_model.get_meta("autonomous_base_y", fallback_model.position.y))
			fallback_model.set_meta("autonomous_base_y", base_y)
			var phase := simulation_clock * 1.55 + float(data.get("phase", 0.0))
			fallback_model.position.y = base_y + sin(phase) * 0.009


func _activity_for_slot(slot: int) -> String:
	match slot:
		0: return "morning_routine"
		1: return "work_or_errands"
		2: return "evening_recreation"
		_: return "returning_home"


func _get_world_hour() -> float:
	var parent := get_parent()
	if parent != null:
		var day_fraction := float(parent.get("time_of_day"))
		return fposmod(day_fraction, 1.0) * 24.0
	return 12.0


func _get_schedule_slot(hour: float) -> int:
	if hour >= 5.0 and hour < 8.0:
		return 0 # Morning: breakfast / neighbourhood walk.
	if hour >= 8.0 and hour < 17.0:
		return 1 # Day: work / errands.
	if hour >= 17.0 and hour < 21.0:
		return 2 # Evening: recreation / social visit.
	return 3 # Night: return home.


func _get_schedule_target(index: int, slot: int) -> Vector3:
	var offset: Vector3 = ROUTE_OFFSETS[index][slot]
	var target: Vector3 = homes[index] + offset
	target.y = 1.0
	return target


func _set_actor_animation(data: Dictionary, state: String) -> void:
	var animator := data.get("animator") as AnimationPlayer
	if animator == null:
		return
	if String(data.get("clip", "")) == state:
		return
	var wanted := state.to_lower()
	for clip_name in animator.get_animation_list():
		if String(clip_name).to_lower().contains(wanted):
			if animator.current_animation != clip_name:
				animator.play(clip_name)
			data["clip"] = state
			return
	if state != "idle":
		_play_animation(animator, "idle")
		data["clip"] = "idle"


func _play_animation(animator: AnimationPlayer, wanted: String) -> void:
	if animator == null:
		return
	for clip_name in animator.get_animation_list():
		if String(clip_name).to_lower().contains(wanted):
			animator.play(clip_name)
			return


func switch_active_character(new_index: int, old_player_position: Vector3) -> Vector3:
	new_index = clampi(new_index, 0, 2)
	if new_index == active_index:
		return old_player_position
	positions[active_index] = old_player_position
	if not actors.has(active_index):
		_spawn_actor(active_index, old_player_position, _get_visual_sources())
	var next_position: Vector3 = positions[new_index]
	if actors.has(new_index):
		var next_data: Dictionary = actors[new_index]
		var next_body := next_data.get("body") as CharacterBody3D
		if is_instance_valid(next_body):
			next_position = next_body.global_position
			next_body.free()
		actors.erase(new_index)
	active_index = new_index
	positions[new_index] = next_position
	return next_position


func _get_visual_sources() -> Array:
	var result: Array = []
	var player_node := player_ref
	if is_instance_valid(player_node):
		for child in player_node.get_children():
			if child is Node3D and CHARACTER_NAMES.has(String(child.name).replace("_Original_Model", "")):
				result.append(child)
	return result


func get_character_positions() -> Array[Vector3]:
	for index_variant in actors.keys():
		var index := int(index_variant)
		var data: Dictionary = actors[index]
		var body := data.get("body") as CharacterBody3D
		if is_instance_valid(body):
			positions[index] = body.global_position
	return positions.duplicate()


func get_actor_model_count() -> int:
	var total := 0
	for data_variant in actors.values():
		var data: Dictionary = data_variant
		if data.get("model") is Node3D:
			total += 1
	return total


func get_actor_count() -> int:
	return actors.size()


func get_actor_activity(index: int) -> String:
	if not actors.has(index):
		return "player_controlled" if index == active_index else "inactive"
	var data: Dictionary = actors[index]
	return String(data.get("activity", "idle"))


func get_relationship_save_data() -> Dictionary:
	return relationship_scores.duplicate(true)


func get_social_encounter_count() -> int:
	return social_encounters


func get_phone_interaction_count() -> int:
	return phone_interactions


func get_active_index() -> int:
	return active_index


func is_actor_autonomous(index: int) -> bool:
	return actors.has(index)


func get_actor_state(index: int) -> String:
	if not actors.has(index):
		return "player_controlled" if index == active_index else "inactive"
	var data: Dictionary = actors[index]
	if float(data.get("wait", 0.0)) > 0.0:
		return "idle"
	return "walking"
