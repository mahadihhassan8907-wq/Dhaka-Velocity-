extends Node3D
## Lightweight, persistent daily-life simulation for the two protagonists not currently controlled.
## The active protagonist remains under the normal player controller; switching hands off their
## last position to this director and takes control of the selected protagonist's current position.

const CHARACTER_NAMES: Array[String] = ["Marcus", "Felix", "Damian"]
const ROUTE_OFFSETS: Array = [
	[Vector3(-8.0,0.0,-12.0),Vector3(8.0,0.0,-18.0),Vector3(17.0,0.0,-9.0),Vector3(13.0,0.0,16.0),Vector3(-12.0,0.0,13.0),Vector3(0.0,0.0,-7.0)],
	[Vector3(-14.0,0.0,-9.0),Vector3(-8.0,0.0,-19.0),Vector3(-20.0,0.0,13.0),Vector3(12.0,0.0,19.0),Vector3(18.0,0.0,-8.0),Vector3(0.0,0.0,-7.0)],
	[Vector3(14.0,0.0,-11.0),Vector3(8.0,0.0,-17.0),Vector3(21.0,0.0,8.0),Vector3(-15.0,0.0,18.0),Vector3(-19.0,0.0,-6.0),Vector3(0.0,0.0,-7.0)]
]
const WALK_SPEEDS: Array[float] = [1.85, 2.05, 1.72]
const SCHEDULE_ACTIVITY_NAMES: Array[String] = ["morning_exercise", "commute", "work_and_errands", "social_time", "evening_leisure", "rest_at_home"]
const GRAVITY: float = 20.0

var active_index: int = 0
var positions: Array[Vector3] = []
var homes: Array[Vector3] = []
var actors: Dictionary = {}
var player_ref: Node3D
var initialized: bool = false
var simulation_clock: float = 0.0
var social_relationships: Dictionary = {}
var social_pair_cooldowns: Dictionary = {}
var social_meetup_count: int = 0


func initialize(selected_index: int, saved_positions: Array, home_positions: Array, visual_sources: Array, controlled_player: Node3D) -> void:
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
		"activity": _get_schedule_activity(slot),
		"anchor": target,
		"target": target,
		"wait": rng.randf_range(1.0, 4.0),
		"stuck": 0.0,
		"last_position": body.global_position,
		"activity_steps": 0,
		"social_cooldown": rng.randf_range(8.0, 20.0),
		"phase": rng.randf_range(0.0, TAU),
		"clip": "idle"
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
		data["activity"] = _get_schedule_activity(slot)
		body.set_meta("life_activity", data["activity"])
		body.set_meta("life_schedule_slot", slot)
		var commute_state := "at_home"
		if slot == 1:
			commute_state = "commuting_to_work"
		elif slot == 2:
			commute_state = "at_work_or_errands"
		elif slot == 3:
			commute_state = "visiting_social_location"
		elif slot == 4:
			commute_state = "returning_or_leisure"
		body.set_meta("life_commute_state", commute_state)
		body.set_meta("life_destination", data.get("anchor", body.global_position))
		if slot != int(data.get("slot", -1)):
			data["slot"] = slot
			var new_anchor := _get_schedule_target(index, slot)
			data["anchor"] = new_anchor
			data["target"] = new_anchor
			data["wait"] = 0.5
			data["activity_steps"] = 0
			data["stuck"] = 0.0

		data["social_cooldown"] = maxf(0.0, float(data.get("social_cooldown", 0.0))-delta)
		var wait_time := float(data.get("wait", 0.0))
		if wait_time > 0.0:
			data["wait"] = maxf(0.0, wait_time - delta)
			body.velocity.x = move_toward(body.velocity.x, 0.0, delta * 8.0)
			body.velocity.z = move_toward(body.velocity.z, 0.0, delta * 8.0)
			if data["activity"] == "social_time" and String(body.get_meta("social_interaction", "none")) == "greeting_or_conversation":
				_set_actor_animation(data, "conversation")
			elif data["activity"] == "evening_leisure" and float(data.get("social_cooldown", 0.0)) <= 0.0:
				_set_actor_animation(data, "look_around")
			else:
				_set_actor_animation(data, "idle")
		else:
			var target: Vector3 = data.get("target", body.global_position)
			var to_target := target - body.global_position
			to_target.y = 0.0
			if to_target.length() <= 1.45:
				var rng := data.get("rng") as RandomNumberGenerator
				data["wait"] = rng.randf_range(7.0, 18.0)
				data["activity_steps"] = int(data.get("activity_steps", 0)) + 1
				# Actors pause at destinations, greet nearby life actors and then continue their schedule.
				if data["activity"] == "social_time" and float(data.get("social_cooldown", 0.0)) <= 0.0:
					data["social_cooldown"] = rng.randf_range(22.0, 48.0)
					body.set_meta("social_interaction", "greeting_or_conversation")
				else:
					body.set_meta("social_interaction", "none")
				if int(data["activity_steps"]) >= 3:
					data["target"] = data["anchor"]
					data["activity_steps"] = 0
				else:
					var wander := Vector3(rng.randf_range(-4.5, 4.5), 0.0, rng.randf_range(-4.5, 4.5))
					data["target"] = data["anchor"] + wander
				_set_actor_animation(data, "idle")
			else:
				var direction := to_target.normalized()
				var avoidance: Vector3 = body.get_meta("traffic_avoidance_vector", Vector3.ZERO)
				avoidance.y = 0.0
				if avoidance.length_squared() > 0.01:
					direction = (direction + avoidance.normalized() * 0.72).normalized()
				if is_instance_valid(player_ref) and body.global_position.distance_to(player_ref.global_position) < 3.2:
					data["activity"] = "evading_player"
					var away := body.global_position - player_ref.global_position
					away.y = 0.0
					if away.length_squared() > 0.01:
						data["target"] = body.global_position + away.normalized() * 7.0
						target = data["target"]
						to_target = target - body.global_position
						to_target.y = 0.0
						direction = to_target.normalized()
				body.velocity.x = direction.x * WALK_SPEEDS[index]
				body.velocity.z = direction.z * WALK_SPEEDS[index]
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

	_update_pair_social_interactions(delta)


