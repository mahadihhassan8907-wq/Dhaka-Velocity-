extends Node3D
## Lightweight ambient bird life for the Dhaka open world.
## Procedural low-poly meshes are a temporary authored-in-code fallback until
## bespoke rigged wildlife GLBs and animation clips are added to WorldKit.

const SPECIES: Array[Dictionary] = [
	{"name":"Crow","body":Color(0.075,0.09,0.105),"wing":Color(0.045,0.055,0.07),"scale":1.0,"altitude":15.0},
	{"name":"Kite","body":Color(0.42,0.30,0.20),"wing":Color(0.22,0.16,0.12),"scale":1.18,"altitude":22.0},
	{"name":"Egret","body":Color(0.88,0.89,0.84),"wing":Color(0.72,0.76,0.73),"scale":1.12,"altitude":11.0},
	{"name":"Kingfisher","body":Color(0.035,0.31,0.39),"wing":Color(0.025,0.16,0.27),"scale":0.88,"altitude":7.0}
]

var follow_target: Node3D
var birds: Array[Dictionary] = []
var elapsed := 0.0
var quality_level := 1
var enabled := true
var aquatic_habitat: Node3D
var fish_school: Array[Dictionary] = []
var aquatic_rng := RandomNumberGenerator.new()
var ground_habitat: Node3D
var ground_animals: Array[Dictionary] = []
var ground_rng := RandomNumberGenerator.new()


func configure(target: Node3D, quality: int = 1) -> void:
	follow_target = target
	quality_level = clampi(quality, 0, 2)
	_spawn_flocks()
	_initialize_aquatic_habitat()
	_initialize_ground_habitat()


func set_follow_target(target: Node3D) -> void:
	if is_instance_valid(target):
		follow_target = target


func set_quality(quality: int) -> void:
	var next_quality := clampi(quality, 0, 2)
	if next_quality == quality_level:
		return
	quality_level = next_quality
	_clear_birds()
	_spawn_flocks()
	_clear_fish()
	_spawn_fish_school()
	_clear_ground_animals()
	_spawn_ground_animals()


func _spawn_flocks() -> void:
	if not birds.is_empty():
		return
	var birds_per_species: int = [4, 6, 10][quality_level]
	for species_index in range(SPECIES.size()):
		for bird_index in range(birds_per_species):
			var bird := _build_bird(SPECIES[species_index], species_index, bird_index)
			add_child(bird["root"])
			birds.append(bird)


