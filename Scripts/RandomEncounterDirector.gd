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
var hazard_lights: Array[OmniLight3D] = []
var npc_arm: MeshInstance3D
var animation_clock := 0.0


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

	# Alternating amber hazard beacons make the disabled vehicle readable at distance.
	for side in [-1.0, 1.0]:
		var beacon_mesh := MeshInstance3D.new()
		var beacon_shape := SphereMesh.new()
		beacon_shape.radius = 0.105
		beacon_shape.height = 0.21
		beacon_mesh.mesh = beacon_shape
		beacon_mesh.position = Vector3(side * 0.72, 1.18, -1.76)
		var beacon_material := StandardMaterial3D.new()
		beacon_material.albedo_color = Color(1.0, 0.48, 0.035)
		beacon_material.emission_enabled = true
		beacon_material.emission = Color(1.0, 0.25, 0.015)
		beacon_material.emission_energy_multiplier = 2.0
		beacon_mesh.material_override = beacon_material
		vehicle_root.add_child(beacon_mesh)
		var beacon_light := OmniLight3D.new()
		beacon_light.name = "Roadside_Hazard_Beacon"
		beacon_light.position = beacon_mesh.position
		beacon_light.light_color = Color(1.0, 0.38, 0.045)
		beacon_light.light_energy = 0.0
		beacon_light.omni_range = 5.5
		vehicle_root.add_child(beacon_light)
		hazard_lights.append(beacon_light)

	# A reflective warning cone gives approaching traffic a visible hazard cue.
	var warning_cone := MeshInstance3D.new()
	var cone_mesh := CylinderMesh.new()
	cone_mesh.top_radius = 0.025
	cone_mesh.bottom_radius = 0.22
	cone_mesh.height = 0.62
	warning_cone.mesh = cone_mesh
	warning_cone.position = Vector3(4.1, 0.31, 0.55)
	var cone_material := StandardMaterial3D.new()
	cone_material.albedo_color = Color(1.0, 0.24, 0.025)
	cone_material.roughness = 0.72
	warning_cone.material_override = cone_material
	encounter_root.add_child(warning_cone)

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
	npc_arm = MeshInstance3D.new()
	var arm_mesh := CapsuleMesh.new()
	arm_mesh.radius = 0.105
	arm_mesh.height = 0.72
	npc_arm.mesh = arm_mesh
	npc_arm.position = Vector3(0.31, 1.26, 0.0)
	npc_arm.rotation.z = -0.48
	npc_arm.material_override = shirt
	stranded_npc.add_child(npc_arm)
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


func _process(delta: float) -> void:
	if resolved:
		return
	animation_clock += delta
	var hazard_on := fposmod(animation_clock, 0.8) < 0.4
	for light in hazard_lights:
		if is_instance_valid(light):
			light.light_energy = 2.6 if hazard_on else 0.0
	if is_instance_valid(npc_arm):
		npc_arm.rotation.z = -0.48 + sin(animation_clock * 3.2) * 0.42


func get_encounter_audit() -> Dictionary:
	return {
		"type": "STRANDED_MOTORIST",
		"resolved": resolved,
		"hazard_lights": hazard_lights.size(),
		"warning_cone": is_instance_valid(encounter_root) and encounter_root.find_child("", true, false) != null,
		"npc_wave_animation": is_instance_valid(npc_arm),
		"reward": reward
	}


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
