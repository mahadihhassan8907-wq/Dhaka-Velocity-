extends RefCounted
class_name WorldVisualFidelity

# Runtime-wide material response pass for the complete authored world.
# It preserves source assets and gameplay colliders; only render materials are
# duplicated and tuned. This keeps quality presets reversible and Android-safe.

static func apply_world(root: Node, environment: Environment, sun: DirectionalLight3D, quality: int) -> Dictionary:
	var preset := clampi(quality, 0, 2)
	var counts := {"meshes": 0, "materials": 0, "glass": 0, "metal": 0, "organic": 0, "roads": 0}
	if root == null:
		return counts

	for candidate in root.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := candidate as MeshInstance3D
		if mesh_instance == null or mesh_instance.mesh == null:
			continue
		counts["meshes"] += 1
		var node_hint := mesh_instance.name.to_lower()

		if mesh_instance.material_override != null:
			var base_override: Material = mesh_instance.get_meta("_dv_base_override") if mesh_instance.has_meta("_dv_base_override") else mesh_instance.material_override
			if not mesh_instance.has_meta("_dv_base_override"):
				mesh_instance.set_meta("_dv_base_override", base_override)
			var tuned_override := _tune_material(base_override, node_hint, preset)
			if tuned_override != null:
				mesh_instance.material_override = tuned_override
				counts["materials"] += 1

		for surface_index in range(mesh_instance.mesh.get_surface_count()):
			var current_material := mesh_instance.get_surface_override_material(surface_index)
			if current_material == null:
				current_material = mesh_instance.mesh.surface_get_material(surface_index)
			if current_material == null:
				continue
			var meta_key := "_dv_base_surface_%d" % surface_index
			var base_material: Material = mesh_instance.get_meta(meta_key) if mesh_instance.has_meta(meta_key) else current_material
			if not mesh_instance.has_meta(meta_key):
				mesh_instance.set_meta(meta_key, base_material)
			var tuned := _tune_material(base_material, node_hint, preset)
			if tuned != null:
				mesh_instance.set_surface_override_material(surface_index, tuned)
				counts["materials"] += 1
				var hint := (node_hint + " " + base_material.resource_name.to_lower()) if base_material is Resource else node_hint
				if _contains_any(hint, ["glass", "window", "windscreen", "windshield"]):
					counts["glass"] += 1
				elif _contains_any(hint, ["chrome", "metal", "steel", "alloy", "rail", "rim"]):
					counts["metal"] += 1
				elif _contains_any(hint, ["tree", "leaf", "grass", "foliage", "plant"]):
					counts["organic"] += 1
				elif _contains_any(hint, ["road", "asphalt", "pavement"]):
					counts["roads"] += 1

	if environment != null:
		environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		environment.tonemap_exposure = [0.98, 1.0, 1.025][preset]
		environment.glow_enabled = preset >= 1
		environment.glow_intensity = [0.0, 0.24, 0.36][preset]
		environment.glow_strength = 0.42
		environment.glow_bloom = [0.0, 0.025, 0.04][preset]
		environment.adjustment_enabled = true
		environment.adjustment_contrast = [1.025, 1.05, 1.075][preset]
		environment.adjustment_saturation = [1.035, 1.075, 1.12][preset]

	if sun != null:
		sun.shadow_enabled = preset >= 1
		sun.directional_shadow_max_distance = [48.0, 82.0, 116.0][preset]
		sun.shadow_bias = 0.055
		sun.light_angular_distance = [0.5, 0.38, 0.28][preset]

	return counts


# Rain response is applied to the tuned instance materials while original imported
# materials remain untouched. Calling this repeatedly is safe and reversible.
static func apply_weather(root: Node, raining: bool) -> int:
	if root == null:
		return 0
	var changed := 0
	for candidate in root.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := candidate as MeshInstance3D
		if mesh_instance == null or mesh_instance.mesh == null:
			continue
		var node_hint := mesh_instance.name.to_lower()
		for surface_index in range(mesh_instance.mesh.get_surface_count()):
			var meta_key := "_dv_base_surface_%d" % surface_index
			if not mesh_instance.has_meta(meta_key):
				continue
			var base_material := mesh_instance.get_meta(meta_key) as StandardMaterial3D
			var tuned_material := mesh_instance.get_surface_override_material(surface_index) as StandardMaterial3D
			if base_material == null or tuned_material == null:
				continue
			var hint := node_hint + " " + base_material.resource_name.to_lower()
			var wet_factor := 1.0
			if raining and _contains_any(hint, ["road", "asphalt", "pavement"]):
				wet_factor = 0.48
			elif raining and _contains_any(hint, ["concrete", "stone", "brick"]):
				wet_factor = 0.68
			elif raining and _contains_any(hint, ["metal", "steel", "chrome", "rail"]):
				wet_factor = 0.72
			tuned_material.roughness = clampf(base_material.roughness * wet_factor, 0.12, 1.0)
			if raining and wet_factor < 1.0:
				tuned_material.metallic = maxf(tuned_material.metallic, 0.06)
			changed += 1
	return changed


static func _tune_material(source: Material, hint: String, quality: int) -> Material:
	if not source is StandardMaterial3D:
		return source
	var material := (source as StandardMaterial3D).duplicate(true) as StandardMaterial3D
	var key := hint + " " + material.resource_name.to_lower()

	if _contains_any(key, ["glass", "window", "windscreen", "windshield"]):
		material.roughness = [0.32, 0.22, 0.15][quality]
		material.metallic = [0.04, 0.08, 0.12][quality]
		material.clearcoat_enabled = true
		material.clearcoat = [0.08, 0.16, 0.24][quality]
		material.clearcoat_roughness = 0.16
	elif _contains_any(key, ["chrome", "metal", "steel", "alloy", "rim", "grille"]):
		material.roughness = [0.42, 0.30, 0.22][quality]
		material.metallic = maxf(material.metallic, [0.48, 0.66, 0.78][quality])
	elif _contains_any(key, ["road", "asphalt", "pavement", "concrete", "brick", "stone"]):
		material.roughness = [0.94, 0.88, 0.82][quality]
		material.metallic = minf(material.metallic, 0.04)
	elif _contains_any(key, ["tree", "leaf", "grass", "foliage", "plant", "bark"]):
		material.roughness = [0.94, 0.90, 0.86][quality]
		material.metallic = 0.0
	elif _contains_any(key, ["water", "river", "lake", "wet"]):
		material.roughness = [0.30, 0.20, 0.13][quality]
		material.metallic = [0.08, 0.16, 0.22][quality]
	elif _contains_any(key, ["paint", "body", "car", "vehicle", "enamel"]):
		material.roughness = [0.42, 0.31, 0.23][quality]
		material.metallic = [0.26, 0.42, 0.58][quality]
		material.clearcoat_enabled = true
		material.clearcoat = [0.12, 0.24, 0.38][quality]
		material.clearcoat_roughness = [0.38, 0.26, 0.18][quality]
	else:
		material.roughness = clampf(material.roughness, 0.18, 0.92)
	return material


static func _contains_any(value: String, needles: Array) -> bool:
	for needle in needles:
		if value.contains(str(needle)):
			return true
	return false
