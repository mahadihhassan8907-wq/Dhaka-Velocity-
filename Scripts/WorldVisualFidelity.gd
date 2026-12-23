extends RefCounted
class_name WorldVisualFidelity

# Reuse one tuned material variant per source resource and quality preset.
# This preserves intentional shared-material batching (notably city and airport glass).
static var _material_variant_cache: Dictionary = {}

# Runtime-wide material response pass for the complete authored world.
# It preserves source assets and gameplay colliders; only render materials are
# duplicated and tuned. This keeps quality presets reversible and Android-safe.

static func apply_world(root: Node, environment: Environment, sun: DirectionalLight3D, quality: int) -> Dictionary:
	var preset := clampi(quality, 0, 2)
	var counts := {"meshes": 0, "multimeshes": 0, "materials": 0, "glass": 0, "metal": 0, "organic": 0, "roads": 0, "shadow_casters": 0}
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

	# Forest belts and large grassland clusters use MultiMeshInstance3D. They
	# were outside the MeshInstance3D-only pass, so tune their shared material
	# independently while preserving the source MultiMesh resource.
	for candidate in root.find_children("*", "MultiMeshInstance3D", true, false):
		var multi_instance := candidate as MultiMeshInstance3D
		if multi_instance == null or multi_instance.multimesh == null:
			continue
		counts["multimeshes"] += 1
		var source_material := multi_instance.material_override
		if source_material != null:
			var base_multi: Material = multi_instance.get_meta("_dv_base_multi_material") if multi_instance.has_meta("_dv_base_multi_material") else source_material
			if not multi_instance.has_meta("_dv_base_multi_material"):
				multi_instance.set_meta("_dv_base_multi_material", base_multi)
			var tuned_multi := _tune_material(base_multi, multi_instance.name.to_lower(), preset)
			if tuned_multi != null:
				multi_instance.material_override = tuned_multi
				# Keep named shared-material handles synchronized with the tuned resource.
				# Airport glass, city windows and other batched surfaces intentionally share it.
				if root.get("city_window_material") == base_multi:
					root.set("city_window_material", tuned_multi)
				counts["materials"] += 1

	# A consistent shadow policy across static and instanced geometry avoids
	# accidental low-preset shadow cost and catches meshes missed by local setup.
	for candidate in root.find_children("*", "GeometryInstance3D", true, false):
		var geometry := candidate as GeometryInstance3D
		if geometry == null:
			continue
		geometry.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if preset == 0 else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if geometry.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			counts["shadow_casters"] += 1

	if environment != null:
		environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		environment.tonemap_exposure = [0.98, 1.0, 1.025][preset]
		environment.glow_enabled = preset >= 1
		environment.glow_intensity = [0.0, 0.24, 0.36][preset]
		environment.glow_strength = 0.42
		environment.glow_bloom = [0.0, 0.025, 0.04][preset]
		# High-end desktop presentation: richer contact shading and screen-space reflections.
		environment.ssao_enabled = preset >= 1
		environment.ssao_radius = [0.8, 1.25, 1.65][preset]
		environment.ssao_intensity = [0.7, 1.15, 1.45][preset]
		environment.ssao_power = 1.35
		environment.ssil_enabled = preset >= 2
		environment.ssil_radius = 5.5
		environment.ssil_intensity = 0.9
		# Cinematic desktop atmosphere: volumetric depth haze, bounced sky light
		# and stronger reflection sampling on the highest preset.
		environment.volumetric_fog_enabled = preset >= 2
		environment.volumetric_fog_density = [0.0, 0.0015, 0.0035][preset]
		environment.volumetric_fog_albedo = Color(0.72, 0.78, 0.86, 1.0)
		environment.volumetric_fog_emission = Color(0.16, 0.20, 0.28, 1.0)
		environment.volumetric_fog_length = 260.0
		environment.volumetric_fog_detail_spread = 2.0
		environment.volumetric_fog_gi_inject = 1.0
		environment.volumetric_fog_ambient_inject = 0.22
		environment.volumetric_fog_sky_affect = 0.28
		environment.sdfgi_enabled = preset >= 2
		environment.sdfgi_cascades = 4
		environment.sdfgi_min_cell_size = 0.2
		environment.sdfgi_use_occlusion = true
		environment.sdfgi_read_sky_light = true
		environment.sdfgi_energy = 1.0
		environment.sdfgi_bounce_feedback = 0.55
		environment.ssr_enabled = preset >= 2
		environment.ssr_max_steps = 64
		environment.ssr_fade_in = 0.08
		environment.ssr_fade_out = 2.0
		environment.ssr_depth_tolerance = 0.2
		environment.adjustment_enabled = true
		environment.adjustment_contrast = [1.025, 1.05, 1.075][preset]
		environment.adjustment_saturation = [1.035, 1.075, 1.12][preset]

	if sun != null:
		sun.shadow_enabled = preset >= 1
		sun.directional_shadow_max_distance = [48.0, 82.0, 116.0][preset]
		sun.shadow_bias = 0.055
		sun.light_angular_distance = [0.5, 0.38, 0.28][preset]
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		sun.directional_shadow_split_1 = 0.12
		sun.directional_shadow_split_2 = 0.32
		sun.directional_shadow_split_3 = 0.62
		sun.directional_shadow_blend_splits = true
		sun.directional_shadow_fade_start = 0.82
		sun.directional_shadow_max_distance = [48.0, 110.0, 220.0][preset]
		sun.shadow_normal_bias = 1.5
		sun.shadow_bias = 0.035

	return counts


