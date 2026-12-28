extends Node
## Drives available facial blend shapes without assuming a particular imported rig.
## It never fabricates bones: meshes without authored morph targets are reported as unsupported.
var actors: Array[Dictionary] = []
var elapsed := 0.0
var scan_timer := 0.0
var audit := {"actors": 0, "facial_meshes": 0, "blink_shapes": 0, "mouth_shapes": 0, "expression_shapes": 0}


func _ready() -> void:
	_scan_actors()


func _process(delta: float) -> void:
	elapsed += delta
	scan_timer += delta
	if scan_timer >= 3.0:
		scan_timer = 0.0
		_scan_actors()
	for actor in actors:
		var node_reference: Variant = actor.get("node")
		if not is_instance_valid(node_reference):
			continue
		var meshes: Array = actor.get("meshes", [])
		var phase := float(actor.get("phase", 0.0))
		var speaking := bool(actor.get("speaking", false))
		var blink := 1.0 if fposmod(elapsed + phase, 4.7) < 0.13 else 0.0
		var jaw_open := (sin(elapsed * 12.0 + phase) * 0.5 + 0.5) * 0.24 if speaking else 0.0
		var automatic_visemes := ["viseme_a", "viseme_e", "viseme_o", "viseme_m"]
		var active_viseme := String(actor.get("viseme", ""))
		if speaking and active_viseme.is_empty():
			active_viseme = automatic_visemes[int(fposmod(floor((elapsed + phase) * 3.2), automatic_visemes.size()))]
		var active_viseme_weight := float(actor.get("viseme_weight", 0.82)) if speaking else 0.0
		for rig_entry in actor.get("skeletons", []):
			var skeleton_reference: Variant = rig_entry.get("skeleton")
			if not is_instance_valid(skeleton_reference):
				continue
			var skeleton := skeleton_reference as Skeleton3D
			var jaw_index: int = int(rig_entry.get("jaw", -1))
			if jaw_index >= 0:
				skeleton.set_bone_pose_rotation(jaw_index, Quaternion(Vector3.RIGHT, jaw_open))
			for lid_index in rig_entry.get("lids", []):
				if int(lid_index) >= 0:
					skeleton.set_bone_pose_rotation(int(lid_index), Quaternion(Vector3.RIGHT, blink * 0.62))
		for entry in meshes:
			var mesh_reference: Variant = entry.get("mesh")
			if not is_instance_valid(mesh_reference):
				continue
			var mesh_node := mesh_reference as MeshInstance3D
			var blink_index: int = int(entry.get("blink", -1))
			if blink_index >= 0:
				mesh_node.set_blend_shape_value(blink_index, blink)
			var mouth_index: int = int(entry.get("mouth", -1))
			if mouth_index >= 0:
				mesh_node.set_blend_shape_value(mouth_index, jaw_open)
			var smile_index: int = int(entry.get("smile", -1))
			if smile_index >= 0:
				var emotion := String(actor.get("emotion", "neutral"))
				var smile_weight := 0.42 if emotion == "happy" else (0.18 if emotion == "reassuring" else 0.0)
				mesh_node.set_blend_shape_value(smile_index, smile_weight)
			var visemes: Dictionary = entry.get("visemes", {})
			for viseme_name in visemes:
				var viseme_index := int(visemes[viseme_name])
				var weight := active_viseme_weight if speaking and String(viseme_name).to_lower() == active_viseme else 0.0
				mesh_node.set_blend_shape_value(viseme_index, weight)


func set_speaking(actor_node: Node3D, speaking: bool) -> void:
	for actor in actors:
		var rig_owner_reference: Variant = actor.get("node")
		if not is_instance_valid(rig_owner_reference) or not is_instance_valid(actor_node):
			continue
		var rig_owner := rig_owner_reference as Node3D
		if rig_owner == actor_node or actor_node.is_ancestor_of(rig_owner) or rig_owner.is_ancestor_of(actor_node):
			actor["speaking"] = speaking


func set_emotion(actor_node: Node3D, emotion: String) -> bool:
	var allowed := ["neutral", "happy", "reassuring"]
	if not allowed.has(emotion):
		return false
	for actor in actors:
		var rig_owner := actor.get("node") as Node3D
		if not is_instance_valid(rig_owner) or not is_instance_valid(actor_node):
			continue
		if rig_owner == actor_node or actor_node.is_ancestor_of(rig_owner) or rig_owner.is_ancestor_of(actor_node):
			actor["emotion"] = emotion
			return true
	return false


