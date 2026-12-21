extends Node3D
## First authored roadside encounter slice: a stranded motorist asks for help.
## The encounter is deliberately small and deterministic so it can be regression-tested.

var player: Node3D
var encounter_root: Node3D
var stranded_npc: Node3D
var vehicle_root: Node3D
var resolved := false
var helped := false
var reward := 120
var encounter_position := Vector3(22.0, 0.0, -18.0)


func configure(target: Node3D) -> void:
	player = target
	_build_encounter()


func _build_encounter() -> void:
	encounter_root = Node3D.new()
	encounter_root.name = "Roadside_Stranded_Motorist_Encounter"
	encounter_root.position = encounter_position
	add_child(encounter_root)

	vehicle_root = Node3D.new()
	vehicle_root.name = "Disabled_Car"
	vehicle_root.position = Vector3(2.6, 0.0, 0.0)
	encounter_root.add_child(vehicle_root)
	var body := MeshInstance3D.new()
	var body_mesh := BoxMesh.new()
	body_mesh.size = Vector3(2.0, 0.62, 3.8)
	body.mesh = body_mesh
	body.position.y = 0.78
	var body_material := StandardMaterial3D.new()
	body_material.albedo_color = Color(0.18, 0.24, 0.29)
	body_material.metallic = 0.48
	body_material.roughness = 0.38
	body.material_override = body_material
	vehicle_root.add_child(body)
	var cabin := MeshInstance3D.new()
	var cabin_mesh := BoxMesh.new()
	cabin_mesh.size = Vector3(1.72, 0.56, 1.8)
	cabin.mesh = cabin_mesh
	cabin.position = Vector3(0.0, 1.34, -0.12)
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.045, 0.095, 0.13, 0.82)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cabin.material_override = glass
	vehicle_root.add_child(cabin)
	for side in [-1.0, 1.0]:
		for axle in [-1.15, 1.15]:
			var wheel := MeshInstance3D.new()
			var wheel_mesh := CylinderMesh.new()
			wheel_mesh.top_radius = 0.34
			wheel_mesh.bottom_radius = 0.34
			wheel_mesh.height = 0.2
			wheel.mesh = wheel_mesh
			wheel.position = Vector3(side * 1.02, 0.38, axle)
			wheel.rotation.z = PI * 0.5
			var rubber := StandardMaterial3D.new()
			rubber.albedo_color = Color(0.025, 0.03, 0.035)
			wheel.material_override = rubber
			vehicle_root.add_child(wheel)

	stranded_npc = Node3D.new()
	stranded_npc.name = "Stranded_Motorist"
	stranded_npc.position = Vector3(-0.8, 0.0, 1.6)
	encounter_root.add_child(stranded_npc)
	var torso := MeshInstance3D.new()
	var torso_mesh := CapsuleMesh.new()
	torso_mesh.radius = 0.28
	torso_mesh.height = 1.05
	torso.mesh = torso_mesh
	torso.position.y = 1.0
	var shirt := StandardMaterial3D.new()
	shirt.albedo_color = Color(0.68, 0.32, 0.12)
	torso.material_override = shirt
	stranded_npc.add_child(torso)
	var head := MeshInstance3D.new()
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.22
	head_mesh.height = 0.44
	head.mesh = head_mesh
	head.position.y = 1.72
	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color(0.48, 0.29, 0.19)
	head.material_override = skin
	stranded_npc.add_child(head)
	var marker := MeshInstance3D.new()
	var marker_mesh := SphereMesh.new()
	marker_mesh.radius = 0.22
	marker_mesh.height = 0.44
	marker.mesh = marker_mesh
	marker.position = Vector3(-0.8, 2.25, 1.6)
	var marker_material := StandardMaterial3D.new()
	marker_material.albedo_color = Color(1.0, 0.68, 0.12)
	marker_material.emission_enabled = true
	marker_material.emission = Color(1.0, 0.34, 0.04)
	marker_material.emission_energy_multiplier = 1.2
	marker.material_override = marker_material
	encounter_root.add_child(marker)


func get_distance_to_player() -> float:
	if not is_instance_valid(player):
		return INF
	return player.global_position.distance_to(encounter_root.global_position)


func can_interact(max_distance: float = 5.0) -> bool:
	return not resolved and is_instance_valid(encounter_root) and get_distance_to_player() <= max_distance


func interact(choice: String = "help") -> Dictionary:
	if resolved:
		return {"success": false, "message": "This roadside incident has already been resolved.", "reward": 0}
	resolved = true
	helped = choice == "help"
	if is_instance_valid(stranded_npc):
		stranded_npc.visible = false
	if is_instance_valid(vehicle_root):
		vehicle_root.set_meta("encounter_resolved", true)
	if helped:
		return {"success": true, "message": "MOTORIST RESCUED • The driver thanks you for stopping. +$%d" % reward, "reward": reward}
	return {"success": true, "message": "MOTORIST LEFT BEHIND • You chose not to intervene.", "reward": 0}


func is_resolved() -> bool:
	return resolved
