extends Node3D
## Low-cost, scene-wide ambient animation pass for the Dhaka Velocity world.
## It animates visual children only; physics bodies and gameplay transforms remain owned
## by their systems. Newly spawned props are discovered periodically.

var _clock := 0.0
var _scan_clock := 0.0
var _animated: Array[Dictionary] = []
var _animated_count := 0
var _scan_interval := 2.0

func _ready() -> void:
	name = "World_Ambient_Animation_Director"
	_scan_world()

func _process(delta: float) -> void:
	_clock += delta
	_scan_clock += delta
	if _scan_clock >= _scan_interval:
		_scan_clock = 0.0
		_scan_world()
	for entry in _animated:
		var node_ref: Variant = entry.get("node")
		if not is_instance_valid(node_ref):
			continue
		var node := node_ref as Node3D
		if node == null:
			continue
		# Keep the authored baseline across rescans to prevent transform drift.
		var base_position: Vector3 = node.get_meta("dv_ambient_base_position", entry.get("position", Vector3.ZERO))
		var base_rotation: Vector3 = node.get_meta("dv_ambient_base_rotation", entry.get("rotation", Vector3.ZERO))
		var phase: float = float(entry.get("phase", 0.0))
		var kind: String = str(entry.get("kind", ""))
		var wave := sin(_clock * float(entry.get("speed", 1.0)) + phase)
		match kind:
			"foliage":
				node.rotation = base_rotation + Vector3(wave * 0.018, 0.0, cos(_clock * 0.72 + phase) * 0.026)
			"flag":
				node.rotation = base_rotation + Vector3(0.0, wave * 0.055, sin(_clock * 2.1 + phase) * 0.10)
			"bob":
				node.position = base_position + Vector3(0.0, 0.10 * wave, 0.0)
			"water":
				node.position = base_position + Vector3(0.0, 0.025 * wave, 0.0)
			"spin":
				node.rotation = base_rotation + Vector3(0.0, _clock * float(entry.get("speed", 1.0)), 0.0)
			"sign":
				node.rotation = base_rotation + Vector3(0.0, sin(_clock * 0.45 + phase) * 0.012, 0.0)
			"emissive":
				var mesh := node as MeshInstance3D
				var material := mesh.material_override as StandardMaterial3D
				if material != null:
					material.emission_energy_multiplier = float(entry.get("base_energy", 0.8)) * (0.88 + 0.12 * wave)

func _scan_world() -> void:
	_animated.clear()
	var candidates := get_parent().find_children("*", "Node3D", true, false)
	for candidate in candidates:
		if candidate == self:
			continue
		var node := candidate as Node3D
		if not is_instance_valid(node) or node.is_queued_for_deletion():
			continue
		var label := node.name.to_lower()
		var kind := ""
		var speed := 1.0
		if _contains_any(label, ["leaf", "foliage", "tree_canopy", "palm_frond", "bush"]):
			kind = "foliage"
			speed = 0.72
		elif _contains_any(label, ["flag", "banner", "pennant"]):
			kind = "flag"
			speed = 1.35
		elif _contains_any(label, ["river_water_surface", "open_water_sea_surface", "mainland_meandering_river", "mainland_wetland_pool"]):
			kind = "water"
			speed = 0.9
		elif _contains_any(label, ["collectible", "pickup", "mission_marker", "side_job_marker", "race_marker", "checkpoint_marker"]):
			kind = "bob"
			speed = 1.4
		elif _contains_any(label, ["wind_turbine", "windmill", "propeller", "rotor_blade"]):
			kind = "spin"
			speed = 1.8
		elif _contains_any(label, ["hanging_sign", "shop_sign", "street_sign", "wayfinding_sign"]):
			kind = "sign"
			speed = 0.65
		elif node is MeshInstance3D and _contains_any(label, ["lamp_glow", "neon", "beacon_glow", "light_emitter", "emissive_lamp", "nightstreetlamp"]):
			kind = "emissive"
		if kind == "":
			continue
		# Preserve original transforms when dynamically spawned props are rescanned.
		if not node.has_meta("dv_ambient_base_position"):
			node.set_meta("dv_ambient_base_position", node.position)
		if not node.has_meta("dv_ambient_base_rotation"):
			node.set_meta("dv_ambient_base_rotation", node.rotation)
		var base_energy := 0.8
		if kind == "emissive":
			var emissive_mesh := node as MeshInstance3D
			var private_material: StandardMaterial3D = null
			if node.has_meta("dv_ambient_private_material"):
				private_material = node.get_meta("dv_ambient_private_material") as StandardMaterial3D
			if private_material == null:
				var source_material := emissive_mesh.material_override as StandardMaterial3D
				if source_material == null and emissive_mesh.mesh != null and emissive_mesh.mesh.get_surface_count() > 0:
					source_material = emissive_mesh.get_active_material(0) as StandardMaterial3D
				if source_material != null:
					# Isolate this pulse from other meshes sharing the authored material.
					private_material = source_material.duplicate(true) as StandardMaterial3D
					emissive_mesh.material_override = private_material
					node.set_meta("dv_ambient_private_material", private_material)
			if private_material != null:
				base_energy = private_material.emission_energy_multiplier
		node.set_meta("dv_ambient_animation", true)
		_animated.append({
			"node": node,
			"kind": kind,
			"position": node.get_meta("dv_ambient_base_position"),
			"rotation": node.get_meta("dv_ambient_base_rotation"),
			"phase": float(abs(hash(str(node.get_instance_id()))) % 628) / 100.0,
			"speed": speed,
			"base_energy": base_energy
		})
	_animated_count = _animated.size()

func _contains_any(value: String, terms: Array) -> bool:
	for term in terms:
		if value.contains(str(term)):
			return true
	return false

func get_animation_audit() -> Dictionary:
	var counts := {"foliage": 0, "flag": 0, "bob": 0, "water": 0, "spin": 0, "sign": 0, "emissive": 0}
	var alive := 0
	for entry in _animated:
		var node: Node3D = entry.get("node")
		if is_instance_valid(node):
			alive += 1
			var kind := str(entry.get("kind", ""))
			counts[kind] = int(counts.get(kind, 0)) + 1
	return {"animated_visual_nodes": alive, "by_type": counts, "scan_interval": _scan_interval}
