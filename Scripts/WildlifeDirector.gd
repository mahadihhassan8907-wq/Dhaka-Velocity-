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


func configure(target: Node3D, quality: int = 1) -> void:
	follow_target = target
	quality_level = clampi(quality, 0, 2)
	_spawn_flocks()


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


func _spawn_flocks() -> void:
	if not birds.is_empty():
		return
	var birds_per_species: int = [2, 3, 5][quality_level]
	for species_index in range(SPECIES.size()):
		for bird_index in range(birds_per_species):
			var bird := _build_bird(SPECIES[species_index], species_index, bird_index)
			add_child(bird["root"])
			birds.append(bird)


func _build_bird(species: Dictionary, species_index: int, bird_index: int) -> Dictionary:
	var root := Node3D.new()
	root.name = "%s_Ambient_%02d" % [String(species["name"]), bird_index]
	var bird_scale := float(species["scale"])
	root.scale = Vector3.ONE * bird_scale
	var body_material := StandardMaterial3D.new()
	body_material.albedo_color = species["body"]
	body_material.roughness = 0.82
	var wing_material := StandardMaterial3D.new()
	wing_material.albedo_color = species["wing"]
	wing_material.roughness = 0.9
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
	var left_wing := _build_wing(wing_material, -1.0)
	var right_wing := _build_wing(wing_material, 1.0)
	root.add_child(left_wing)
	root.add_child(right_wing)
	var tail := MeshInstance3D.new()
	var tail_mesh := BoxMesh.new()
	tail_mesh.size = Vector3(0.17, 0.035, 0.25)
	tail.mesh = tail_mesh
	tail.material_override = wing_material
	tail.position = Vector3(0.0, -0.015, 0.205)
	root.add_child(tail)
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


func _clear_birds() -> void:
	for bird in birds:
		var root := bird.get("root") as Node3D
		if is_instance_valid(root):
			root.queue_free()
	birds.clear()


func get_bird_count() -> int:
	return birds.size()


func get_species_count() -> int:
	return SPECIES.size()


func get_species_names() -> Array[String]:
	var names: Array[String] = []
	for species in SPECIES:
		names.append(String(species["name"]))
	return names


func set_enabled(value: bool) -> void:
	enabled = value