func _scan_actors() -> void:
	var next: Array[Dictionary] = []
	var root := get_parent()
	if root == null:
		return
	var counts := {"actors": 0, "facial_meshes": 0, "blink_shapes": 0, "mouth_shapes": 0, "expression_shapes": 0, "viseme_shapes": 0, "facial_rigs": 0, "jaw_bones": 0, "blink_bones": 0}
	for candidate in root.find_children("*", "Node3D", true, false):
		var actor_node := candidate as Node3D
		var actor_name := actor_node.name.to_lower()
		var has_nested_production_model := false
		for nested_model in actor_node.find_children("*", "Node3D", true, false):
			if nested_model.has_meta("production_character_glb"):
				has_nested_production_model = true
				break
		if has_nested_production_model and not actor_node.has_meta("production_character_glb"):
			continue
		if not (actor_name.contains("character") or actor_name.contains("player") or actor_name.contains("protagonist") or actor_name.contains("npc") or actor_name.contains("marcus") or actor_name.contains("felix") or actor_name.contains("damian") or actor_node.has_meta("protagonist_life_actor") or actor_node.has_meta("production_character_glb")):
			continue
		var mesh_entries: Array[Dictionary] = []
		for mesh_candidate in actor_node.find_children("*", "MeshInstance3D", true, false):
			var mesh_node := mesh_candidate as MeshInstance3D
			if mesh_node.mesh == null or not (mesh_node.mesh is ArrayMesh):
				continue
			var blend_mesh := mesh_node.mesh as ArrayMesh
			if blend_mesh.get_blend_shape_count() <= 0:
				continue
			var mesh_entry: Dictionary = {"mesh": mesh_node, "blink": -1, "mouth": -1, "smile": -1, "visemes": {}}
			for shape_index in range(blend_mesh.get_blend_shape_count()):
				var shape_name := String(blend_mesh.get_blend_shape_name(shape_index)).to_lower()
				if shape_name.contains("blink") or shape_name.contains("eye_close"):
					mesh_entry["blink"] = shape_index
					counts["blink_shapes"] += 1
				elif shape_name.begins_with("viseme_"):
					var viseme_map: Dictionary = mesh_entry["visemes"]
					viseme_map[shape_name] = shape_index
					mesh_entry["visemes"] = viseme_map
					counts["viseme_shapes"] += 1
				elif shape_name.contains("mouth") or shape_name.contains("jaw"):
					mesh_entry["mouth"] = shape_index
					counts["mouth_shapes"] += 1
				elif shape_name.contains("smile") or shape_name.contains("happy"):
					mesh_entry["smile"] = shape_index
					counts["expression_shapes"] += 1
				else:
					counts["expression_shapes"] += 1
			mesh_entries.append(mesh_entry)
			counts["facial_meshes"] += 1
		var skeleton_entries: Array[Dictionary] = []
		for skeleton_candidate in actor_node.find_children("*", "Skeleton3D", true, false):
			var skeleton := skeleton_candidate as Skeleton3D
			var jaw_index := skeleton.find_bone("jaw")
			var lids: Array[int] = [skeleton.find_bone("lid.L"), skeleton.find_bone("lid.R")]
			if jaw_index >= 0 or lids[0] >= 0 or lids[1] >= 0:
				skeleton_entries.append({"skeleton": skeleton, "jaw": jaw_index, "lids": lids})
				counts["facial_rigs"] += 1
				if jaw_index >= 0:
					counts["jaw_bones"] += 1
				counts["blink_bones"] += int(lids[0] >= 0) + int(lids[1] >= 0)
		next.append({"node": actor_node, "meshes": mesh_entries, "skeletons": skeleton_entries, "phase": float(abs(actor_node.get_instance_id()) % 997) * 0.013, "speaking": false, "emotion": "neutral", "viseme": "", "viseme_weight": 0.82})
		counts["actors"] += 1
	actors = next
	audit = counts



func set_viseme(actor_node: Node3D, viseme_name: String, weight: float = 0.82) -> bool:
	var normalized := viseme_name.to_lower()
	if not ["viseme_a", "viseme_e", "viseme_o", "viseme_m"].has(normalized):
		return false
	for actor in actors:
		var rig_owner := actor.get("node") as Node3D
		if not is_instance_valid(rig_owner) or not is_instance_valid(actor_node):
			continue
		if rig_owner == actor_node or actor_node.is_ancestor_of(rig_owner) or rig_owner.is_ancestor_of(actor_node):
			actor["viseme"] = normalized
			actor["viseme_weight"] = clampf(weight, 0.0, 1.0)
			return true
	return false


func get_audit() -> Dictionary:
	return audit.duplicate(true)