func _build_bird(species: Dictionary, species_index: int, bird_index: int) -> Dictionary:
	var root := Node3D.new()
	root.name = "%s_Ambient_%02d" % [String(species["name"]), bird_index]
	root.scale = Vector3.ONE * float(species["scale"])
	var asset_names: Array[String] = ["Wildlife_Crow", "Wildlife_Kite", "Wildlife_Egret", "Wildlife_Kingfisher"]
	var asset_path := "res://Assets/WorldKit/%s.glb" % asset_names[species_index]
	var authored_scene := load(asset_path) as PackedScene if ResourceLoader.exists(asset_path) else null
	var left_wing: Node3D
	var right_wing: Node3D
	if authored_scene != null:
		var authored_model := authored_scene.instantiate() as Node3D
		if authored_model != null:
			root.add_child(authored_model)
			root.set_meta("prototype_hero_asset", asset_names[species_index])
			var authored_wings: Array[Node3D] = []
			for candidate in authored_model.find_children("*", "MeshInstance3D", true, false):
				if String(candidate.name).contains("Wing") and not String(candidate.name).to_lower().contains("feather"):
					authored_wings.append(candidate as Node3D)
			if authored_wings.size() >= 2:
				left_wing = authored_wings[0]
				right_wing = authored_wings[1]
	if left_wing == null or right_wing == null:
		var body_material := StandardMaterial3D.new()
		body_material.albedo_color = species["body"]
		body_material.roughness = 0.82
		var wing_material := StandardMaterial3D.new()
		wing_material.albedo_color = species["wing"]
		wing_material.roughness = 0.9
		if authored_scene == null:
			var body := MeshInstance3D.new()
			var body_mesh := SphereMesh.new()
			body_mesh.radius = 0.16
			body_mesh.height = 0.34
			body.mesh = body_mesh
			body.material_override = body_material
			body.scale = Vector3(0.8, 0.72, 1.35)
			root.add_child(body)
			var head := MeshInstance3D.new()
			var head_mesh := SphereMesh.new()
			head_mesh.radius = 0.075
			head_mesh.height = 0.15
			head.mesh = head_mesh
			head.material_override = body_material
			head.position = Vector3(0.0, 0.025, -0.205)
			root.add_child(head)
			var beak := MeshInstance3D.new()
			var beak_mesh := PrismMesh.new()
			beak_mesh.size = Vector3(0.055, 0.045, 0.13)
			beak.mesh = beak_mesh
			var beak_material := StandardMaterial3D.new()
			beak_material.albedo_color = Color(0.94, 0.43, 0.075) if species_index == 3 else (Color(0.78, 0.57, 0.22) if species_index == 2 else Color(0.12, 0.12, 0.11))
			beak.material_override = beak_material
			beak.position = Vector3(0.0, 0.005, -0.31)
			root.add_child(beak)
			var tail := MeshInstance3D.new()
			var tail_mesh := BoxMesh.new()
			tail_mesh.size = Vector3(0.17, 0.035, 0.25)
			tail.mesh = tail_mesh
			tail.material_override = wing_material
			tail.position = Vector3(0.0, -0.015, 0.205)
			root.add_child(tail)
		if left_wing == null:
			left_wing = _build_wing(wing_material, -1.0)
			root.add_child(left_wing)
		if right_wing == null:
			right_wing = _build_wing(wing_material, 1.0)
			root.add_child(right_wing)
	var seed := float(species_index * 17 + bird_index * 7)
	return {
		"root": root,
		"left_wing": left_wing,
		"right_wing": right_wing,
		"species": species_index,
		"phase": seed * 0.37,
		"orbit": seed * 0.61,
		"radius": 7.0 + float(bird_index % 3) * 3.0,
		"speed": 0.24 + float(species_index) * 0.055 + (0.12 if species_index == 3 else 0.0),
		"altitude": float(species["altitude"]) + float(bird_index % 2) * 2.5
	}

func _build_wing(material: Material, side: float) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = Vector3(side * 0.105, 0.0, 0.0)
	var wing := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.30, 0.035, 0.13)
	wing.mesh = mesh
	wing.material_override = material
	wing.position = Vector3(side * 0.15, 0.0, 0.015)
	pivot.add_child(wing)
	return pivot


func _process(delta: float) -> void:
	if not enabled or not is_instance_valid(follow_target):
		return
	elapsed += delta
	var center := follow_target.global_position
	_update_fish_school(delta)
	_update_ground_animals(delta)
	for bird in birds:
		var root := bird["root"] as Node3D
		if not is_instance_valid(root):
			continue
		var phase := elapsed * float(bird["speed"]) + float(bird["orbit"])
		var radius := float(bird["radius"])
		var drift := Vector3(cos(phase) * radius, sin(phase * 1.7) * 1.1, sin(phase) * radius)
		if int(bird["species"]) == 3:
			# Kingfishers fly lower and make shallow searching dives rather than joining the high circling flocks.
			var dive_phase := absf(sin(phase * 0.42))
			drift = Vector3(cos(phase * 1.35) * radius, sin(phase * 2.1) * 1.4 - dive_phase * 2.4, sin(phase * 1.35) * radius * 0.72)
		var target_position := center + drift + Vector3(0.0, float(bird["altitude"]), 0.0)
		root.global_position = root.global_position.lerp(target_position, minf(1.0, delta * 1.6))
		var tangent := Vector3(-sin(phase), 0.0, cos(phase)).normalized()
		root.rotation.y = lerp_angle(root.rotation.y, atan2(-tangent.x, -tangent.z), minf(1.0, delta * 2.0))
		var flap_rate := 11.5 if int(bird["species"]) == 3 else 8.5
		var flap := sin(elapsed * flap_rate + float(bird["phase"])) * 0.72
		var left := bird["left_wing"] as Node3D
		var right := bird["right_wing"] as Node3D
		left.rotation.z = flap
		right.rotation.z = -flap


