extends RefCounted
class_name WorldSystemsAudit

## Read-only coverage audit for the complete Story Roam runtime tree.
## This intentionally observes existing gameplay and presentation systems;
## it never changes physics, AI, player progress, or scene ownership.

static func inspect_world(root: Node) -> Dictionary:
	var report := {
		"nodes": 0,
		"node3d": 0,
		"meshes": 0,
		"multimeshes": 0,
		"static_bodies": 0,
		"character_bodies": 0,
		"animatable_bodies": 0,
		"rigid_bodies": 0,
		"areas": 0,
		"collision_shapes": 0,
		"lights": 0,
		"particles": 0,
		"audio_players": 0,
		"cameras": 0,
		"animation_players": 0,
		"ui_controls": 0,
		"systems": {}
	}
	if root == null:
		return report

	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		report["nodes"] += 1
		if node is Node3D:
			report["node3d"] += 1
		if node is MeshInstance3D:
			report["meshes"] += 1
		if node is MultiMeshInstance3D:
			report["multimeshes"] += 1
		if node is StaticBody3D:
			report["static_bodies"] += 1
		if node is CharacterBody3D:
			report["character_bodies"] += 1
		if node is AnimatableBody3D:
			report["animatable_bodies"] += 1
		if node is RigidBody3D:
			report["rigid_bodies"] += 1
		if node is Area3D:
			report["areas"] += 1
		if node is CollisionShape3D:
			report["collision_shapes"] += 1
		if node is Light3D:
			report["lights"] += 1
		if node is GPUParticles3D or node is CPUParticles3D:
			report["particles"] += 1
		if node is AudioStreamPlayer or node is AudioStreamPlayer3D or node is AudioStreamPlayer2D:
			report["audio_players"] += 1
		if node is Camera3D:
			report["cameras"] += 1
		if node is AnimationPlayer:
			report["animation_players"] += 1
		if node is Control:
			report["ui_controls"] += 1
		for child in node.get_children():
			stack.append(child)

	var systems := {}
	for property_name in ["player", "car", "camera", "weather_controller", "police_pursuit_system", "emergency_response_system", "main_menu_panel", "pause_menu_panel"]:
		var value: Variant = root.get(property_name)
		systems[property_name] = value is Node and is_instance_valid(value)
	report["systems"] = systems
	return report


static func inspect_world_asset_catalog() -> Dictionary:
	var report := {"files": 0, "loadable": 0, "missing": [], "failed": []}
	var directory := DirAccess.open("res://Assets/WorldKit")
	if directory == null:
		report["missing"].append("Assets/WorldKit")
		return report
	for file_name in directory.get_files():
		if not file_name.to_lower().ends_with(".glb"):
			continue
		report["files"] += 1
		var resource_path := "res://Assets/WorldKit/" + file_name
		var packed := load(resource_path) as PackedScene
		if packed == null:
			report["failed"].append(file_name)
		else:
			report["loadable"] += 1
	return report