func _update_pair_social_interactions(delta: float) -> void:
	if actors.size() < 2:
		return
	var actor_indices: Array = actors.keys()
	for first_slot in range(actor_indices.size()):
		for second_slot in range(first_slot + 1, actor_indices.size()):
			var first_index := int(actor_indices[first_slot])
			var second_index := int(actor_indices[second_slot])
			var pair_key := "%d:%d" % [mini(first_index, second_index), maxi(first_index, second_index)]
			var cooldown := maxf(0.0, float(social_pair_cooldowns.get(pair_key, 0.0)) - delta)
			social_pair_cooldowns[pair_key] = cooldown
			var first_data: Dictionary = actors[first_index]
			var second_data: Dictionary = actors[second_index]
			var first_body := first_data.get("body") as CharacterBody3D
			var second_body := second_data.get("body") as CharacterBody3D
			if not is_instance_valid(first_body) or not is_instance_valid(second_body):
				continue
			if String(first_data.get("activity", "")) != "social_time" or String(second_data.get("activity", "")) != "social_time" or cooldown > 0.0:
				continue
			var separation := first_body.global_position.distance_to(second_body.global_position)
			# During the shared evening social window, nearby protagonists deliberately
			# converge on a midpoint instead of wandering independently forever.
			if separation > 4.5 and separation <= 55.0:
				var midpoint := (first_body.global_position + second_body.global_position) * 0.5
				first_data["target"] = midpoint + Vector3(-1.25, 0.0, 0.0)
				second_data["target"] = midpoint + Vector3(1.25, 0.0, 0.0)
				first_data["social_meetup_active"] = true
				second_data["social_meetup_active"] = true
			elif separation <= 4.5:
				_register_social_meetup(first_index, second_index, pair_key, first_data, second_data, first_body, second_body)