func _initialize_aquatic_habitat() -> void:
	var world_root := get_parent()
	if world_root == null:
		return
	aquatic_habitat = world_root.find_child("Buriganga_River_Water", true, false) as Node3D
	aquatic_rng.seed = 6132026
	_spawn_fish_school()


func _spawn_fish_school() -> void:
	if not is_instance_valid(aquatic_habitat) or not fish_school.is_empty():
		return
	var fish_count: int = [12, 20, 32][quality_level]
	for fish_index in range(fish_count):
		var fish_root := Node3D.new()
		fish_root.name = "Buriganga_River_Fish_%02d" % fish_index
		var fish_asset_path := "res://Assets/WorldKit/Wildlife_River_Fish.glb"
		var fish_scene := load(fish_asset_path) as PackedScene if ResourceLoader.exists(fish_asset_path) else null
		var tail_pivot: Node3D
		if fish_scene != null:
			var authored_fish := fish_scene.instantiate() as Node3D
			if authored_fish != null:
				authored_fish.scale = Vector3.ONE * 0.82
				fish_root.add_child(authored_fish)
				fish_root.set_meta("prototype_hero_asset", "Wildlife_River_Fish")
				for candidate in authored_fish.find_children("*", "MeshInstance3D", true, false):
					if String(candidate.name) == "Tail fin":
						tail_pivot = candidate as Node3D
		if tail_pivot == null:
			var body := MeshInstance3D.new()
			var body_mesh := SphereMesh.new()
			body_mesh.radius = 0.19
			body_mesh.height = 0.38
			body.mesh = body_mesh
			body.scale = Vector3(0.72, 0.48, 1.65)
			var body_material := StandardMaterial3D.new()
			body_material.albedo_color = [Color(0.36, 0.52, 0.48), Color(0.68, 0.56, 0.34), Color(0.30, 0.43, 0.57)][fish_index % 3]
			body_material.roughness = 0.38
			body_material.metallic = 0.12
			body.material_override = body_material
			fish_root.add_child(body)
			var fallback_tail := Node3D.new()
			fallback_tail.name = "Tail_Fin_Pivot"
			fallback_tail.position = Vector3(0.0, 0.0, 0.25)
			var tail := MeshInstance3D.new()
			var tail_mesh := PrismMesh.new()
			tail_mesh.size = Vector3(0.22, 0.20, 0.12)
			tail.mesh = tail_mesh
			tail.material_override = body_material
			tail.position.z = 0.08
			fallback_tail.add_child(tail)
			fish_root.add_child(fallback_tail)
			tail_pivot = fallback_tail
			var dorsal := MeshInstance3D.new()
			var dorsal_mesh := PrismMesh.new()
			dorsal_mesh.size = Vector3(0.10, 0.14, 0.22)
			dorsal.mesh = dorsal_mesh
			dorsal.material_override = body_material
			dorsal.position.y = 0.10
			fish_root.add_child(dorsal)
		fish_root.position = Vector3(aquatic_rng.randf_range(-88.0, 88.0), -1.05 - aquatic_rng.randf_range(0.0, 1.2), aquatic_rng.randf_range(-66.0, 66.0))
		aquatic_habitat.add_child(fish_root)
		fish_school.append({
			"root": fish_root,
			"tail": tail_pivot,
			"phase": aquatic_rng.randf_range(0.0, TAU),
			"origin": fish_root.position,
			"radius": aquatic_rng.randf_range(2.5, 8.0),
			"speed": aquatic_rng.randf_range(0.35, 0.72)
		})