static func _tune_material(source: Material, hint: String, quality: int) -> Material:
	if not source is StandardMaterial3D:
		return source
	var profile_text := (hint + " " + source.resource_name).to_lower()
	var profile := "general"
	if _contains_any(profile_text, ["glass", "window", "windscreen", "windshield"]):
		profile = "glass"
	elif _contains_any(profile_text, ["chrome", "metal", "steel", "alloy", "rim", "grille"]):
		profile = "metal"
	elif _contains_any(profile_text, ["road", "asphalt", "pavement", "concrete", "brick", "stone"]):
		profile = "stone"
	elif _contains_any(profile_text, ["tree", "leaf", "grass", "foliage", "plant", "bark"]):
		profile = "organic"
	elif _contains_any(profile_text, ["water", "river", "lake", "wet"]):
		profile = "water"
	elif _contains_any(profile_text, ["paint", "body", "car", "vehicle", "enamel"]):
		profile = "paint"
	var cache_key := "%d:%d:%s" % [source.get_instance_id(), quality, profile]
	var cached_material: Variant = _material_variant_cache.get(cache_key)
	if cached_material is StandardMaterial3D and is_instance_valid(cached_material):
		return cached_material
	var material := (source as StandardMaterial3D).duplicate(true) as StandardMaterial3D
	var key := hint + " " + material.resource_name.to_lower()

	if _contains_any(key, ["glass", "window", "windscreen", "windshield"]):
		material.roughness = [0.32, 0.22, 0.15][quality]
		material.metallic = [0.04, 0.08, 0.12][quality]
		material.clearcoat_enabled = true
		material.clearcoat = [0.08, 0.16, 0.24][quality]
		material.clearcoat_roughness = [0.24, 0.19, 0.14][quality]
		material.metallic_specular = [0.45, 0.55, 0.65][quality]
	elif _contains_any(key, ["chrome", "metal", "steel", "alloy", "rim", "grille"]):
		material.roughness = [0.42, 0.30, 0.22][quality]
		material.metallic = maxf(material.metallic, [0.48, 0.66, 0.78][quality])
		material.metallic_specular = [0.45, 0.58, 0.7][quality]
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
		material.metallic_specular = [0.45, 0.58, 0.7][quality]
	else:
		material.roughness = clampf(material.roughness, 0.18, 0.92)
	_material_variant_cache[cache_key] = material
	return material


static func _contains_any(value: String, needles: Array) -> bool:
	for needle in needles:
		if value.contains(str(needle)):
			return true
	return false