func _register_social_meetup(first_index: int, second_index: int, pair_key: String, first_data: Dictionary, second_data: Dictionary, first_body: CharacterBody3D, second_body: CharacterBody3D) -> void:
	first_data["target"] = first_body.global_position
	second_data["target"] = second_body.global_position
	first_data["wait"] = maxf(float(first_data.get("wait", 0.0)), 4.0)
	second_data["wait"] = maxf(float(second_data.get("wait", 0.0)), 4.0)
	first_data["social_meetup_active"] = false
	second_data["social_meetup_active"] = false
	first_body.set_meta("social_interaction", "greeting_or_conversation")
	second_body.set_meta("social_interaction", "greeting_or_conversation")
	first_body.look_at(Vector3(second_body.global_position.x, first_body.global_position.y, second_body.global_position.z), Vector3.UP)
	second_body.look_at(Vector3(first_body.global_position.x, second_body.global_position.y, first_body.global_position.z), Vector3.UP)
	_set_actor_animation(first_data, "conversation")
	_set_actor_animation(second_data, "conversation")
	social_relationships[pair_key] = clampf(float(social_relationships.get(pair_key, 0.0)) + 0.08, -1.0, 1.0)
	social_pair_cooldowns[pair_key] = 75.0
	social_meetup_count += 1


func get_social_audit() -> Dictionary:
	return {
		"tracked_relationships": social_relationships.size(),
		"completed_meetups": social_meetup_count,
		"active_autonomous_actors": actors.size(),
		"social_pair_cooldowns": social_pair_cooldowns.duplicate(true)
	}


func get_city_life_audit() -> Dictionary:
	var activity_counts: Dictionary = {}
	var commute_counts: Dictionary = {}
	var moving_actors := 0
	for data_variant in actors.values():
		var data: Dictionary = data_variant
		var body := data.get("body") as CharacterBody3D
		var activity := String(data.get("activity", "unknown"))
		activity_counts[activity] = int(activity_counts.get(activity, 0)) + 1
		if is_instance_valid(body):
			var commute_state := String(body.get_meta("life_commute_state", "unassigned"))
			commute_counts[commute_state] = int(commute_counts.get(commute_state, 0)) + 1
			if Vector2(body.velocity.x, body.velocity.z).length() > 0.2:
				moving_actors += 1
	return {"autonomous_actors": actors.size(), "activity_counts": activity_counts, "commute_states": commute_counts, "moving_actors": moving_actors, "social_meetups": social_meetup_count, "tracked_relationships": social_relationships.size()}


func get_social_relationship(first_index: int, second_index: int) -> float:
	var pair_key := "%d:%d" % [mini(first_index, second_index), maxi(first_index, second_index)]
	return float(social_relationships.get(pair_key, 0.0))


func _get_world_hour() -> float:
	var parent := get_parent()
	if parent != null:
		var day_fraction := float(parent.get("time_of_day"))
		return fposmod(day_fraction, 1.0) * 24.0
	return 12.0


func _get_schedule_slot(hour: float) -> int:
	if hour >= 5.0 and hour < 7.0:
		return 0 # Dawn exercise and neighbourhood routine.
	if hour >= 7.0 and hour < 9.0:
		return 1 # Morning commute to work or errands.
	if hour >= 9.0 and hour < 17.0:
		return 2 # Work and daytime errands.
	if hour >= 17.0 and hour < 20.0:
		return 3 # Social visits and community time.
	if hour >= 20.0 and hour < 23.0:
		return 4 # Evening leisure before heading home.
	return 5 # Night rest at home.


func _get_schedule_target(index: int, slot: int) -> Vector3:
	var offset: Vector3 = ROUTE_OFFSETS[index][slot]
	var target: Vector3 = homes[index] + offset
	target.y = 1.0
	return target


func _get_schedule_activity(slot: int) -> String:
	return SCHEDULE_ACTIVITY_NAMES[clampi(slot, 0, SCHEDULE_ACTIVITY_NAMES.size() - 1)]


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


func get_active_index() -> int:
	return active_index


func is_actor_autonomous(index: int) -> bool:
	return actors.has(index)


func get_actor_state(index: int) -> String:
	if not actors.has(index):
		return "player_controlled" if index == active_index else "inactive"
	var data: Dictionary = actors[index]
	if String(data.get("activity", "")) == "evading_player":
		return "evading_player"
	if float(data.get("wait", 0.0)) > 0.0:
		return "idle"
	return "walking"


func get_actor_activity(index: int) -> String:
	if not actors.has(index):
		return "player_controlled" if index == active_index else "inactive"
	return String(actors[index].get("activity", "unassigned"))