func _update_fish_school(delta: float) -> void:
	if not is_instance_valid(aquatic_habitat):
		return
	var local_player := aquatic_habitat.to_local(follow_target.global_position) if is_instance_valid(follow_target) else Vector3(9999.0, 0.0, 9999.0)
	var player_in_river := absf(local_player.x) < 110.0 and absf(local_player.z) < 90.0
	for fish in fish_school:
		var fish_root := fish.get("root") as Node3D
		var tail := fish.get("tail") as Node3D
		if not is_instance_valid(fish_root):
			continue
		var phase := elapsed * float(fish.get("speed", 0.5)) + float(fish.get("phase", 0.0))
		var origin: Vector3 = fish.get("origin", fish_root.position)
		var desired := origin + Vector3(cos(phase) * float(fish.get("radius", 4.0)), sin(phase * 1.7) * 0.12, sin(phase * 0.83) * float(fish.get("radius", 4.0)) * 0.7)
		if player_in_river:
			var away := Vector2(desired.x - local_player.x, desired.z - local_player.z)
			if away.length() < 14.0 and away.length_squared() > 0.01:
				desired.x += away.normalized().x * 9.0
				desired.z += away.normalized().y * 9.0
				desired.y -= 0.45
		desired.x = clampf(desired.x, -104.0, 104.0)
		desired.z = clampf(desired.z, -84.0, 84.0)
		fish_root.position = fish_root.position.lerp(desired, minf(1.0, delta * 1.25))
		var tangent := Vector3(-sin(phase), 0.0, cos(phase) * 0.7).normalized()
		fish_root.rotation.y = lerp_angle(fish_root.rotation.y, atan2(-tangent.x, -tangent.z), minf(1.0, delta * 2.0))
		if is_instance_valid(tail):
			tail.rotation.y = sin(elapsed * 8.0 + float(fish.get("phase", 0.0))) * 0.48


func _clear_fish() -> void:
	for fish in fish_school:
		var fish_root := fish.get("root") as Node3D
		if is_instance_valid(fish_root):
			fish_root.queue_free()
	fish_school.clear()


func get_aquatic_audit() -> Dictionary:
	return {
		"habitat_found": is_instance_valid(aquatic_habitat),
		"habitat_name": aquatic_habitat.name if is_instance_valid(aquatic_habitat) else "",
		"fish_count": fish_school.size(),
		"authored_asset_count": fish_school.filter(func(fish): return is_instance_valid(fish.get("root")) and (fish.get("root") as Node3D).has_meta("prototype_hero_asset")).size(),
		"schooling": fish_school.size() >= 5,
		"player_flee_response": true
	}


func _initialize_ground_habitat() -> void:
	var world_root := get_parent()
	if world_root == null:
		return
	ground_habitat = world_root.find_child("East_Lakeside_Park", true, false) as Node3D
	ground_rng.seed = 26122026
	_spawn_ground_animals()


func _spawn_ground_animals() -> void:
	if not is_instance_valid(ground_habitat) or not ground_animals.is_empty():
		return
	var count: int = [12, 20, 32][quality_level]
	var species := [
		{"name":"Street_Dog", "body":Color(0.48,0.31,0.19), "speed":1.45, "size":Vector3(0.52,0.38,0.82)},
		{"name":"Park_Cat", "body":Color(0.62,0.58,0.48), "speed":1.12, "size":Vector3(0.34,0.30,0.58)},
		{"name":"Monitor_Lizard", "body":Color(0.24,0.34,0.20), "speed":0.72, "size":Vector3(0.30,0.20,0.76)}
	]
	for animal_index in range(count):
		var kind: Dictionary = species[animal_index % species.size()]
		var root := Node3D.new()
		root.name = "%s_%02d" % [String(kind["name"]), animal_index]
		var asset_name := "Wildlife_Street_Dog" if animal_index % 3 == 0 else ("Wildlife_Park_Cat" if animal_index % 3 == 1 else "Wildlife_Monitor_Lizard")
		var asset_path := "res://Assets/WorldKit/" + asset_name + ".glb"
		var asset_scene := load(asset_path) as PackedScene if ResourceLoader.exists(asset_path) else null
		if asset_scene != null:
			var authored_visual := asset_scene.instantiate()
			authored_visual.name = "Authored_" + asset_name
			authored_visual.scale = Vector3.ONE * (0.92 if animal_index % 3 != 2 else 0.78)
			root.add_child(authored_visual)
			root.set_meta("prototype_hero_asset", asset_name)
		else:
			var body := MeshInstance3D.new()
			var body_mesh := SphereMesh.new()
			body_mesh.radius = 0.5
			body_mesh.height = 1.0
			body.mesh = body_mesh
			body.scale = kind["size"]
			var material := StandardMaterial3D.new()
			material.albedo_color = kind["body"]
			material.roughness = 0.88
			body.material_override = material
			root.add_child(body)
			var head := MeshInstance3D.new()
			var head_mesh := SphereMesh.new()
			head_mesh.radius = 0.22 if animal_index % 3 != 2 else 0.16
			head_mesh.height = head_mesh.radius * 2.0
			head.mesh = head_mesh
			head.position = Vector3(0.0, 0.08, -0.39)
			head.material_override = material
			root.add_child(head)
			for side in [-1.0, 1.0]:
				var ear := MeshInstance3D.new()
				var ear_mesh := BoxMesh.new()
				ear_mesh.size = Vector3(0.10, 0.20, 0.08)
				ear.mesh = ear_mesh
				ear.position = Vector3(side * 0.13, 0.23, -0.43)
				ear.material_override = material
				if animal_index % 3 == 1:
					root.add_child(ear)
			var tail := MeshInstance3D.new()
			var tail_mesh := CapsuleMesh.new()
			tail_mesh.radius = 0.055 if animal_index % 3 != 2 else 0.035
			tail_mesh.height = 0.62
			tail.mesh = tail_mesh
			tail.position = Vector3(0.0, 0.08, 0.48)
			tail.rotation.x = 1.0
			tail.material_override = material
			root.add_child(tail)
		var local_spawn := _random_ground_habitat_point()
		root.position = local_spawn
		ground_habitat.add_child(root)
		ground_animals.append({
			"root":root,
			"species":String(kind["name"]),
			"speed":float(kind["speed"]),
			"target":_random_ground_habitat_point(),
			"wait":ground_rng.randf_range(0.5, 3.0),
			"phase":ground_rng.randf_range(0.0, TAU),
			"fleeing":false,
			"activity":"foraging",
			"activity_changes":0
		})


func _activity_for_species(species_name: String) -> String:
	match species_name:
		"Street_Dog":
			return "foraging"
		"Park_Cat":
			return "grooming"
		"Monitor_Lizard":
			return "basking"
		_:
			return "roaming"


func _random_ground_habitat_point() -> Vector3:
	var point := Vector3(ground_rng.randf_range(-62.0, 62.0), 0.0, ground_rng.randf_range(-46.0, 46.0))
	# Keep animals out of the authored lakeside water feature and pavilion footprint.
	if absf(point.x - 28.0) < 31.0 and absf(point.z + 10.0) < 20.0:
		point.x = -48.0 if point.x > 0.0 else 48.0
	if absf(point.x + 34.0) < 13.0 and absf(point.z + 22.0) < 11.0:
		point.z = 42.0
	return point


func _update_ground_animals(delta: float) -> void:
	if not is_instance_valid(ground_habitat):
		return
	var player_local := ground_habitat.to_local(follow_target.global_position) if is_instance_valid(follow_target) else Vector3(9999.0, 0.0, 9999.0)
	for animal in ground_animals:
		var root := animal.get("root") as Node3D
		if not is_instance_valid(root):
			continue
		var target: Vector3 = animal.get("target", root.position)
		var away := root.position - player_local
		away.y = 0.0
		var fleeing := away.length() < 11.0 and away.length_squared() > 0.01
		animal["fleeing"] = fleeing
		if fleeing:
			target = root.position + away.normalized() * 16.0
			target.x = clampf(target.x, -64.0, 64.0)
			target.z = clampf(target.z, -48.0, 48.0)
			animal["target"] = target
			animal["wait"] = 0.0
		else:
			var wait_time := float(animal.get("wait", 0.0))
			if wait_time > 0.0:
				animal["wait"] = maxf(0.0, wait_time - delta)
			else:
				var to_target := target - root.position
				to_target.y = 0.0
				if to_target.length() < 1.4:
					var species_name := String(animal.get("species", ""))
					var activity := _activity_for_species(species_name)
					animal["activity"] = activity
					animal["activity_changes"] = int(animal.get("activity_changes", 0)) + 1
					root.set_meta("wildlife_activity", activity)
					animal["target"] = _random_ground_habitat_point()
					animal["wait"] = ground_rng.randf_range(2.0, 6.0)
				else:
					var direction := to_target.normalized()
					root.position += direction * float(animal.get("speed", 1.0)) * delta
					root.rotation.y = lerp_angle(root.rotation.y, atan2(-direction.x, -direction.z), minf(1.0, delta * 3.0))
					root.position.y = absf(sin(elapsed * 7.0 + float(animal.get("phase", 0.0)))) * 0.025
		if fleeing:
			animal["activity"] = "fleeing"
			root.set_meta("wildlife_activity", "fleeing")
			var flee_direction := (target - root.position).normalized()
			root.position += flee_direction * float(animal.get("speed", 1.0)) * 2.4 * delta
			root.rotation.y = lerp_angle(root.rotation.y, atan2(-flee_direction.x, -flee_direction.z), minf(1.0, delta * 5.0))
		else:
			var current_activity := String(animal.get("activity", "foraging"))
			if float(animal.get("wait", 0.0)) > 0.0:
				if current_activity == "fleeing":
					current_activity = "foraging"
				animal["activity"] = current_activity
				root.set_meta("wildlife_activity", current_activity)
				var activity_phase := float(animal.get("phase", 0.0)) + elapsed * 2.0
				root.rotation.x = sin(activity_phase) * (0.035 if current_activity == "basking" else 0.07)
				root.rotation.z = sin(activity_phase * 0.7) * 0.025


func _clear_ground_animals() -> void:
	for animal in ground_animals:
		var root := animal.get("root") as Node3D
		if is_instance_valid(root):
			root.queue_free()
	ground_animals.clear()


func get_ground_wildlife_audit() -> Dictionary:
	var species_names: Array[String] = []
	var fleeing_count := 0
	var active_behaviors: Array[String] = []
	var behavior_changes := 0
	for animal in ground_animals:
		var species_name := String(animal.get("species", ""))
		if not species_names.has(species_name):
			species_names.append(species_name)
		if bool(animal.get("fleeing", false)):
			fleeing_count += 1
		var behavior := String(animal.get("activity", "foraging"))
		if not active_behaviors.has(behavior):
			active_behaviors.append(behavior)
		behavior_changes += int(animal.get("activity_changes", 0))
	var authored_asset_count := 0
	for animal in ground_animals:
		var visual_root := animal.get("root") as Node3D
		if is_instance_valid(visual_root) and visual_root.has_meta("prototype_hero_asset"):
			authored_asset_count += 1
	return {"habitat_found":is_instance_valid(ground_habitat), "habitat_name":ground_habitat.name if is_instance_valid(ground_habitat) else "", "animal_count":ground_animals.size(), "species":species_names, "fleeing_count":fleeing_count, "active_behaviors":active_behaviors, "behavior_changes":behavior_changes, "authored_asset_count":authored_asset_count, "habitat_bounds":Vector2(64.0, 48.0), "quality_level":quality_level}


func _clear_birds() -> void:
	for bird in birds:
		var root := bird.get("root") as Node3D
		if is_instance_valid(root):
			root.queue_free()
	birds.clear()


func get_bird_count() -> int:
	return birds.size()


func get_bird_authored_asset_count() -> int:
	var count := 0
	for bird in birds:
		var root := bird.get("root") as Node3D
		if is_instance_valid(root) and root.has_meta("prototype_hero_asset"):
			count += 1
	return count


func get_species_count() -> int:
	return SPECIES.size()


func get_species_names() -> Array[String]:
	var names: Array[String] = []
	for species in SPECIES:
		names.append(String(species["name"]))
	return names


func set_enabled(value: bool) -> void:
	enabled = value
