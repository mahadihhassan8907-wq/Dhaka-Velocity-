extends SceneTree

const StoryDirector = preload("res://Scripts/StoryDirector.gd")
const WorldVisualFidelity = preload("res://Scripts/WorldVisualFidelity.gd")
const WorldSystemsAudit = preload("res://Scripts/WorldSystemsAudit.gd")
const VehicleDynamicsModel = preload("res://Scripts/VehicleDynamicsModel.gd")
const VehiclePanelDeformation = preload("res://Scripts/VehiclePanelDeformation.gd")
const VehicleExpansionCatalog = preload("res://Scripts/VehicleExpansionCatalog.gd")
const WorldAmbientAnimationDirector = preload("res://Scripts/WorldAmbientAnimationDirector.gd")
const WeatherController = preload("res://Scripts/WeatherController.gd")
const CinematicMissionDirector = preload("res://Scripts/CinematicMissionDirector.gd")
const CharacterPerformanceDirector = preload("res://Scripts/CharacterPerformanceDirector.gd")
const NpcTrafficAwareness = preload("res://Scripts/NpcTrafficAwareness.gd")
const WorldAudioDirector = preload("res://Scripts/WorldAudioDirector.gd")

var failed := false


func _initialize() -> void:
	call_deferred("_run_smoke_checks")


func _check(condition: bool, message: String) -> void:
	if not condition:
		failed = true
		push_error("GAMEPLAY SMOKE CHECK FAILED: " + message)


func _count_named_nodes(parent: Node, target_name: String) -> int:
	var total := 0
	for child in parent.get_children():
		if child.name == target_name or String(child.name).begins_with(target_name):
			total += 1
		total += _count_named_nodes(child, target_name)
	return total


func _count_meta_nodes(parent: Node, target_meta: String) -> int:
	var total := 1 if parent.has_meta(target_meta) else 0
	for child in parent.get_children():
		total += _count_meta_nodes(child, target_meta)
	return total


func _count_world_asset_instances(parent: Node, asset_name: String) -> int:
	var total := 0
	for child in parent.get_children():
		if child.has_meta("production_world_asset") and String(child.get_meta("production_world_asset")) == asset_name:
			total += 1
		total += _count_world_asset_instances(child, asset_name)
	return total


func _run_smoke_checks() -> void:
	var packed_scene := load("res://Main.tscn") as PackedScene
	_check(packed_scene != null, "Main.tscn must load")
	if packed_scene == null:
		quit(1)
		return

	var game := packed_scene.instantiate()
	root.add_child(game)

	# Optional real Godot viewport capture for the CI visual-review artifact.
	# This runs only when the validation workflow explicitly enables it.
	if OS.get_environment("DHV_CAPTURE_VISUALS") == "1":
		await process_frame
		await process_frame
		var viewport_image: Image = root.get_viewport().get_texture().get_image()
		var preview_path := ProjectSettings.globalize_path("res://build/world-runtime-preview.png")
		DirAccess.make_dir_recursive_absolute(preview_path.get_base_dir())
		if viewport_image != null and not viewport_image.is_empty():
			var save_error := viewport_image.save_png(preview_path)
			_check(save_error == OK, "Godot in-engine visual preview must be saved successfully")
			if save_error == OK:
				print("GODOT_IN_ENGINE_VISUAL_CAPTURE ", preview_path)
		else:
			_check(false, "Godot viewport must return a non-empty image for visual review")

	# Every prototype hero asset must be generated, imported and instantiable before gameplay tests.
	var prototype_asset_names := [
		"Wildlife_Street_Dog", "Wildlife_Park_Cat", "Wildlife_Monitor_Lizard", "Wildlife_River_Fish",
		"Wildlife_Crow", "Wildlife_Kite", "Wildlife_Egret", "Wildlife_Kingfisher",
		"Character_Military_Guard", "Character_Police_Officer", "Character_Civilian_Pedestrian",
		"Character_Civilian_Pedestrian_Office", "Character_Civilian_Pedestrian_Worker",
		"Vehicle_Cockpit_Interior"
	]
	for asset_name in prototype_asset_names:
		var asset_path: String = "res://Assets/WorldKit/" + asset_name + ".glb"
		_check(ResourceLoader.exists(asset_path), "prototype hero asset must be generated and imported: " + asset_name)
		if ResourceLoader.exists(asset_path):
			var asset_scene := load(asset_path) as PackedScene
			_check(asset_scene != null, "prototype hero GLB must import as a PackedScene: " + asset_name)
			if asset_scene != null:
				var asset_instance := asset_scene.instantiate()
				_check(asset_instance != null and asset_instance.get_child_count() > 0, "prototype hero asset must contain renderable child geometry: " + asset_name)
				asset_instance.free()

	var expanded_traffic_assets := [
		"Traffic_Taxi_Sedan", "Traffic_Sport_Coupe", "Traffic_Luxury_SUV", "Traffic_Police_Cruiser",
		"Traffic_Ambulance", "Traffic_City_Bus", "Traffic_Delivery_Van", "Traffic_Rickshaw",
		"Traffic_Electric_Hatchback", "Traffic_Heavy_Truck"
	]
	for asset_name in expanded_traffic_assets:
		var traffic_asset_path: String = "res://Assets/WorldKit/" + asset_name + ".glb"
		_check(ResourceLoader.exists(traffic_asset_path), "expanded traffic variant must be imported: " + asset_name)
		if ResourceLoader.exists(traffic_asset_path):
			var traffic_scene := load(traffic_asset_path) as PackedScene
			_check(traffic_scene != null, "expanded traffic GLB must import as a PackedScene: " + asset_name)

	# New integrated production systems: route planning and on-device telemetry.
	var road_graph: Node = game.get_node_or_null("Road_Graph_Traffic_Director")
	_check(road_graph != null, "live world must integrate the road-graph traffic planner")
	if road_graph != null:
		road_graph.call("register_node", "test_a", Vector3(0.0, 0.0, 0.0))
		road_graph.call("register_node", "test_b", Vector3(10.0, 0.0, 0.0))
		road_graph.call("register_node", "test_c", Vector3(20.0, 0.0, 0.0))
		road_graph.call("register_node", "test_d", Vector3(10.0, 0.0, 10.0))
		road_graph.call("connect_nodes", "test_a", "test_b")
		road_graph.call("connect_nodes", "test_b", "test_c")
		road_graph.call("connect_nodes", "test_a", "test_d")
		road_graph.call("connect_nodes", "test_d", "test_c")
		var planned_route: Array = road_graph.call("find_route", "test_a", "test_c")
		_check(planned_route.size() >= 3 and planned_route[0] == "test_a" and planned_route[-1] == "test_c", "road graph must return a connected weighted route between authored nodes")
		_check(String(road_graph.call("get_audit").get("planner", "")) == "distance_weighted_dijkstra", "road graph audit must expose the active shortest-path planner")
	var runtime_profiler: Node = game.get_node_or_null("Runtime_Device_Profiler")
	_check(runtime_profiler != null, "live world must integrate runtime device profiling")
	if runtime_profiler != null:
		var device_audit: Dictionary = runtime_profiler.call("get_audit")
		_check(device_audit.has("fps") and device_audit.has("frame_ms_p95") and device_audit.has("memory_static_mb"), "runtime profiler must report frame pacing and static memory")
		_check(device_audit.has("render_geometry_nodes") and device_audit.has("physics_bodies") and device_audit.has("audio_players"), "runtime profiler must report render, physics and audio scene complexity")

	# New production-facing directors must be present in the actual world scene.
	_check(game.get_node_or_null("Cinematic_Mission_Director") != null, "cinematic mission director must be integrated into the live world")
	_check(game.get_node_or_null("Character_Performance_Director") != null, "character facial performance director must be integrated into the live world")
	_check(game.get_node_or_null("NPC_Traffic_Awareness") != null, "NPC traffic perception director must be integrated into the live world")
	_check(game.get_node_or_null("World_Audio_Director") != null, "layered world ambience director must be integrated into the live world")
	var population_director: Node = game.get_node_or_null("World_Population_Director")
	_check(population_director != null, "live world must integrate the streamed high-density crowd and traffic director")
	if population_director != null:
		var population_audit: Dictionary = population_director.call("get_population_audit")
		_check(bool(population_audit.get("streamed", false)), "crowd and traffic populations must use distance-aware streaming visibility")
		_check(int(population_audit.get("ambient_pedestrians", 0)) == 72, "ultra population preset must add seventy-two animated ambient citizens beyond the eight interactive named pedestrians")
		_check(int(population_audit.get("ambient_traffic", 0)) == 28, "ultra population preset must add twenty-eight ambient traffic vehicles beyond the authored core traffic")
		_check((population_audit.get("character_variants", []) as Array).size() >= 10, "crowd population must rotate through at least ten distinct rigged character GLBs")
		_check((population_audit.get("vehicle_variants", []) as Array).size() >= 10, "ambient traffic must rotate through at least ten authored vehicle classes")
		population_director.call("set_quality", 1)
		var high_population_audit: Dictionary = population_director.call("get_population_audit")
		_check(int(high_population_audit.get("ambient_pedestrians", 0)) == 48 and int(high_population_audit.get("ambient_traffic", 0)) == 18, "high graphics preset must scale the streamed population to forty-eight citizens and eighteen traffic vehicles")
		population_director.call("set_quality", 0)
		var standard_population_audit: Dictionary = population_director.call("get_population_audit")
		_check(int(standard_population_audit.get("ambient_pedestrians", 0)) == 24 and int(standard_population_audit.get("ambient_traffic", 0)) == 10, "standard graphics preset must scale the streamed population to twenty-four citizens and ten traffic vehicles")
		population_director.call("set_quality", 2)
	var life_director: Node = game.get_node_or_null("Protagonist_Life_Director")
	_check(life_director != null and int(life_director.call("get_actor_count")) == 2, "the two non-player protagonists must run autonomous daily-life simulation")
	if life_director != null:
		var life_activity := String(life_director.call("get_actor_activity", 1))
		_check(["morning_exercise", "commute", "work_and_errands", "social_time", "evening_leisure", "rest_at_home"].has(life_activity), "autonomous protagonist must select one of six time-of-day routines")
		var city_life_audit: Dictionary = life_director.call("get_city_life_audit")
		_check(int(city_life_audit.get("autonomous_actors", 0)) == 2 and city_life_audit.has("commute_states"), "inactive protagonists must expose daily commute and activity telemetry")
		var social_actors: Dictionary = life_director.get("actors")
		var social_first: Dictionary = social_actors[1]
		var social_second: Dictionary = social_actors[2]
		var social_first_body := social_first.get("body") as CharacterBody3D
		var social_second_body := social_second.get("body") as CharacterBody3D
		social_first["activity"] = "social_time"
		social_second["activity"] = "social_time"
		social_first_body.global_position = Vector3(0.0, 1.0, 0.0)
		social_second_body.global_position = Vector3(2.0, 1.0, 0.0)
		life_director.call("_update_pair_social_interactions", 0.1)
		var social_audit: Dictionary = life_director.call("get_social_audit")
		_check(int(social_audit.get("completed_meetups", 0)) == 1, "autonomous protagonists must initiate a face-to-face meetup during shared social time")
		_check(float(life_director.call("get_social_relationship", 1, 2)) > 0.0, "completed protagonist meetup must improve their persistent relationship score")
	var live_audio: Node = game.get_node("World_Audio_Director")
	_check(int(live_audio.call("get_audit").get("beds", 0)) == 4, "world audio must initialize four independent environmental ambience layers")
	_check(int(live_audio.call("get_audit").get("spatial_beds", 0)) >= 4, "world audio must initialize multiple localized 3D ambience emitters")
	_check(live_audio.call("get_audit").has("spatial_occlusion_checks"), "spatial ambience must expose geometry-aware occlusion regression telemetry")
	var live_character_performance: Node = game.get_node("Character_Performance_Director")
	_check(live_character_performance.call("get_audit").has("facial_meshes"), "character performance audit must report authored facial morph coverage")
	_check(live_character_performance.call("get_audit").has("expression_shapes") and live_character_performance.has_method("set_emotion"), "character performance must expose authored smile-expression support alongside blink and mouth animation")
	var facial_rig_audit: Dictionary = live_character_performance.call("get_audit")
	print("FACIAL_AUDIT_DEBUG ", facial_rig_audit, " set_viseme=", live_character_performance.has_method("set_viseme"))
	_check(int(facial_rig_audit.get("facial_rigs", 0)) >= 1 and int(facial_rig_audit.get("jaw_bones", 0)) >= 1 and int(facial_rig_audit.get("blink_bones", 0)) >= 2, "live protagonist GLBs must expose jaw and bilateral eyelid bones to facial performance")
	_check(int(facial_rig_audit.get("viseme_shapes", 0)) >= 12 and live_character_performance.has_method("set_viseme"), "live protagonist GLBs must expose five dialogue blend shapes per actor and a viseme timeline control API")
	var live_traffic_awareness: Node = game.get_node("NPC_Traffic_Awareness")
	_check(live_traffic_awareness.call("get_audit").has("active_avoidance_decisions") and live_traffic_awareness.call("get_audit").has("obstacle_avoidance_decisions") and live_traffic_awareness.call("get_audit").has("predictive_collision_decisions"), "NPC traffic awareness must expose both moving-vehicle and static-obstacle avoidance decisions")

	var cinematic_probe := CinematicMissionDirector.new()
	root.add_child(cinematic_probe)
	var cinematic_beats: Array[Dictionary] = [
		{"kind": "camera", "intent": "establishing", "duration": 1.0},
		{"kind": "dialogue", "speaker": "MARCUS", "line": "We need to move before the convoy arrives.", "duration": 2.0},
		{"kind": "objective", "title": "Reach the river gate", "duration": 0.0},
		{"kind": "camera", "intent": "close_up", "duration": 0.8}
	]
	_check(cinematic_probe.begin("regression_cinematic", cinematic_beats), "cinematic mission director must accept a validated multi-beat sequence")
	cinematic_probe.tick(1.1)
	_check(int(cinematic_probe.get_audit().get("beat_index", -1)) == 1, "cinematic mission must advance from establishing camera to dialogue")
	cinematic_probe.tick(2.1)
	_check(bool(cinematic_probe.get_audit().get("awaiting_objective", false)), "cinematic mission must pause at objective hand-off")
	cinematic_probe.resolve_objective(true)
	_check(int(cinematic_probe.get_audit().get("beat_index", -1)) == 3, "successful objective must advance to the closing camera beat")
	cinematic_probe.tick(1.0)
	_check(bool(cinematic_probe.get_audit().get("completed", false)), "cinematic mission must complete after all authored beats")
	root.remove_child(cinematic_probe)
	cinematic_probe.free()

	# Shared source materials must retain per-surface semantic PBR tuning.
	var shared_source := StandardMaterial3D.new()
	var car_finish: StandardMaterial3D = WorldVisualFidelity._tune_material(shared_source, "car body paint", 2) as StandardMaterial3D
	var window_finish: StandardMaterial3D = WorldVisualFidelity._tune_material(shared_source, "glass window", 2) as StandardMaterial3D
	_check(car_finish != window_finish, "shared source material must produce distinct semantic variants for paint and glass")
	_check(car_finish != null and window_finish != null and car_finish.roughness > window_finish.roughness, "paint and glass must keep their own high-quality roughness response")
	var desktop_test_root := Node3D.new()
	var desktop_test_mesh := MeshInstance3D.new()
	desktop_test_mesh.mesh = BoxMesh.new()
	desktop_test_root.add_child(desktop_test_mesh)
	var desktop_environment := Environment.new()
	var desktop_sun := DirectionalLight3D.new()
	var desktop_visual_report: Dictionary = WorldVisualFidelity.apply_world(desktop_test_root, desktop_environment, desktop_sun, 2)
	_check(desktop_environment.ssao_enabled and desktop_environment.ssil_enabled and desktop_environment.sdfgi_enabled and desktop_environment.ssr_enabled, "desktop ultra quality must enable SSAO, SDFGI, indirect screen-space lighting and reflections")
	_check(desktop_environment.volumetric_fog_enabled and desktop_environment.volumetric_fog_length >= 200.0, "desktop ultra quality must enable long-range volumetric atmosphere")
	_check(desktop_sun.shadow_enabled and desktop_sun.directional_shadow_mode == DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS, "desktop ultra quality must use four-cascade directional shadows")
	_check(float(desktop_environment.glow_intensity) >= 0.3 and int(desktop_visual_report.get("meshes", 0)) > 0, "desktop ultra visual pass must apply cinematic glow and process world geometry")
	# Release the detached visual-probe nodes and their rendering resources immediately.
	if is_instance_valid(desktop_test_root):
		desktop_test_root.free()
	if is_instance_valid(desktop_sun):
		desktop_sun.free()



	# Vehicle tire dynamics: combined braking/cornering must obey the friction circle,
	# while thermal state and wear accumulate independently at each wheel.
	var tire_dynamics := VehicleDynamicsModel.new()
	var tire_state: Dictionary = tire_dynamics.call("step", 0.016, 24.0, 0.92, 0.72, true, 0.85, true, true)
	_check(float(tire_state.get("friction_budget", 1.0)) <= 1.0, "combined throttle, braking and cornering demand must be limited by the tire friction circle")
	var wheel_loads: Array = tire_state.get("wheel_normal_loads", [])
	_check(wheel_loads.size() == 4, "vehicle dynamics must expose independent normal load at all four tire contact patches")
	var total_wheel_load := 0.0
	for wheel_load in wheel_loads:
		total_wheel_load += float(wheel_load)
	_check(absf(total_wheel_load - 1.0) < 0.02, "dynamic tire load transfer must conserve normalized vehicle weight")
	_check(float(tire_state.get("yaw_rate", 0.0)) > 0.0 and absf(float(tire_state.get("slip_angle", 0.0))) > 0.0, "vehicle dynamics must expose responsive yaw and tire slip state")
	for tire_step in range(90):
		tire_dynamics.call("step", 0.016, 26.0, 0.95, 0.65, true, 0.9, true, true)
	var tire_audit: Dictionary = tire_dynamics.call("get_tire_state")
	var tire_temperatures: Array = tire_audit.get("temperatures", [])
	var tire_wear_values: Array = tire_audit.get("wear", [])
	_check(tire_temperatures.size() == 4 and tire_wear_values.size() == 4, "all four tires must track individual thermal and wear state")
	_check(tire_temperatures.size() == 4 and float(tire_temperatures[0]) > 28.0, "sustained cornering and handbrake use must heat the tires")
	_check(tire_wear_values.size() == 4 and float(tire_wear_values[0]) > 0.0, "sustained tire slip must accumulate localized tire wear")
	tire_dynamics.call("reset")
	var reset_tire_state: Dictionary = tire_dynamics.call("get_tire_state")
	_check(float(reset_tire_state.get("yaw_rate", 1.0)) == 0.0 and float(reset_tire_state.get("slip_angle", 1.0)) == 0.0, "vehicle tire dynamics must reset yaw and slip state cleanly")
	var reset_loads: Array = reset_tire_state.get("wheel_normal_loads", [])
	_check(reset_loads.size() == 4 and absf(float(reset_loads[0]) - 0.25) < 0.001, "vehicle dynamics reset must restore equal static wheel loads")
	_check(float(tire_audit.get("brake_temperature", 0.0)) > 28.0, "sustained braking must build brake heat")
	_check(float(tire_audit.get("engine_temperature", 0.0)) > 78.0, "sustained engine load must raise engine temperature")
	_check(tire_audit.has("engine_stress") and tire_audit.has("drivetrain_condition"), "vehicle dynamics must expose thermal stress and drivetrain health")
	_check(float(reset_tire_state.get("brake_temperature", 0.0)) == 28.0 and float(reset_tire_state.get("engine_temperature", 0.0)) == 78.0, "vehicle thermal state must reset to safe baseline")

	# Scene-wide ambient animation director covers decorative props and dynamically spawned markers.
	var ambient_animation := game.get_node_or_null("World_Ambient_Animation_Director")
	_check(ambient_animation is WorldAmbientAnimationDirector, "world ambient animation director must be active in the main scene")
	if ambient_animation is WorldAmbientAnimationDirector:
		var animation_audit: Dictionary = ambient_animation.call("get_animation_audit")
		_check(int(animation_audit.get("animated_visual_nodes", 0)) >= 1, "world animation director must register visual nodes for ambient motion")
		_check(animation_audit.has("by_type"), "world animation audit must report animation categories")
		# Repeated discovery must preserve the original transform, not capture a
		# currently animated position and accumulate drift over time.
		var animation_probe := Node3D.new()
		animation_probe.name = "QA_Tree_Canopy_Leaf"
		animation_probe.position = Vector3(3.0, 2.0, 1.0)
		game.add_child(animation_probe)
		ambient_animation.call("_scan_world")
		var authored_probe_position: Vector3 = animation_probe.get_meta("dv_ambient_base_position", Vector3.ZERO)
		animation_probe.position += Vector3(0.0, 0.75, 0.0)
		ambient_animation.call("_scan_world")
		_check(animation_probe.get_meta("dv_ambient_base_position", Vector3.ZERO).is_equal_approx(authored_probe_position), "ambient animation rescan must retain authored baseline and prevent cumulative transform drift")
		game.remove_child(animation_probe)
		animation_probe.free()
		var neon_probe := MeshInstance3D.new()
		neon_probe.name = "QA_Neon_Emissive_Lamp"
		neon_probe.mesh = BoxMesh.new()
		var shared_neon_material := StandardMaterial3D.new()
		shared_neon_material.emission_enabled = true
		shared_neon_material.emission_energy_multiplier = 1.4
		neon_probe.material_override = shared_neon_material
		game.add_child(neon_probe)
		ambient_animation.call("_scan_world")
		var isolated_neon_material := neon_probe.get_meta("dv_ambient_private_material") as StandardMaterial3D
		ambient_animation.call("_scan_world")
		_check(is_instance_valid(isolated_neon_material) and neon_probe.material_override == isolated_neon_material, "emissive animation must reuse one isolated material across rescans")
		_check(is_equal_approx(shared_neon_material.emission_energy_multiplier, 1.4), "emissive animation must not mutate the shared source material")
		game.remove_child(neon_probe)
		neon_probe.free()
		var animated_types: Dictionary = animation_audit.get("by_type", {})
		_check(int(animated_types.get("water", 0)) >= 2, "ambient animation must cover both the open sea and mainland river water")

	# Desktop storm presentation: wind-driven rain and animated lightning must be available.
	var weather_probe := WeatherController.new()
	game.add_child(weather_probe)
	var weather_probe_environment := Environment.new()
	weather_probe_environment.fog_density = 0.001
	var weather_probe_camera := Camera3D.new()
	var weather_probe_sun := DirectionalLight3D.new()
	game.add_child(weather_probe_camera)
	game.add_child(weather_probe_sun)
	weather_probe.call("configure", weather_probe_environment, weather_probe_camera, weather_probe_sun, 2)
	weather_probe.call("set_weather", "storm")
	var weather_audit: Dictionary = weather_probe.call("get_weather_audit")
	_check(bool(weather_audit.get("rain_enabled", false)) and int(weather_audit.get("rain_particles", 0)) >= 1000, "desktop storm must activate a dense high-quality rainfall particle field")
	var storm_particle_material := weather_probe.rain_particles.process_material as ParticleProcessMaterial
	_check(storm_particle_material != null and storm_particle_material.initial_velocity_max >= 30.0, "storm rainfall must use stronger wind-driven particle velocity than normal rain")
	_check(bool(weather_audit.get("lightning_enabled", false)) and bool(weather_audit.get("wind_animation", false)), "desktop storm must include animated wind and cinematic lightning lighting")
	_check(bool(weather_audit.get("rain_audio", false)), "rainfall must start its looping world ambience audio when weather turns wet")
	weather_probe.storm_clock = 0.0
	weather_probe.call("_process", 0.016)
	_check(weather_probe.storm_flash.light_energy > 0.0, "storm lightning must produce a timed directional flash during rainfall")
	weather_probe.call("set_weather", "rain")
	_check(not bool(weather_probe.call("get_weather_audit").get("weather_mode") == "storm"), "steady rain must not keep the lightning storm state active")
	weather_probe.call("set_weather", "fog")
	var fog_audit: Dictionary = weather_probe.call("get_weather_audit")
	_check(String(fog_audit.get("weather_mode", "")) == "fog" and not bool(fog_audit.get("rain_enabled", true)), "fog preset must enable dense mist without activating rainfall")
	_check(weather_probe_environment.fog_density >= 0.004, "fog preset must materially increase atmospheric visibility falloff")
	weather_probe.call("set_weather", "clear")
	_check(is_zero_approx(weather_probe.storm_flash.light_energy), "lightning flash must stop when weather clears")
	_check(not bool(weather_probe.call("get_weather_audit").get("rain_audio", true)), "rainfall ambience audio must stop cleanly when weather clears")
	game.remove_child(weather_probe)
	weather_probe.free()
	weather_probe_camera.free()
	weather_probe_sun.free()

	# Vehicle class audit: planned GTA V-inspired transport is tracked separately from playable classes.
	var implemented_vehicle_classes: Array[String] = VehicleExpansionCatalog.get_implemented_classes()
	var missing_vehicle_classes: Array[String] = VehicleExpansionCatalog.get_missing_classes()
	var vehicle_group_counts: Dictionary = VehicleExpansionCatalog.get_missing_group_counts()
	_check(implemented_vehicle_classes.has("motorcycle") and implemented_vehicle_classes.has("city_bus"), "vehicle audit must recognize the existing motorcycle and city bus classes")
	_check(implemented_vehicle_classes.has("speedboat") and implemented_vehicle_classes.has("passenger_ferry"), "player-controllable river craft must be tracked as implemented vehicle classes")
	_check(implemented_vehicle_classes.has("helicopter") and implemented_vehicle_classes.has("passenger_aircraft"), "player-controllable helicopter and regional aircraft must be tracked as implemented vehicle classes")
	_check(missing_vehicle_classes.has("bicycle") and missing_vehicle_classes.has("cargo_truck"), "bicycle and freight truck must appear in the missing vehicle backlog")
	_check(int(vehicle_group_counts.get("land", 0)) >= 4 and int(vehicle_group_counts.get("water", 0)) >= 3 and int(vehicle_group_counts.get("air", 0)) >= 2, "vehicle expansion audit must cover land, water and air transport families")

	# Ambient train, aircraft, helicopter and river craft are live moving 3D world actors.
	var transport_fleet := game.get("transport_fleet_director") as Node3D
	_check(is_instance_valid(transport_fleet), "ambient transport fleet must be attached to the live world")
	if is_instance_valid(transport_fleet):
		var transport_counts: Dictionary = transport_fleet.call("get_transport_counts")
		var transport_names: Array = transport_fleet.call("get_transport_names")
		var rail_audit: Dictionary = transport_fleet.call("get_rail_network_audit")
		var train_audio_audit: Dictionary = transport_fleet.call("get_train_audio_audit")
		_check(bool(train_audio_audit.get("horn_player",false)) and bool(train_audio_audit.get("horn_stream",false)), "train must have a spatial synthesized horn audio stream")
		_check(bool(train_audio_audit.get("rolling_loop",false)), "train must have a continuously playing rail wheel rolling loop")
		_check(bool(train_audio_audit.get("door_effect",false)), "train must have a pneumatic door sound effect")
		_check(int(train_audio_audit.get("station_ambience_count",0)) >= 4, "all four stations must have spatial ambient sound loops")
		_check(bool(train_audio_audit.get("train_glb_loaded",false)), "runtime must instantiate the authored detailed train GLB rather than procedural fallback")
		_check(_count_named_nodes(transport_fleet, "Passenger_Door_Left") >= 4 and _count_named_nodes(transport_fleet, "Passenger_Door_Right") >= 4, "authored GLB must preserve animated passenger door pivots")
		_check(int(rail_audit.get("lines",0)) >= 4, "regional rail network must include multiple main, express, local and connector lines")
		_check(int(rail_audit.get("stations",0)) >= 4, "rail network must include three named passenger stations")
		_check(int(rail_audit.get("signals",0)) >= 8, "rail network must include signal masts on both sides of the corridor")
		_check(int(rail_audit.get("crossings",0)) >= 2, "rail network must include multiple road level crossings")
		_check(transport_fleet.find_child("Rail_Station_Central_Dhaka_Interchange",true,false) != null, "central interchange must include a named station platform")
		_check(transport_fleet.find_child("Rail_Road_Level_Crossing",true,false) != null, "rail network must include physical road crossing equipment")
		_check(int(transport_counts.get("trains", 0)) == 4, "the mainland rail corridor must run one multi-car commuter train")
		_check(int(transport_counts.get("aircraft", 0)) == 1 and int(transport_counts.get("helicopters", 0)) == 1, "the sky must include a moving regional aircraft and utility helicopter")
		_check(int(transport_counts.get("watercraft", 0)) >= 3, "the river must include speedboat, passenger ferry and fishing boat actors")
		_check(transport_names.has("commuter_train") and transport_names.has("passenger_ferry"), "transport audit must name rail and river services")
		# Player transport API regression: boats, aircraft and helicopters can enter,
		# receive throttle/steering/lift input, and release control without overlap.
		var boat_start: Dictionary = transport_fleet.call("begin_control", "speedboat", Vector3(610.0, 1.2, -620.0))
		_check(bool(boat_start.get("success", false)), "speedboat must enter controlled transport mode")
		transport_fleet.call("set_transport_controls", 0.8, 0.35, 0.0)
		var boat_state: Dictionary = transport_fleet.call("get_control_state")
		_check(bool(boat_state.get("active", false)) and String(boat_state.get("kind", "")) == "speedboat", "speedboat control state must be active")
		var boat_release: Dictionary = transport_fleet.call("end_control")
		_check(bool(boat_release.get("success", false)), "speedboat must release control cleanly")
		var aircraft_start: Dictionary = transport_fleet.call("begin_control", "aircraft", Vector3(80.0, 82.0, 40.0))
		_check(bool(aircraft_start.get("success", false)), "regional aircraft must enter controlled flight mode")
		transport_fleet.call("set_transport_controls", 0.7, -0.25, 0.6)
		_check(bool(transport_fleet.call("get_control_state").get("active", false)), "aircraft control state must remain active while receiving flight input")
		transport_fleet.call("end_control")
		var helicopter_start: Dictionary = transport_fleet.call("begin_control", "helicopter", Vector3(110.0, 48.0, 60.0))
		_check(bool(helicopter_start.get("success", false)), "utility helicopter must enter controlled flight mode")
		transport_fleet.call("set_transport_controls", 0.5, 0.2, 0.8)
		transport_fleet.call("end_control")
		# Train service regression: station dwell, doors, passengers and player control.
		_check(transport_fleet.find_child("Ambient_Express_Train_3D",true,false) != null, "express train must run on its own dedicated track")
		_check(transport_fleet.find_child("Ambient_Local_Train_3D",true,false) != null, "local train must run on its own dedicated track")
		_check(transport_fleet.find_child("Ambient_Airport_Shuttle_Train_3D",true,false) != null, "airport shuttle must run on the dedicated diagonal connector line")
		_check(transport_fleet.find_child("Rail_Station_Airport_Connector_Terminal",true,false) != null, "airport connector must terminate at its own passenger station")
		_check(transport_fleet.find_child("Passenger_Visible_Silhouette",true,false) != null, "commuter carriages must contain visible passenger silhouettes")
		_check(transport_fleet.find_child("Passenger_Door_Left",true,false) != null, "commuter train must include sliding passenger doors")
		_check(transport_fleet.find_child("Train_Route_Destination_Display",true,false) != null, "commuter train must display its route destination")
		_check(transport_fleet.find_child("Train_Front_Headlamp",true,false) != null, "commuter train must include emissive front headlights")
		transport_fleet.call("_set_train_doors",true)
		transport_fleet.call("_animate_train_doors",0.5)
		var sliding_door := transport_fleet.find_child("Passenger_Door_Left",true,false) as Node3D
		var sliding_door_closed_z := float(sliding_door.get_meta("train_door_base_z", sliding_door.position.z)) if is_instance_valid(sliding_door) else 0.0
		_check(is_instance_valid(sliding_door) and absf(sliding_door.position.z - sliding_door_closed_z) >= 0.5 and absf(sliding_door.position.z - sliding_door_closed_z) <= 0.75 and absf(sliding_door.position.z) <= 6.5, "train doors must slide smoothly within their doorway travel range")
		transport_fleet.call("_set_train_doors",false)
		transport_fleet.call("_animate_train_doors",0.5)
		_check(is_instance_valid(sliding_door) and absf(sliding_door.position.z - sliding_door_closed_z) < 0.01, "train doors must close smoothly back to their original carriage doorway")
		transport_fleet.set("train_route_progress",149.0)
		transport_fleet.set("_train_speed",10.0)
		transport_fleet.call("_update_ambient_train",0.1)
		var train_status: Dictionary = transport_fleet.call("get_train_status")
		_check(bool(train_status.get("doors_open",false)) and float(train_status.get("station_dwell",0.0)) > 0.0, "commuter train must stop and open its doors at a station")
		_check(int(transport_fleet.call("get_train_audio_audit").get("horn_events",0)) >= 1, "train must sound its horn when arriving at a station")
		var commuter_train := transport_fleet.get("train_root") as Node3D
		var train_board: Dictionary = transport_fleet.call("board_train",commuter_train.global_position)
		_check(bool(train_board.get("success",false)), "player must board the commuter train while its doors are open")
		transport_fleet.call("set_transport_controls",0.7,0.0,0.0)
		transport_fleet.call("_update_controlled_transport",0.5)
		_check(bool(transport_fleet.call("get_control_state").get("active",false)) and String(transport_fleet.call("get_control_state").get("kind","")) == "train", "player must be able to drive the train along its track")
		var train_exit: Dictionary = transport_fleet.call("leave_train")
		_check(bool(train_exit.get("success",false)) and train_exit.has("exit_position"), "player must safely leave the train at a platform-side exit")
		# Exercise the real main-scene boarding, HUD state and dismount path.
		var pilot_player := game.get("player") as CharacterBody3D
		if is_instance_valid(pilot_player):
			var original_pilot_position := pilot_player.global_position
			pilot_player.global_position = transport_fleet.boat_roots[0].global_position
			var boarded := bool(game.call("_toggle_transport_control"))
			_check(boarded and bool(game.get("transport_piloting")) and not pilot_player.visible, "main player must board a nearby boat and hand over camera/HUD control")
			var dismounted := bool(game.call("_toggle_transport_control"))
			_check(dismounted and not bool(game.get("transport_piloting")) and pilot_player.visible, "main player must safely dismount and restore on-foot control")
			var commuter_train_for_player := transport_fleet.get("train_root") as Node3D
			transport_fleet.set("train_doors_open", true)
			pilot_player.global_position = commuter_train_for_player.global_position
			var train_boarded_in_world := bool(game.call("_toggle_transport_control"))
			_check(train_boarded_in_world and bool(game.get("transport_piloting")) and String(game.get("transport_pilot_kind")) == "train", "main world interaction must allow boarding the train at an open station")
			var train_dismounted_in_world := bool(game.call("_toggle_transport_control"))
			_check(train_dismounted_in_world and not bool(game.get("transport_piloting")) and pilot_player.visible, "main world interaction must restore the player after leaving the train")
			pilot_player.global_position = original_pilot_position
		else:
			_check(false, "main player body must exist for transport interaction regression")
		_check(transport_fleet.find_child("Ambient_Commuter_Train_3D", true, false) != null, "commuter train must instantiate detailed carriage geometry")
		_check(transport_fleet.find_child("Ambient_Regional_Aircraft_3D", true, false) != null, "regional aircraft must instantiate fuselage, wings and cabin glazing")
		_check(transport_fleet.find_child("Ambient_Utility_Helicopter_3D", true, false) != null, "helicopter must instantiate a body, tail boom and animated rotors")
		_check(transport_fleet.find_child("Ambient_Passenger_Ferry_3D", true, false) != null, "passenger ferry must instantiate a distinct passenger vessel")
		_check(int(transport_counts.get("road_fleet", 0)) == 13, "seven specialised service vehicles plus six authored WorldKit GLB vehicles must be instantiated")
		_check(transport_fleet.find_child("Ambient_Bicycle_3D", true, false) != null, "bicycle with rider must instantiate as an ambient road actor")
		_check(transport_fleet.find_child("Ambient_Cargo_Truck_3D", true, false) != null, "freight truck must instantiate its cargo body")
		_check(transport_fleet.find_child("Ambient_Delivery_Van_3D", true, false) != null, "delivery van must instantiate its cargo body")
		_check(transport_fleet.find_child("Ambient_Dhaka_Taxi_3D", true, false) != null, "Dhaka taxi must instantiate a roof sign")
		_check(transport_fleet.find_child("Ambient_Ambulance_3D", true, false) != null, "ambulance must instantiate emergency light equipment")
		_check(transport_fleet.find_child("Ambient_Fire_Engine_3D", true, false) != null, "fire engine must instantiate response equipment")
		var ambulance_actor := transport_fleet.find_child("Ambient_Ambulance_3D", true, false)
		var fire_actor := transport_fleet.find_child("Ambient_Fire_Engine_3D", true, false)
		var truck_actor := transport_fleet.find_child("Ambient_Cargo_Truck_3D", true, false)
		var van_actor := transport_fleet.find_child("Ambient_Delivery_Van_3D", true, false)
		_check(ambulance_actor != null and ambulance_actor.find_child("Ambulance_Medical_Cross_Vertical", true, false) != null, "ambulance must carry visible medical cross markings")
		_check(fire_actor != null and fire_actor.find_child("Fire_Engine_Ladder_Rack", true, false) != null, "fire engine must carry a roof ladder and response equipment")
		_check(truck_actor != null and truck_actor.find_child("Truck_Rear_Loading_Gate", true, false) != null, "cargo truck must include a dedicated freight loading body")
		_check(van_actor != null and van_actor.find_child("Van_Sliding_Door_Rail", true, false) != null, "delivery van must include a dedicated sliding cargo door")
		var transport_audit: Dictionary = transport_fleet.call("get_transport_physics_audit")
		_check(int(transport_audit.get("water_wakes", 0)) == 3, "all three river craft must create dynamic wake surfaces")
		_check(int(transport_audit.get("emergency_beacons", 0)) == 2, "ambulance and fire engine must register independent emergency lightbars")
		_check(transport_fleet.find_child("Watercraft_Hull_Collision", true, false) is AnimatableBody3D, "river craft must include moving hull collision bodies")
		_check(transport_fleet.find_child("Aircraft_Landing_Wheel", true, false) is MeshInstance3D, "regional aircraft must include landing gear and wheels")
		transport_fleet.call("_update_emergency_beacons")
		var ambulance_red := ambulance_actor.find_child("Emergency_Red_Light", true, false) as MeshInstance3D
		var ambulance_red_material := ambulance_red.material_override as StandardMaterial3D if is_instance_valid(ambulance_red) else null
		_check(ambulance_red_material != null and ambulance_red_material.emission_enabled, "emergency lightbar must use emissive lighting material")
		_check(transport_fleet.find_child("Ambient_Police_Motorcycle_3D", true, false) != null, "police motorcycle must instantiate a patrol bike")

	# Authored traffic asset regression: the six production WorldKit vehicle GLBs
	# must be generated by CI and instantiated in the live road fleet, not left unused.
	if is_instance_valid(transport_fleet):
		var authored_vehicle_ids: Array[String] = ["Sedan", "SUV", "Microbus", "Pickup", "MPV", "CityBus"]
		for vehicle_id in authored_vehicle_ids:
			var authored_actor := transport_fleet.find_child("Ambient_%s_Authored_GLB" % vehicle_id, true, false) as Node3D
			_check(is_instance_valid(authored_actor), "ambient fleet must include authored GLB actor: " + vehicle_id)
			if is_instance_valid(authored_actor):
				_check(bool(authored_actor.get_meta("production_glb_loaded", false)), "ambient vehicle must instantiate its generated WorldKit GLB: " + vehicle_id)
				_check(authored_actor.get_child_count() > 0, "authored traffic actor must contain its imported 3D model: " + vehicle_id)

		if is_instance_valid(transport_fleet):
			var road_asset_audit: Dictionary = transport_fleet.call("get_road_fleet_audit")
			_check(int(road_asset_audit.get("authored_expected", 0)) == 6, "road fleet must declare six authored everyday vehicle GLB assets")
			_check(int(road_asset_audit.get("authored_loaded", 0)) == 6, "all six authored road vehicle GLBs must be loaded in the runtime")
			_check(int(road_asset_audit.get("authored_missing", 0)) == 0, "no authored road traffic asset may silently fall back to primitive geometry")
			_check(int(road_asset_audit.get("model_children", 0)) >= 6, "each authored road traffic actor must contain a loaded 3D model")

	# Ambient wildlife must be present in the live world and obey scalable mobile quality presets.
	var wildlife := game.get("wildlife_director") as Node3D
	_check(is_instance_valid(wildlife), "ambient wildlife director must be attached to the open world")
	if is_instance_valid(wildlife):
		_check(int(wildlife.call("get_species_count")) == 4, "ambient birdlife must include four distinct local species silhouettes")
		var species_names: Array = wildlife.call("get_species_names")
		_check(species_names.has("Kingfisher"), "wildlife roster must include the low-flying kingfisher species")
		var aquatic_audit: Dictionary = wildlife.call("get_aquatic_audit")
		_check(bool(aquatic_audit.get("habitat_found", false)), "wildlife director must bind aquatic fauna to the authored Buriganga river habitat")
		_check(int(aquatic_audit.get("authored_asset_count", 0)) == 32, "all river fish must use the authored fish GLB in Ultra quality")
		_check(int(aquatic_audit.get("fish_count", 0)) == 32, "ultra quality must populate the river habitat with thirty-two swimming fish")
		_check(bool(aquatic_audit.get("player_flee_response", false)), "river fish must expose a player-proximity flee response")
		var ground_audit: Dictionary = wildlife.call("get_ground_wildlife_audit")
		_check(bool(ground_audit.get("habitat_found", false)) and String(ground_audit.get("habitat_name", "")) == "East_Lakeside_Park", "ground wildlife must bind to the authored lakeside park habitat")
		_check(int(ground_audit.get("animal_count", 0)) == 32, "ultra quality must populate the park with thirty-two ground animals")
		_check(int(ground_audit.get("authored_asset_count", 0)) == 32, "all ground wildlife instances must use authored high-detail species GLBs")
		var ground_species: Array = ground_audit.get("species", [])
		_check(ground_species.has("Street_Dog") and ground_species.has("Park_Cat") and ground_species.has("Monitor_Lizard"), "ground wildlife must include dog, cat and monitor lizard species")
		_check(String(wildlife.call("_activity_for_species", "Street_Dog")) == "foraging", "street dogs must use species-specific foraging behavior")
		_check(String(wildlife.call("_activity_for_species", "Park_Cat")) == "grooming", "park cats must use species-specific grooming behavior")
		_check(String(wildlife.call("_activity_for_species", "Monitor_Lizard")) == "basking", "monitor lizards must use species-specific basking behavior")
		_check(int(wildlife.call("get_bird_count")) == 40, "ultra quality must spawn a forty-bird ambient population")
		_check(int(wildlife.call("get_bird_authored_asset_count")) == 40, "all ambient birds must use their authored species GLBs")
		wildlife.call("set_quality", 1)
		_check(int(wildlife.call("get_bird_count")) == 24, "high quality must use a twenty-four-bird ambient population")
		_check(int(wildlife.call("get_aquatic_audit").get("fish_count", 0)) == 20, "high quality must scale the river fish school to twenty animals")
		_check(int(wildlife.call("get_ground_wildlife_audit").get("animal_count", 0)) == 20, "high quality must scale park ground wildlife to twenty animals")
		wildlife.call("set_quality", 0)
		_check(int(wildlife.call("get_bird_count")) == 16, "standard quality must reduce wildlife population to sixteen birds")
		_check(int(wildlife.call("get_aquatic_audit").get("fish_count", 0)) == 12, "standard quality must reduce the river fish school to twelve animals")
		_check(int(wildlife.call("get_ground_wildlife_audit").get("animal_count", 0)) == 12, "standard quality must reduce park ground wildlife to twelve animals")
		wildlife.call("set_quality", 2)
		_check(int(wildlife.call("get_bird_count")) == 40, "wildlife quality changes must restore the ultra population cleanly")
		_check(int(wildlife.call("get_aquatic_audit").get("fish_count", 0)) == 32, "ultra quality must restore the river fish school cleanly")
		_check(int(wildlife.call("get_ground_wildlife_audit").get("animal_count", 0)) == 32, "ultra quality must restore the park ground wildlife population cleanly")

	# Roadside encounter: proximity, rescue outcome, one-time reward and repeat protection.
	var encounter_director := game.get("random_encounter_director") as Node3D
	_check(is_instance_valid(encounter_director), "random encounter director must be attached to the live world")
	if is_instance_valid(encounter_director):
		var encounter_player := game.get("player") as Node3D
		var original_player_position := encounter_player.global_position
		var encounter_origin: Vector3 = encounter_director.get("encounter_position")
		encounter_player.global_position = encounter_origin
		_check(bool(encounter_director.call("can_interact", 5.0)), "stranded motorist encounter must activate inside interaction range")
		var encounter_audit: Dictionary = encounter_director.call("get_encounter_audit")
		_check(int(encounter_audit.get("hazard_lights", 0)) == 2, "roadside vehicle must have two independently animated hazard beacons")
		_check(bool(encounter_audit.get("warning_cone", false)), "roadside encounter must place a visible warning cone")
		_check(bool(encounter_audit.get("npc_wave_animation", false)), "stranded motorist must signal approaching traffic with an arm animation")
		var rescue_result: Dictionary = encounter_director.call("interact", "help")
		_check(bool(rescue_result.get("success", false)), "rescue interaction must resolve successfully")
		_check(int(rescue_result.get("reward", 0)) == 120, "successful rescue must award the documented one-time reward")
		_check(bool(encounter_director.call("is_resolved")), "resolved roadside encounter must persist its completed state during the session")
		var repeat_result: Dictionary = encounter_director.call("interact", "help")
		_check(not bool(repeat_result.get("success", true)) and int(repeat_result.get("reward", -1)) == 0, "roadside encounter must prevent duplicate rewards")
		encounter_player.global_position = original_player_position

	# A low-frequency impact must deform actual exterior mesh vertices, not only draw a dent decal.
	var deformation_test_root := Node3D.new()
	game.add_child(deformation_test_root)
	var test_panel := MeshInstance3D.new()
	test_panel.name = "TestVehicle_BodyPanel"
	test_panel.mesh = BoxMesh.new()
	deformation_test_root.add_child(test_panel)
	var dent_report: Dictionary = VehiclePanelDeformation.deform_meshes(deformation_test_root, Vector3.ZERO, Vector3(0.0, 0.0, 1.0), 18.0, 1.2)
	_check(int(dent_report.get("vertices", 0)) > 0, "collision deformation must displace real body mesh vertices")
	_check(test_panel.mesh is ArrayMesh, "deformed body panel must be rebuilt as an editable ArrayMesh")
	deformation_test_root.queue_free()

	# A separate RigidBody scene provides a real four-corner ray-contact prototype
	# without replacing the proven mobile player controller prematurely.
	var rigid_body_scene := load("res://Scenes/VehicleRigidBodyPrototype.tscn") as PackedScene
	_check(rigid_body_scene != null, "experimental rigid body vehicle scene must import")
	if rigid_body_scene != null:
		var rigid_body_vehicle := rigid_body_scene.instantiate()
		rigid_body_vehicle.position = Vector3(0.0, 0.0, 40.0)
		game.add_child(rigid_body_vehicle)
		_check(rigid_body_vehicle is RigidBody3D, "experimental vehicle must use a real RigidBody3D")
		_check(rigid_body_vehicle.get_node_or_null("WheelContact_0") is RayCast3D, "front-left tire must have an independent contact ray")
		_check(rigid_body_vehicle.get_node_or_null("WheelContact_1") is RayCast3D, "front-right tire must have an independent contact ray")
		_check(rigid_body_vehicle.get_node_or_null("WheelContact_2") is RayCast3D, "rear-left tire must have an independent contact ray")
		_check(rigid_body_vehicle.get_node_or_null("WheelContact_3") is RayCast3D, "rear-right tire must have an independent contact ray")
		await physics_frame
		for wheel_index in range(4):
			var contact_ray := rigid_body_vehicle.get_node("WheelContact_%d" % wheel_index) as RayCast3D
			contact_ray.force_raycast_update()
			_check(contact_ray.is_colliding(), "each rigid body tire ray must detect the actual road surface")
		rigid_body_vehicle.queue_free()

	# Vehicle handling model: tire slip remains bounded and all four springs expose travel.
	var handling_model = VehicleDynamicsModel.new()
	var handling_state: Dictionary = handling_model.call("step", 0.016, 24.0, 0.55, 0.92, false, 1.0, false, false)
	_check(absf(float(handling_state.get("lateral_velocity", 0.0))) > 0.0, "steering input must produce a tire lateral response")
	var suspension_state: Array = handling_state.get("suspension_offsets", [])
	_check(suspension_state.size() == 4, "vehicle suspension must simulate four independent wheel corners")
	for suspension_offset in suspension_state:
		_check(absf(float(suspension_offset)) <= 0.12, "suspension travel must remain within the configured safe range")
	var drift_state: Dictionary = handling_model.call("step", 0.016, 26.0, 0.8, 0.62, false, 0.7, true, true)
	_check(float(drift_state.get("grip", 1.0)) < 1.0, "wet/low-traction driving must reduce available tire grip")
	handling_model.call("reset")
	var reverse_state: Dictionary = handling_model.call("step", 0.016, -16.0, 0.5, 1.0, false, 0.5, false, false)
	_check(float(reverse_state.get("lateral_velocity", 0.0)) < 0.0, "reverse steering must invert the tire lateral response")
	var dry_assist: Dictionary = handling_model.call("get_control_assist", 12.0, 1.0, false, 1.0, false, false)
	var wet_assist: Dictionary = handling_model.call("get_control_assist", 12.0, 0.42, false, 1.0, false, false)
	_check(float(wet_assist.get("engine_torque_factor", 1.0)) < float(dry_assist.get("engine_torque_factor", 1.0)), "traction control must reduce engine torque on low-grip surfaces")
	var abs_assist: Dictionary = handling_model.call("get_control_assist", 12.0, 0.42, true, 0.0, false, false)
	_check(float(abs_assist.get("abs_brake_factor", 1.0)) < 1.0, "ABS assistance must modulate braking on low-grip surfaces")
	var engine_audio := game.get("engine_audio") as AudioStreamPlayer3D
	var horn_audio := game.get("horn_audio") as AudioStreamPlayer3D
	_check(is_instance_valid(engine_audio) and engine_audio.get_parent() == game.get("car"), "engine sound must be spatial and follow the player vehicle")
	_check(is_instance_valid(horn_audio) and horn_audio.get_parent() == game.get("car"), "horn sound must be spatial and follow the player vehicle")
	var exhaust_audio := game.get("exhaust_audio") as AudioStreamPlayer3D
	_check(is_instance_valid(game.get("gear_shift_audio")), "recorded gear-shift player must be mounted for transmission events")
	_check(is_instance_valid(game.get("recorded_exhaust_audio")), "recorded exhaust player must be mounted for throttle bursts")
	_check(is_instance_valid(exhaust_audio) and exhaust_audio.get_parent() == game.get("car"), "exhaust sound must be spatial and mounted at the rear of the player vehicle")
	_check(int(game.get("engine_gear")) >= 1 and int(game.get("engine_gear")) <= 6, "engine transmission state must remain inside its six forward ratios")
	_check(is_instance_valid(game.get("gear_selector_visual")), "the cockpit gear selector must have an animated visual pivot")
	# Unit-test the following planner with two isolated same-lane vehicles.
	var follower_test := Node3D.new()
	var leader_test := Node3D.new()
	follower_test.position = Vector3(-2.0, 0.0, -10.0)
	leader_test.position = Vector3(-2.0, 0.0, -8.0)
	follower_test.set_meta("traffic_lane_id", 77)
	leader_test.set_meta("traffic_lane_id", 77)
	var isolated_traffic: Array[Node3D] = [follower_test, leader_test]
	var safe_speed := float(game.call("_get_traffic_following_speed", 0, 5.0, 1.0, isolated_traffic))
	_check(safe_speed < 1.0, "same-lane following planner must lower target speed when a stopped leader is close")
	follower_test.free()
	leader_test.free()

	# The world-wide visual pass must reach the live city, props, vegetation and vehicles.
	var world_environment := game.get("city_environment") as Environment
	var world_sun := game.get("city_sun") as DirectionalLight3D
	var visual_report: Dictionary = WorldVisualFidelity.apply_world(game, world_environment, world_sun, 2)
	_check(int(visual_report.get("meshes", 0)) > 100, "cinematic material pass must cover the complete instantiated 3D world")
	_check(int(visual_report.get("materials", 0)) > 100, "cinematic material pass must tune a broad range of world materials")
	_check(world_environment != null and world_environment.glow_enabled, "quality preset must enable restrained cinematic glow")
	_check(world_sun != null and world_sun.shadow_enabled, "quality preset must enable directional world shadows")
	_check(world_environment != null and world_environment.fog_enabled, "whole-world atmosphere must enable distance depth haze")
	var clear_weather_fog := float(world_environment.fog_density)
	game.set("rain_enabled", true)
	game.call("_update_day_night_visuals")
	var rain_weather_fog := float(world_environment.fog_density)
	_check(rain_weather_fog > clear_weather_fog, "rain must increase bounded atmospheric haze for distant world visibility")
	game.set("rain_enabled", false)
	game.call("_update_day_night_visuals")
	WorldVisualFidelity.apply_world(game, world_environment, world_sun, 0)
	_check(world_environment != null and not world_environment.glow_enabled, "performance preset must disable costly glow")
	WorldVisualFidelity.apply_world(game, world_environment, world_sun, 2)
	_check(int(visual_report.get("multimeshes", 0)) >= 2, "the world visual pass must include instanced forest and vegetation meshes")
	_check(int(visual_report.get("shadow_casters", 0)) > 50, "high quality must apply a consistent shadow policy across world geometry")

	# Audit the whole open-world runtime rather than checking only one showcase asset.
	var world_report: Dictionary = WorldSystemsAudit.inspect_world(game)
	_check(int(world_report.get("meshes", 0)) > 100, "whole-world audit must see city, terrain, vehicle and prop meshes")
	_check(int(world_report.get("static_bodies", 0)) > 50, "whole-world audit must include structural and road collision bodies")
	_check(int(world_report.get("collision_shapes", 0)) > 50, "whole-world audit must include collision shapes across the map")
	_check(int(world_report.get("lights", 0)) > 0, "whole-world audit must include day/night and local lighting")
	_check(int(world_report.get("ui_controls", 0)) > 20, "whole-world audit must include the mobile gameplay and menu UI")
	var required_systems: Dictionary = world_report.get("systems", {})
	for system_name in ["player", "car", "camera", "weather_controller", "police_pursuit_system", "emergency_response_system", "main_menu_panel", "pause_menu_panel"]:
		_check(bool(required_systems.get(system_name, false)), "open-world runtime system must be present: " + system_name)

	# Every authored WorldKit GLB must import as a usable PackedScene, not merely exist by filename.
	var asset_report: Dictionary = WorldSystemsAudit.inspect_world_asset_catalog()
	_check(int(asset_report.get("files", 0)) >= 36, "complete Dhaka WorldKit must contain at least 36 authored GLB assets")
	_check(int(asset_report.get("loadable", 0)) == int(asset_report.get("files", 0)), "every WorldKit GLB must import as a loadable scene")
	_check((asset_report.get("failed", []) as Array).is_empty(), "no authored world GLB may fail to load")
	_check((asset_report.get("missing", []) as Array).is_empty(), "WorldKit asset directory must be present")

	# Vehicle body damage must render localized recessed dent geometry as saved deformation grows.
	var dent_nodes: Dictionary = game.get("vehicle_damage_dent_nodes")
	_check(dent_nodes.size() == 10, "all ten vehicle impact zones must have dedicated dent presentation meshes")
	var front_left_dent := dent_nodes.get("front_left") as MeshInstance3D
	_check(is_instance_valid(front_left_dent) and front_left_dent.mesh != null and not front_left_dent.visible, "undamaged vehicle panels must keep dent meshes hidden")
	var dent_damage_model = game.get("vehicle_damage_model")
	dent_damage_model.panel_deformation["front_left"] = 0.72
	game.call("_update_vehicle_damage_visuals")
	_check(front_left_dent.visible and front_left_dent.scale.x > 0.45, "front-left collision deformation must reveal and scale its recessed dent mesh")
	dent_damage_model.panel_deformation["front_left"] = 0.0
	game.call("_update_vehicle_damage_visuals")

	# Main menu, mission-mode chapter selector, GPS map and in-game pause menu must exist in the live scene.
	_check(is_instance_valid(game.get("open_world_navigation")), "interactive open-world GPS navigation director must be attached")
	_check(is_instance_valid(game.get("open_world_navigation")) and game.get("open_world_navigation").has_method("set_waypoint_from_map"), "map must support selecting a custom destination waypoint")
	if is_instance_valid(game.get("open_world_navigation")):
		game.get("open_world_navigation").call("set_waypoint_from_map", Vector2(420.0, 300.0), Vector2(800.0, 600.0))
		_check(bool(game.get("open_world_navigation").get("has_waypoint")), "map tap must set a persistent GPS destination")
		_check(is_instance_valid(game.find_child("GPS_Waypoint_Beacon", true, false)), "GPS destination must create a visible world-space waypoint beacon")
		_check(is_instance_valid(game.find_child("GPS_Route_Line", true, false)), "GPS must draw a live world-space route line to the selected destination")
		var gps_points: PackedVector2Array = game.get("open_world_navigation").call("route_points", Vector2(100.0,100.0), Vector2(900.0,800.0), Vector2(1000.0,1000.0))
		_check(gps_points.size() >= 3, "GPS must route through intermediate connected street-grid nodes rather than a straight line")
		for gps_i in range(1,gps_points.size()-1):
			var gps_delta: Vector2 = gps_points[gps_i] - gps_points[gps_i-1]
			_check(absf(gps_delta.x) < 0.01 or absf(gps_delta.y) < 0.01, "GPS street route segments must not cut diagonally across blocks")
	_check(is_instance_valid(game.get("main_menu_panel")), "cinematic full-screen main menu must be created")
	_check(is_instance_valid(game.get("pause_menu_panel")), "in-game pause menu must be created")
	_check(is_instance_valid(game.get("pause_menu_backdrop")), "pause menu must have a dimmed cinematic backdrop")
	_check(is_instance_valid(game.get("mission_select_panel")), "mission mode chapter selector must be created")
	_check(is_instance_valid(game.find_child("Military_Aircraft_Hangar", true, false)), "military base must contain a dedicated aircraft hangar")
	_check(_count_meta_nodes(game, "military_guard_watchtower") == 4, "military base must have four perimeter guard watchtowers")
	_check(is_instance_valid(game.find_child("Military_Main_Entry_Checkpoint", true, false)), "military base must have a controlled entry checkpoint")
	var military_security = game.find_child("Military_Base_Security_Director", true, false)
	_check(is_instance_valid(military_security), "military base must run its security and patrol director")
	if is_instance_valid(military_security):
		var security_audit: Dictionary = military_security.call("get_security_audit")
		_check(int(security_audit.get("guards",0)) == 4 and int(security_audit.get("barriers",0)) == 2, "military base must operate four patrol guards and two responsive barriers")
		_check(security_audit.has("investigating") and security_audit.has("pursuing") and security_audit.has("visible_intruder"), "military security AI must expose investigation, pursuit and visual detection states")
		_check(security_audit.has("squad_radio_calls") and security_audit.has("coordinated_searches"), "military guards must expose squad communication and coordinated search state")
		_check(security_audit.has("cover_decisions") and security_audit.has("guards_in_cover"), "military squad must expose geometry-aware cover selection and hold states")
		var guard_roles: Array = security_audit.get("guard_roles", [])
		_check(guard_roles.size() == 4, "military squad must assign four distinct tactical guard roles")
		var role_offsets: Array[Vector3] = []
		for guard_index in range(4):
			role_offsets.append(military_security.call("_squad_offset", guard_index, 4.0))
		_check(role_offsets[0] != role_offsets[1] and role_offsets[1] != role_offsets[2] and role_offsets[2] != role_offsets[3], "military lead, left flank, right flank and rear containment roles must use distinct tactical sectors")
	_check(is_instance_valid(game.find_child("High_Value_Reserve_Bank", true, false)), "the connected heist story must have a high-value reserve bank location")
	_check(is_instance_valid(game.find_child("Reserve_Bank_Vault_Chamber", true, false)), "the reserve bank must contain a distinct vault chamber")
	_check(_count_named_nodes(game, "MissionChapter_") == 36, "mission mode must render all thirty-six personal story chapters as selectable cards")
	var portrait_viewports: Array = game.get("mission_portrait_viewports")
	_check(portrait_viewports.size() == 3, "mission mode must render a separate 3D portrait preview for each protagonist")
	game.call("_open_main_menu_missions")
	_check(bool(game.get("mission_select_panel").visible), "main menu mission mode must open the character and chapter selector")
	_check(not bool(game.get("main_menu_panel").visible), "mission selector must replace the main menu page")
	_check(portrait_viewports.size() == 3 and portrait_viewports[0].render_target_update_mode == SubViewport.UPDATE_ONCE, "opening mission mode must render the original 3D character portrait previews")
	game.call("_close_mission_select_panel")
	_check(bool(game.get("main_menu_panel").visible), "mission selector back action must return to the main menu")
	game.call("_start_game_from_main_menu")
	game.call("_toggle_pause_menu")
	_check(bool(game.get("pause_menu_panel").visible) and bool(game.get("pause_menu_backdrop").visible), "pause action must open the full-screen pause overlay")
	_check(paused, "opening pause menu must pause gameplay")
	game.call("_toggle_pause_menu")
	_check(not bool(game.get("pause_menu_panel").visible) and not paused, "resume action must close pause overlay and unpause gameplay")
	game.call("_return_to_main_menu_from_pause")
	_check(bool(game.get("main_menu_panel").visible) and paused, "return to main menu action must restore the main menu and pause simulation")

	# Personal story mode must provide six authored chapters for each protagonist.
	_check(StoryDirector.validate_story_data(), "all three personal story arcs must contain complete cinematic dialogue and mission data")
	_check(is_instance_valid(game.get("story_dialogue_panel")), "cinematic story dialogue panel must be created in the live HUD")
	_check(_count_world_asset_instances(game, "Dhaka_Story_Evidence_Case") == 1, "personal story waypoint must display its authored 3D evidence case GLB")
	game.call("_show_story_dialogue", "STORY TEST", "A test dialogue line for the cinematic panel.")
	_check(bool(game.get("story_dialogue_panel").visible), "story dialogue panel must open on a chapter briefing")
	_check(bool(game.get("story_letterbox_top").visible) and bool(game.get("story_letterbox_bottom").visible), "story dialogue must add cinematic letterbox bars")
	_check(String(game.get("story_dialogue_text").text).contains("test dialogue"), "story dialogue panel must display the authored line")
	game.call("_close_story_dialogue")
	_check(not bool(game.get("story_dialogue_panel").visible), "story dialogue panel must close cleanly after continue")
	_check(not bool(game.get("story_letterbox_top").visible) and not bool(game.get("story_letterbox_bottom").visible), "closing story dialogue must remove cinematic letterbox bars")
	var story_mission_total := 0
	var story_arc_names: Array[String] = []
	for story_character_index in range(3):
		var story_missions: Array[Dictionary] = StoryDirector.get_missions(story_character_index, Vector3.ZERO)
		story_mission_total += story_missions.size()
		var bonus_missions: Array[Dictionary] = StoryDirector.get_bonus_missions(story_character_index, Vector3.ZERO)
		story_mission_total += bonus_missions.size()
		var major_operations: Array[Dictionary] = StoryDirector.get_major_operation_missions(story_character_index)
		story_mission_total += major_operations.size()
		_check(major_operations.size() == 3, "each protagonist must receive three medium-to-long escape and heist operations")
		for operation in major_operations:
			_check(float(operation.get("time_limit", 0.0)) >= 190.0, "major operations must allow medium or longer play sessions")
			_check((operation.get("route_points", []) as Array).size() == 5, "major operations must use five route stages")
		_check(bonus_missions.size() == 3, "each protagonist must receive three additional compact hard missions")
		for bonus_mission in bonus_missions:
			_check(String(bonus_mission.get("difficulty", "")) == "HARD", "bonus missions must be marked hard")
			_check(float(bonus_mission.get("time_limit", 0.0)) >= 105.0, "bonus missions must use short timed challenges")
			_check((bonus_mission.get("route_points", []) as Array).size() == 3, "bonus missions must have three sequential route gates")
		var arc_name := StoryDirector.get_arc_name(story_character_index)
		_check(story_missions.size() == 6, "each protagonist must have six connected story chapters")
		_check(arc_name.length() > 3, "each protagonist must have a named story arc")
		_check(not story_arc_names.has(arc_name), "each protagonist must have a distinct story arc identity")
		story_arc_names.append(arc_name)
		var seen_titles: Array[String] = []
		for chapter_index in range(story_missions.size()):
			var chapter: Dictionary = story_missions[chapter_index]
			_check(int(chapter.get("chapter", 0)) == chapter_index + 1, "personal story chapters must be sequential and start at chapter one")
			_check(int(chapter.get("reward", 0)) > 0, "every personal story chapter must award a positive reward")
			_check(not seen_titles.has(String(chapter.get("title", ""))), "chapter titles must be unique within each protagonist arc")
			seen_titles.append(String(chapter.get("title", "")))
	_check(story_mission_total == 36, "personal story mode must contain thirty-six authored chapters")
	_check(story_arc_names.size() == 3, "all three protagonists must have separate story arcs")
	var shared_finale: Array[Dictionary] = StoryDirector.get_shared_finale(Vector3.ZERO)
	_check(shared_finale.size() == 1, "all three completed arcs must unlock one shared finale chapter")
	var incomplete_arcs: Array[int] = [12, 12, 11]
	var completed_arcs: Array[int] = [12, 12, 12]
	_check(not StoryDirector.can_unlock_shared_finale(incomplete_arcs), "shared finale must stay locked until every personal arc is complete")
	_check(StoryDirector.can_unlock_shared_finale(completed_arcs), "shared finale must unlock after all three personal arcs are complete")
	_check(int(shared_finale[0]["chapter"]) == 13 and String(shared_finale[0]["title"]).length() > 5, "shared finale must have a distinct chapter identity")
	_check(bool(shared_finale[0]["requires_vehicle"]), "shared finale must use a vehicle objective")
	var driving_objectives := 0
	var on_foot_objectives := 0
	for story_character_index in range(3):
		for story_mission in StoryDirector.get_missions(story_character_index, Vector3.ZERO):
			driving_objectives += 1 if bool(story_mission["requires_vehicle"]) else 0
			on_foot_objectives += 1 if bool(story_mission["requires_on_foot"]) else 0
	_check(driving_objectives == 9 and on_foot_objectives == 9, "story chapters must mix vehicle and on-foot objectives")

	for frame_index in range(4):
		await process_frame

	# Authored world GLBs must be instantiated by the live scene, not merely generated as CI artifacts.
	var live_traffic: Array = game.get("traffic_cars")
	_check(live_traffic.size() == 10, "ten ambient traffic vehicles must spawn, including service and freight classes")
	for traffic_index in range(6):
		var traffic_node := live_traffic[traffic_index] as Node3D
		var has_authored_body := false
		for traffic_child in traffic_node.get_children():
			if traffic_child.has_meta("production_world_asset"):
				has_authored_body = true
				break
		_check(has_authored_body, "traffic vehicle %d must use its authored GLB body" % traffic_index)
	var player_suv := game.get("suv_model") as Node3D
	_check(is_instance_valid(player_suv), "the selectable player SUV must use its authored GLB model")
	if is_instance_valid(player_suv):
		_check(String(player_suv.get_meta("production_world_asset", "")) == "Traffic_SUV", "the player SUV must load the production Traffic_SUV asset")
		_check(player_suv.name == "Player_Authored_SUV", "the authored SUV must be registered as the player garage model")
		var suv_paint_found := false
		for suv_part in player_suv.find_children("*", "MeshInstance3D", true, false):
			var suv_mesh := suv_part as MeshInstance3D
			if String(suv_mesh.name).contains("Automotive_enamel") and suv_mesh.mesh != null and suv_mesh.mesh.get_surface_count() > 0:
				var suv_override := suv_mesh.get_surface_override_material(0) as StandardMaterial3D
				suv_paint_found = suv_override != null and suv_override.albedo_color.is_equal_approx(game.get("current_paint_color"))
		_check(suv_paint_found, "player SUV body paint must retain the garage paint customization")
	var live_buses: Array = game.get("city_bus_nodes")
	_check(not live_buses.is_empty(), "public transport buses must spawn")
	for bus_node in live_buses:
		var has_authored_bus := false
		for bus_child in bus_node.get_children():
			if bus_child.has_meta("production_world_asset") and String(bus_child.get_meta("production_world_asset")) == "City_Bus":
				has_authored_bus = true
				break
		_check(has_authored_bus, "city buses must use the authored full-length bus GLB")
	_check(_count_named_nodes(game, "Dhaka_Tropical_Tree") > 0, "city landscaping must instantiate the authored tropical tree GLB")
	_check(_count_named_nodes(game, "Dhaka_Street_Kiosk") >= 2, "transit hubs must instantiate the authored street kiosk GLB")
	_check(_count_named_nodes(game, "Dhaka_Apartment_Block") + _count_named_nodes(game, "Dhaka_Office_Tower") > 0, "city buildings must instantiate authored modular architecture GLBs")
	_check(_count_world_asset_instances(game, "Dhaka_Streetlight") > 0, "city roads must instantiate authored streetlight GLBs")
	_check(_count_world_asset_instances(game, "Dhaka_Traffic_Signal") == 2, "both junction traffic signals must use authored signal hardware")
	_check(_count_world_asset_instances(game, "Dhaka_Speed_Camera") > 0, "speed enforcement cameras must use authored camera hardware")
	_check(_count_world_asset_instances(game, "Dhaka_Bus_Stop") >= 6, "all transit stops must use authored shelter and bench geometry")
	_check(_count_world_asset_instances(game, "Dhaka_Street_Furniture_Kit") >= 6, "every transit stop must include authored litter-bin, bollard and planter details")
	_check(game.get_tree().get_nodes_in_group("mainland_rural_settlement").size() == 4, "the expanded mainland must retain four separate rural settlements")
	_check(_count_world_asset_instances(game, "Dhaka_Rural_Community_Hall") == 1, "north river village must use its dedicated community hall asset")
	_check(_count_world_asset_instances(game, "Dhaka_Community_Clinic") == 1, "east field village must use its dedicated community clinic asset")
	_check(_count_world_asset_instances(game, "Dhaka_Rural_School") == 1, "south market village must use its dedicated school asset")
	_check(_count_world_asset_instances(game, "Dhaka_Rural_Police_Post") == 1, "west hill village must use its dedicated police post asset")
	for settlement in game.get_tree().get_nodes_in_group("mainland_rural_settlement"):
		_check(int(settlement.get_meta("built_house_count", 0)) == 5, "each rural settlement must retain five spaced homes")
		var civic_landmarks := settlement.find_children("*", "Node3D", true, false)
		var has_civic_collision := false
		for civic_node in civic_landmarks:
			if civic_node.has_meta("settlement_civic_landmark"):
				has_civic_collision = _count_named_nodes(civic_node, "Civic_Building_Collision") == 1
				break
		_check(has_civic_collision, "each rural civic landmark must have a collision proxy")

	# Traffic law: speed camera threshold, graduated fine, cooldown and persistence.
	var traffic_script := load("res://Scripts/TrafficLawSystem.gd") as Script
	_check(traffic_script != null, "traffic law system script must load")
	if traffic_script != null:
		var traffic_law = traffic_script.new()
		_check(traffic_law.check_speed_camera(48.0, 2.0).is_empty(), "driving below the enforcement threshold must not trigger a fine")
		var first_ticket: Dictionary = traffic_law.check_speed_camera(60.0, 2.0)
		_check(int(first_ticket.get("fine", 0)) == 45, "speed camera must calculate a graduated fine for speeding")
		_check(traffic_law.check_speed_camera(70.0, 2.0).is_empty(), "camera cooldown must prevent repeated fines at the same location")
		traffic_law.tick(12.0)
		_check(not traffic_law.check_speed_camera(70.0, 2.0).is_empty(), "speed camera must enforce again after its cooldown")
		var law_save: Dictionary = traffic_law.get_save_data()
		var restored_law = traffic_script.new()
		restored_law.load_save_data(law_save)
		_check(int(restored_law.get("total_fines")) == 2, "traffic fine history must survive save/load")

	# Weather toggle: rain particles, atmosphere and clear-weather restoration.
	var weather_system: Node3D = game.get("weather_controller") as Node3D
	_check(is_instance_valid(weather_system), "weather controller must be created with the game world")
	if is_instance_valid(weather_system):
		weather_system.call("set_rain", true)
		game.set("rain_enabled", true)
		game.call("_apply_road_weather_visuals")
		var wet_road_material := game.get("city_road_material") as ShaderMaterial
		_check(wet_road_material != null and is_equal_approx(float(wet_road_material.get_shader_parameter("wetness")), 0.74), "rain mode must increase shared asphalt shader wetness")
		_check(bool(weather_system.get("rain_enabled")), "rain mode must enable when requested")
		_check(is_equal_approx(float(weather_system.call("get_traction_multiplier")), 0.78), "rain must reduce vehicle traction")
		var rain_fx: GPUParticles3D = weather_system.get("rain_particles") as GPUParticles3D
		_check(is_instance_valid(rain_fx) and rain_fx.emitting, "rain mode must emit visible rainfall particles")
		weather_system.call("set_rain", false)
		game.set("rain_enabled", false)
		game.call("_apply_road_weather_visuals")
		_check(wet_road_material != null and is_equal_approx(float(wet_road_material.get_shader_parameter("wetness")), 0.16), "clear mode must restore dry asphalt shading")
		_check(not bool(weather_system.get("rain_enabled")), "clear mode must disable rainfall")
		_check(is_equal_approx(float(weather_system.call("get_traction_multiplier")), 1.0), "clear weather must restore normal vehicle traction")
		_check(not rain_fx.emitting, "clear mode must stop rainfall particles")

	# Vehicle damage model: zone selection, severity, cooldown, wreck state and persistence.
	var damage_model_script := load("res://Scripts/VehicleDamageModel.gd") as Script
	_check(damage_model_script != null, "vehicle damage model script must load")
	if damage_model_script != null:
		var damage_model = damage_model_script.new()
		var low_impact: Dictionary = damage_model.apply_impact(Vector3(0.0, 0.2, -1.0), Vector3(0.0, 0.0, -0.8))
		_check(low_impact.is_empty(), "low-speed contact must not create a damage event")
		var front_impact: Dictionary = damage_model.apply_impact(Vector3(0.0, 0.2, -1.2), Vector3(0.0, 0.0, -20.0))
		_check(String(front_impact.get("zone", "")) == "front", "front impact must be assigned to the front damage zone")
		_check(String(damage_model.classify_zone(Vector3(0.0, 0.8, 0.0))) == "roof", "upper contact must map to the roof damage zone")
		_check(String(damage_model.classify_zone(Vector3(0.0, -0.35, 0.0))) == "underbody", "low contact must map to the underbody damage zone")
		_check(float(damage_model.component_health["front"]) < 100.0 and is_equal_approx(float(damage_model.component_health["rear"]), 100.0), "front collision must damage the front zone without damaging the rear")
		_check(damage_model.apply_impact(Vector3(1.0, 0.2, 0.0), Vector3(10.0, 0.0, 0.0)).is_empty(), "same-frame repeated contact must be blocked by the impact cooldown")
		damage_model.tick(0.30)
		var side_impact: Dictionary = damage_model.apply_impact(Vector3(0.8, 0.2, 0.0), Vector3(12.0, 0.0, 0.0))
		_check(String(side_impact.get("zone", "")) == "right_side", "side impact must be assigned to the contacted side")
		var saved_damage: Dictionary = damage_model.get_save_data()
		var restored_damage = damage_model_script.new()
		restored_damage.load_save_data(saved_damage)
		_check(is_equal_approx(float(restored_damage.component_health["front"]), float(damage_model.component_health["front"])), "component damage must survive save/load")
		for wreck_test_index in range(3):
			damage_model.tick(0.30)
			damage_model.apply_impact(Vector3(0.0, 0.5, -1.2), Vector3(0.0, 0.0, -40.0))
		_check(bool(damage_model.total_wreck), "repeated severe front impacts must eventually create a total wreck")
		var wreck_save: Dictionary = damage_model.get_save_data()
		restored_damage.load_save_data(wreck_save)
		_check(bool(restored_damage.total_wreck), "total-wreck state must survive save/load")

		_check(String(damage_model.classify_part(Vector3(-0.96, 0.70, -0.78))) == "driver_mirror", "driver-side mirror contact must classify as a mirror impact")
		_check(String(damage_model.classify_part(Vector3(0.92, 0.72, 0.35))) == "passenger_window", "passenger-side upper contact must classify as a window impact")
		_check(String(damage_model.classify_part(Vector3(-0.91, 0.15, 0.35))) == "driver_door", "driver-side mid-body contact must classify as a door impact")
		_check(String(damage_model.classify_part(Vector3(0.55, 0.30, -1.90))) == "front_right_headlamp", "front-right lamp contact must classify independently")
		_check(String(damage_model.classify_part(Vector3(0.0, 0.72, -1.0))) == "front_windshield", "front windshield contact must classify")
		_check(String(damage_model.classify_part(Vector3(0.0, 0.72, 1.0))) == "rear_windshield", "rear windshield contact must classify")
		_check(String(damage_model.classify_part(Vector3(0.92, 0.70, -0.82))) == "passenger_mirror", "passenger mirror contact must classify independently")
		_check(String(damage_model.classify_part(Vector3(-0.90, 0.72, 0.25))) == "driver_window", "driver window contact must classify")
		_check(String(damage_model.classify_part(Vector3(0.50, 0.30, 1.90))) == "rear_right_lamp", "rear-right lamp contact must classify")
		_check(String(damage_model.classify_part(Vector3(0.0, -0.25, -1.90))) == "front_bumper", "front bumper contact must classify")
		_check(String(damage_model.classify_part(Vector3(0.0, -0.25, 1.90))) == "rear_bumper", "rear bumper contact must classify")
		_check(String(damage_model.classify_part(Vector3(0.92, 0.15, 0.35))) == "passenger_door", "passenger door contact must classify")
		damage_model.reset()
		var mirror_hit: Dictionary = damage_model.apply_impact(Vector3(-0.96, 0.70, -0.78), Vector3(-15.0, 0.0, 0.0))
		_check(String(mirror_hit.get("part", "")) == "driver_mirror" and float(damage_model.part_health["driver_mirror"]) < 100.0, "mirror impact must reduce only the contacted mirror health")
		_check(is_equal_approx(float(damage_model.part_health["passenger_mirror"]), 100.0), "opposite mirror must remain undamaged")
		var part_save: Dictionary = damage_model.get_save_data()
		restored_damage.load_save_data(part_save)
		_check(is_equal_approx(float(restored_damage.part_health["driver_mirror"]), float(damage_model.part_health["driver_mirror"])), "individual part damage must survive save/load")
		_check(float(mirror_hit.get("deformation", 0.0)) > 0.0, "collision must accumulate persistent panel deformation data")
		_check(bool(mirror_hit.get("sparks", false)), "medium/high-speed metal contact must request spark feedback")
		_check(int(mirror_hit.get("debris_count", 0)) > 0, "broken mirror/glass-class impacts must provide a debris spawn count")
		_check(float(restored_damage.panel_deformation["front_left"]) > 0.0, "panel deformation data must survive save/load")
		var repair_quote: Dictionary = damage_model.get_repair_quote(["driver_mirror"])
		_check(int(repair_quote.get("total", 0)) > 0, "damaged component must produce a non-zero repair quote")
		var repaired: Dictionary = damage_model.repair_parts(["driver_mirror"])
		_check(int(repaired.get("total", 0)) == int(repair_quote.get("total", -1)), "repair must charge the quoted component price")
		_check(is_equal_approx(float(damage_model.part_health["driver_mirror"]), 100.0), "paid component repair must restore the selected part")
		_check(float(damage_model.part_health["passenger_mirror"]) == 100.0, "component repair must leave unselected parts unchanged")

	# Manual indicators, hazards and handbrake controls are functional.
	game.call("_set_turn_signal_mode", 1)
	_check(int(game.get("turn_signal_mode")) == 1, "left indicator mode must be selectable")
	game.call("_toggle_right_signal")
	_check(int(game.get("turn_signal_mode")) == 2, "right indicator must replace the previous signal")
	game.call("_toggle_hazard_lights")
	_check(int(game.get("turn_signal_mode")) == 3, "hazard lights must activate both sides")
	game.call("_toggle_hazard_lights")
	_check(int(game.get("turn_signal_mode")) == 0, "hazard lights must switch off cleanly")
	game.call("_set_handbrake", true)
	_check(bool(game.get("handbrake_pressed")), "handbrake must engage")
	game.call("_set_handbrake", false)
	_check(not bool(game.get("handbrake_pressed")), "handbrake must release")
	_check(game.find_child("HandbrakeButton", true, false) is Button, "driving HUD must expose a handbrake button")
	_check(game.find_child("SignalLeftButton", true, false) is Button, "garage controls must expose a left indicator button")
	_check(game.find_child("SignalRightButton", true, false) is Button, "garage controls must expose a right indicator button")
	_check(game.find_child("HazardLightsButton", true, false) is Button, "garage controls must expose a hazard-light button")

	# Every ambient pedestrian should use a rigged character asset when the build pipeline supplies them.
	var rigged_pedestrian_count := 0
	var rigged_pedestrian_names: Dictionary = {}
	for pedestrian_data in game.get("pedestrians"):
		var pedestrian_model := pedestrian_data.get("model") as Node3D
		if pedestrian_model != null:
			rigged_pedestrian_count += 1
			_check(bool(pedestrian_model.get_meta("production_character_glb", false)), "ambient pedestrians must use rigged GLB character models")
			_check(bool(pedestrian_model.get_meta("production_pedestrian_glb", false)), "ambient pedestrians must use dedicated NPC assets, not reused protagonist models")
			var model_name := String(pedestrian_model.name)
			_check(not rigged_pedestrian_names.has(model_name), "each ambient pedestrian must have a distinct authored 3D model")
			rigged_pedestrian_names[model_name] = true
			var pedestrian_animator := pedestrian_data.get("animator") as AnimationPlayer
			_check(pedestrian_animator != null, "rigged pedestrian must include a working animation player")
	_check(rigged_pedestrian_count == 8 and rigged_pedestrian_names.size() == 8, "all eight named city pedestrians must load distinct rigged character models in CI")

	# Pedestrian impact classification: non-graphic states scale with collision speed.
	var pedestrian_model_script := load("res://Scripts/PedestrianImpactModel.gd") as Script
	_check(pedestrian_model_script != null, "pedestrian impact model script must load")
	if pedestrian_model_script != null:
		var pedestrian_model = pedestrian_model_script.new()
		var near_miss: Dictionary = pedestrian_model.evaluate(Vector3(0.0, 0.0, 1.0))
		var minor_hit: Dictionary = pedestrian_model.evaluate(Vector3(0.0, 0.0, 4.0))
		var serious_hit: Dictionary = pedestrian_model.evaluate(Vector3(0.0, 0.0, 9.0))
		var severe_hit: Dictionary = pedestrian_model.evaluate(Vector3(0.0, 0.0, 18.0))
		var fatal_hit: Dictionary = pedestrian_model.evaluate(Vector3(0.0, 0.0, 28.0))
		_check(near_miss.is_empty(), "very low-speed pedestrian contact must not create an injury state")
		_check(String(minor_hit.get("state", "")) == "injured" and bool(minor_hit.get("emergency_required", false)), "moderate pedestrian impact must create an injury and request emergency response")
		_check(String(serious_hit.get("state", "")) == "seriously_injured", "higher-speed pedestrian impact must create a serious injury state")
		_check(String(severe_hit.get("state", "")) == "unconscious", "severe pedestrian impact must create an unconscious state")
		_check(String(fatal_hit.get("state", "")) == "fatal" and bool(fatal_hit.get("fatal", false)), "extreme pedestrian impact must record a non-graphic fatal Wasted state")

	# Runtime vehicle damage presentation must create visible, resettable marks and wreck effects.
	var damage_visual_root := game.find_child("Vehicle_Damage_Presentation", true, false) as Node3D
	_check(damage_visual_root != null, "player vehicle must build its damage presentation layer")
	var front_damage_group := game.find_child("Damage_front", true, false) as Node3D
	_check(front_damage_group != null and front_damage_group.get_child_count() == 3, "front damage zone must expose three lightweight scrape marks")
	if front_damage_group != null:
		var live_damage_model = game.get("vehicle_damage_model")
		live_damage_model.component_health["front"] = 30.0
		game.call("_update_vehicle_damage_visuals")
		var visible_scrapes := 0
		for scrape_variant in front_damage_group.get_children():
			if (scrape_variant as MeshInstance3D).visible:
				visible_scrapes += 1
		_check(visible_scrapes == 3, "severe front damage must reveal all three scrape marks")
		live_damage_model.reset()
		game.call("_update_vehicle_damage_visuals")
		var reset_scrapes := 0
		for scrape_variant in front_damage_group.get_children():
			if (scrape_variant as MeshInstance3D).visible:
				reset_scrapes += 1
		_check(reset_scrapes == 0, "repair must hide all component scrape marks")
	# Individual exterior parts must visibly disappear when their own health reaches zero.
	var driver_mirror_visual := game.find_child("DamagePart_Driver_Mirror", true, false) as MeshInstance3D
	var passenger_door_visual := game.find_child("Passenger_Door_Outer_Panel", true, false) as MeshInstance3D
	_check(driver_mirror_visual != null and passenger_door_visual != null, "procedural vehicle must expose separately addressable mirrors and doors")
	if is_instance_valid(game.get("sport_model")):
		var imported_driver_door := game.get("vehicle_door_pivot") as Node3D
		_check(imported_driver_door != null and imported_driver_door.visible, "imported sedan must keep its animated driver door visible")
	if driver_mirror_visual != null:
		var live_part_damage = game.get("vehicle_damage_model")
		live_part_damage.part_health["driver_mirror"] = 0.0
		game.call("_update_vehicle_damage_visuals")
		_check(not driver_mirror_visual.visible, "destroyed driver mirror must disappear from the vehicle")
		live_part_damage.reset()
		game.call("_update_vehicle_damage_visuals")
		_check(driver_mirror_visual.visible, "vehicle repair must restore the driver mirror visual")
	# The hinged driver door must monitor nearby bodies only while open.
	var door_area := game.get("vehicle_door_damage_area") as Area3D
	_check(door_area != null and door_area.collision_mask == 1, "driver door must have a lightweight obstacle-detection area")
	if door_area != null:
		game.call("_set_vehicle_door_open", true)
		_check(door_area.monitoring, "door obstacle detection must activate while the door is open")
		game.call("_set_vehicle_door_open", false)
		_check(not door_area.monitoring, "door obstacle detection must deactivate after the door closes")
	var wreck_fire := game.get("wreck_fire_particles") as GPUParticles3D
	var wreck_blast := game.get("wreck_blast_particles") as GPUParticles3D
	var wreck_light := game.get("wreck_fire_light") as OmniLight3D
	_check(wreck_fire != null and wreck_blast != null, "vehicle must prepare low-cost fire and one-shot blast presentation")
	game.call("_trigger_vehicle_wreck_presentation", true)
	_check(bool(game.get("wreck_presentation_started")), "total wreck must trigger its presentation exactly once")
	_check(wreck_fire != null and wreck_fire.emitting, "total wreck must activate visible fire particles")
	_check(wreck_blast != null and wreck_blast.emitting, "catastrophic wreck must activate a one-shot blast burst")
	if wreck_fire != null: wreck_fire.emitting = false
	if wreck_blast != null: wreck_blast.emitting = false
	if wreck_light != null: wreck_light.visible = false
	game.set("wreck_presentation_started", false)

	# Emergency response system must dispatch and move a lightweight ambulance unit.
	var emergency_script := load("res://Scripts/EmergencyResponseSystem.gd") as Script
	_check(emergency_script != null, "emergency response system script must load")
	if emergency_script != null:
		var emergency_system = emergency_script.new()
		root.add_child(emergency_system)
		var dispatch_ok: bool = emergency_system.dispatch({"name": "Test Pedestrian", "position": Vector3(0.0, 0.0, -12.0), "state": "injured"}, Vector3.ZERO)
		_check(dispatch_ok and emergency_system.active_units.size() == 1, "injury call must dispatch an ambulance")
		if not emergency_system.active_units.is_empty():
			var ambulance := emergency_system.active_units[0]["vehicle"] as Node3D
			var ambulance_siren := ambulance.get_node_or_null("Emergency_Siren") as AudioStreamPlayer3D
			_check(ambulance_siren != null and ambulance_siren.stream is AudioStreamWAV, "ambulance must include a generated siren audio stream")
			_check(ambulance_siren != null and ambulance_siren.playing, "ambulance siren must start automatically when dispatched")
			if ambulance_siren != null:
				var siren_stream := ambulance_siren.stream as AudioStreamWAV
				_check(siren_stream.loop_mode == AudioStreamWAV.LOOP_FORWARD and siren_stream.mix_rate == 22050, "ambulance siren must loop at a mobile-friendly sample rate")
			var ambulance_start := ambulance.global_position
			emergency_system._process(0.5)
			_check(ambulance_siren != null and ambulance_siren.playing, "ambulance siren must remain active while responding")
			_check(ambulance.global_position.distance_to(ambulance_start) > 0.1, "ambulance must travel toward the incident")
			_check(emergency_system.response_count == 1, "dispatch must increment the emergency response count")
		emergency_system.queue_free()

	var main_menu_panel := game.get("main_menu_panel") as Control
	_check(main_menu_panel != null and main_menu_panel.visible, "game must open on a visible main menu")
	_check(game.get_tree().paused, "main menu must pause world simulation until the player starts")
	game.call("_start_game_from_main_menu")
	_check(not game.get_tree().paused and not main_menu_panel.visible, "Start Free Roam must close the main menu and resume the world")

	var camera_mode_button := game.get("camera_mode_button") as Button
	_check(camera_mode_button != null, "on-foot HUD must expose a first/third-person camera switch")
	_check(not bool(game.get("first_person_mode")), "third-person camera must be the default on-foot view")
	game.call("_toggle_camera_mode")
	await process_frame
	_check(bool(game.get("first_person_mode")), "camera switch must activate first-person mode")
	var selected_character_visuals: Array = game.get("character_visuals")
	var selected_character_index := int(game.get("character_index"))
	if selected_character_visuals.size() > selected_character_index:
		_check(not (selected_character_visuals[selected_character_index] as Node3D).visible, "first-person mode must hide the full character mesh to prevent camera clipping")
	game.call("_toggle_camera_mode")
	await process_frame
	_check(not bool(game.get("first_person_mode")), "camera switch must return to third-person mode")
	if selected_character_visuals.size() > selected_character_index:
		_check((selected_character_visuals[selected_character_index] as Node3D).visible, "third-person mode must restore the selected character model")

	_check(game.find_child("FirstMissionCheckpoint", true, false) == null, "free roam must not spawn a forced city-tour checkpoint")
	var free_roam_mission_states: Array = game.get("character_mission_active")
	for mission_is_active in free_roam_mission_states:
		_check(not bool(mission_is_active), "story missions must remain inactive until the player explicitly starts one")

	var airport_terminal_glazing := game.find_child("Airport_Terminal_Glazing", true, false) as Node3D
	_check(airport_terminal_glazing != null, "airport terminal must include panoramic front glazing")
	var terminal_glass_runtime_material: Material = null
	if airport_terminal_glazing != null:
		var terminal_glass_batches: Array = airport_terminal_glazing.find_children("*", "MultiMeshInstance3D", true, false)
		_check(terminal_glass_batches.size() >= 2, "terminal glass and mullions must use batched meshes")
		var terminal_glass_batch := terminal_glass_batches[0] as MultiMeshInstance3D
		_check(terminal_glass_batch.material_override is StandardMaterial3D, "airport terminal glass must retain a tuned PBR material")
		terminal_glass_runtime_material = terminal_glass_batch.material_override
	var airport_control_tower := game.find_child("Airport_Air_Traffic_Control_Tower", true, false) as StaticBody3D
	_check(airport_control_tower != null, "airport must include a physical air traffic control tower")
	if airport_control_tower != null:
		var control_glass_batches: Array = airport_control_tower.find_children("*", "MultiMeshInstance3D", true, false)
		_check(not control_glass_batches.is_empty(), "airport control tower glazing must be batched")
		if not control_glass_batches.is_empty():
			var control_glass_batch := control_glass_batches[0] as MultiMeshInstance3D
			_check(control_glass_batch.material_override == terminal_glass_runtime_material, "airport terminal and control tower must share the same tuned glass resource")
	var airport_taxiway := game.find_child("Airport_Taxiway_And_Apron", true, false) as Node3D
	_check(airport_taxiway != null, "airport must include a connected taxiway and aircraft apron")
	var runway_lights := game.find_child("Airport_Runway_Edge_Lights", true, false) as Node3D
	_check(runway_lights != null, "airport runway edge lights must exist")
	if runway_lights != null:
		var runway_batches: Array = runway_lights.find_children("*", "MultiMeshInstance3D", true, false)
		_check(not runway_batches.is_empty(), "runway edge lights must be batched for mobile rendering")
	var civic_plaza := game.find_child("Metro_Core_Civic_Plaza", true, false) as Node3D
	_check(civic_plaza != null, "Metro Core civic plaza skyline landmark must exist")
	if civic_plaza != null:
		_check(is_equal_approx(civic_plaza.position.x, -60.0), "civic plaza must sit clear of the northern arterial road")
	if civic_plaza != null:
		_check(civic_plaza.find_child("Civic_Tower_West", true, false) != null, "west civic tower must exist")
		_check(civic_plaza.find_child("Civic_Tower_East", true, false) != null, "east civic tower must exist")
		for tower_name in ["Civic_Tower_West", "Civic_Tower_East"]:
			var tower_node := civic_plaza.find_child(tower_name, true, false) as StaticBody3D
			_check(tower_node != null, tower_name + " must have a physical building body")
			if tower_node != null:
				var tower_meshes: Array = tower_node.find_children("*", "MeshInstance3D", true, false)
				_check(not tower_meshes.is_empty(), tower_name + " must contain visible geometry")
				var tower_collisions: Array = tower_node.find_children("*", "CollisionShape3D", true, false)
				_check(not tower_collisions.is_empty(), tower_name + " must have a collision volume")
				var facade_batches: Array = tower_node.find_children("*", "MultiMeshInstance3D", true, false)
				_check(facade_batches.size() >= 5, tower_name + " must batch glass, side glass, mullions and floor bands")
	var generated_city_buildings: Array = game.find_children("*", "StaticBody3D", true, false)
	var apartment_count := 0
	var commercial_count := 0
	for generated_building in generated_city_buildings:
		if generated_building.name == "City_Apartment_Building":
			apartment_count += 1
		elif generated_building.name == "Commercial_Building":
			commercial_count += 1
	_check(apartment_count > 0 and commercial_count > 0, "Metro Core must generate both apartment and commercial building types")
	var sample_city_building := game.find_child("City_Apartment_Building", true, false) as StaticBody3D
	_check(sample_city_building != null, "Metro Core must include a procedural apartment building")
	if sample_city_building != null:
		var authored_apartment := sample_city_building.find_child("Dhaka_Apartment_Block", true, false) as Node3D
		if authored_apartment != null:
			var apartment_meshes: Array = authored_apartment.find_children("*", "MeshInstance3D", true, false)
			_check(apartment_meshes.size() >= 4, "authored apartment block must include detailed windows, balconies, AC units and rooftop equipment")
		else:
			var rear_windows := sample_city_building.find_child("RearFacadeWindows", true, false) as MultiMeshInstance3D
			var rear_verticals := sample_city_building.find_child("RearFacadeVerticalFrames", true, false) as MultiMeshInstance3D
			var rear_horizontals := sample_city_building.find_child("RearFacadeHorizontalFrames", true, false) as MultiMeshInstance3D
			var side_verticals := sample_city_building.find_child("SideFacadeVerticalFrames", true, false) as MultiMeshInstance3D
			var side_horizontals := sample_city_building.find_child("SideFacadeHorizontalFrames", true, false) as MultiMeshInstance3D
			_check(rear_windows != null and rear_windows.multimesh != null and rear_windows.multimesh.instance_count >= 3, "apartment rear facade must include batched glass windows")
			_check(rear_verticals != null and rear_horizontals != null, "apartment rear facade must include window framing")
			_check(side_verticals != null and side_horizontals != null, "apartment side facades must include window framing")
	var enterable_shop := game.find_child("Shop_Building", true, false) as StaticBody3D
	_check(enterable_shop != null, "starter block must include its enterable shop")
	if enterable_shop != null:
		var streetfront_details := enterable_shop.find_child("Shop_Streetfront_Details", true, false) as Node3D
		_check(streetfront_details != null, "enterable shop must have a detailed streetfront")
		if streetfront_details != null:
			var shopfront_meshes: Array = streetfront_details.find_children("*", "MeshInstance3D", true, false)
			_check(shopfront_meshes.size() >= 20, "shop awning, pillars and display glazing must be built from visible meshes")
	var cinema_frontage := game.find_child("Cinema_Frontage_Details", true, false) as Node3D
	_check(cinema_frontage != null, "cinema must include a detailed street entrance and marquee")
	if cinema_frontage != null:
		var cinema_doors := cinema_frontage.find_child("Cinema_Entrance_Glazing", true, false) as MultiMeshInstance3D
		var cinema_leds := cinema_frontage.find_child("Cinema_Marquee_LED_Border", true, false) as MultiMeshInstance3D
		_check(cinema_doors != null and cinema_doors.multimesh != null and cinema_doors.multimesh.instance_count == 3, "cinema must include three batched glass entrance doors")
		_check(cinema_leds != null and cinema_leds.multimesh != null and cinema_leds.multimesh.instance_count == 19, "cinema marquee must include nineteen emissive LED bulbs")
	for stop_index in range(1, 5):
		var bus_stop := game.find_child("City_Bus_Stop_%02d" % stop_index, true, false) as Node3D
		_check(bus_stop != null, "all four Metro Core bus shelters must exist")
		if bus_stop != null:
			var shelter_collisions: Array = bus_stop.find_children("*", "CollisionShape3D", true, false)
			_check(shelter_collisions.size() >= 5, "bus shelter posts and bench must have physical collision")
	var mall_collision := game.find_child("Mall_Main_Building_Collision", true, false) as StaticBody3D
	var cinema_collision := game.find_child("Cinema_Main_Building_Collision", true, false) as StaticBody3D
	var stadium_collision := game.find_child("Stadium_Bowl_Collision", true, false) as StaticBody3D
	_check(mall_collision != null and not mall_collision.find_children("*", "CollisionShape3D", true, false).is_empty(), "mall main building must block vehicle and player movement")
	_check(cinema_collision != null and not cinema_collision.find_children("*", "CollisionShape3D", true, false).is_empty(), "cinema main building must have a physical collision volume")
	_check(stadium_collision != null and not stadium_collision.find_children("*", "CollisionShape3D", true, false).is_empty(), "stadium bowl must have a physical collision volume")
	var city_mall := game.find_child("Metro_Core_Grand_City_Mall", true, false) as Node3D
	_check(city_mall != null, "Metro Core must include the Grand City Mall landmark")
	if city_mall != null:
		var mall_glazing := city_mall.find_child("Mall_Front_Glazing", true, false) as MultiMeshInstance3D
		var mall_vertical_frames := city_mall.find_child("Mall_Vertical_Mullions", true, false) as MultiMeshInstance3D
		var mall_transoms := city_mall.find_child("Mall_Horizontal_Transoms", true, false) as MultiMeshInstance3D
		var mall_leds := city_mall.find_child("Mall_Entrance_LED_Downlights", true, false) as MultiMeshInstance3D
		_check(mall_glazing != null and mall_glazing.multimesh != null and mall_glazing.multimesh.instance_count == 21, "mall front glazing must batch all 21 window panes")
		_check(mall_vertical_frames != null and mall_transoms != null, "mall glazing must have vertical and horizontal architectural frames")
		_check(mall_leds != null and mall_leds.multimesh != null and mall_leds.multimesh.instance_count == 9, "mall entrance must include nine batched emissive downlights")
	var stadium_pitch := game.find_child("Stadium_Pitch_Details", true, false) as Node3D
	_check(stadium_pitch != null, "stadium must include detailed playable-looking pitch markings")
	if stadium_pitch != null:
		_check(stadium_pitch.find_child("West_Goal_Frame", true, false) != null, "stadium west goal frame must exist")
		_check(stadium_pitch.find_child("East_Goal_Frame", true, false) != null, "stadium east goal frame must exist")
		var pitch_circle := stadium_pitch.find_child("Pitch_Centre_Circle", true, false) as MultiMeshInstance3D
		_check(pitch_circle != null and pitch_circle.multimesh != null and pitch_circle.multimesh.instance_count == 8, "stadium centre circle must use batched line segments")
		var stadium_leds := game.find_child("Stadium_Floodlight_LED_Banks", true, false) as MultiMeshInstance3D
		_check(stadium_leds != null and stadium_leds.multimesh != null and stadium_leds.multimesh.instance_count == 12, "stadium floodlights must use emissive batched LED fixtures")
	_check(is_instance_valid(game.get("player")), "player character must be created")
	var marcus_model := game.find_child("Marcus_Original_Model", true, false) as Node3D
	var felix_model := game.find_child("Felix_Original_Model", true, false) as Node3D
	var damian_model := game.find_child("Damian_Original_Model", true, false) as Node3D
	_check(marcus_model != null and felix_model != null and damian_model != null, "all three original protagonist visual models must be instantiated")
	for hero_model in [marcus_model, felix_model, damian_model]:
		if hero_model != null:
			if bool(hero_model.get_meta("production_character_glb", false)):
				_check(hero_model.find_child("Face_Jaw", true, false) != null, "each rigged protagonist must include a shaped jaw mesh")
				_check(hero_model.find_child("Face_Nose_Bridge", true, false) != null, "each rigged protagonist must include a separate nose bridge mesh")
				_check(hero_model.find_child("Body_Neck", true, false) != null, "each rigged protagonist must include a neck mesh")
				var mouth_blend_mesh := hero_model.find_child("Face_Mouth_Cavity", true, false) as MeshInstance3D
				if mouth_blend_mesh != null:
					print("MOUTH_BLEND_DEBUG ", hero_model.name, " node=", mouth_blend_mesh.get_class(), " mesh=", mouth_blend_mesh.mesh.get_class() if mouth_blend_mesh.mesh != null else "null", " shapes=", (mouth_blend_mesh.mesh as ArrayMesh).get_blend_shape_count() if mouth_blend_mesh.mesh is ArrayMesh else -1)
				_check(mouth_blend_mesh != null and mouth_blend_mesh.mesh is ArrayMesh and (mouth_blend_mesh.mesh as ArrayMesh).get_blend_shape_count() >= 6, "each rigged protagonist must export authored viseme, smile and jaw blend shapes")
				_check(live_character_performance.call("set_viseme", hero_model, "viseme_a", 0.7), "dialogue director must accept an explicit phoneme-viseme timeline key for each protagonist")
				_check(_count_named_nodes(hero_model, "Face_Iris_") == 2 and _count_named_nodes(hero_model, "Face_Pupil_") == 2, "each rigged protagonist must have separately modelled irises and pupils")
				_check(_count_named_nodes(hero_model, "Face_Eyebrow_") == 2, "each rigged protagonist must have two shaped eyebrow meshes")
				_check(_count_named_nodes(hero_model, "Hand_Finger_") == 16 and _count_named_nodes(hero_model, "Hand_Thumb_") == 4, "each rigged protagonist must have eight fingers and two thumbs, each represented by proximal and distal phalange meshes")
				_check(_count_named_nodes(hero_model, "Jacket_Chest_Pocket_") == 2, "each rigged protagonist must have two jacket chest pockets")
				_check(_count_named_nodes(hero_model, "Shoes_Lace_") == 6, "each rigged protagonist must have detailed shoe laces")
				var imported_animators: Array = hero_model.find_children("*", "AnimationPlayer", true, false)
				_check(not imported_animators.is_empty(), "each rigged protagonist must include an AnimationPlayer")
				if not imported_animators.is_empty():
					var protagonist_animator := imported_animators[0] as AnimationPlayer
					_check(protagonist_animator.is_playing(), "each rigged protagonist must start its idle animation")
					var protagonist_clips: PackedStringArray = protagonist_animator.get_animation_list()
					var has_idle_clip := false
					var has_walk_clip := false
					var has_run_clip := false
					for clip_name in protagonist_clips:
						var clip_lower := String(clip_name).to_lower()
						has_idle_clip = has_idle_clip or clip_lower.contains("idle")
						has_walk_clip = has_walk_clip or clip_lower.contains("walk")
						has_run_clip = has_run_clip or clip_lower.contains("run")
					_check(has_idle_clip and has_walk_clip and has_run_clip, "each rigged protagonist must include idle, walk and run animation clips")
			else:
				_check(hero_model.find_child("Face_Jaw_Structure", true, false) != null, "each procedural protagonist must include a shaped jaw mesh")
				_check(hero_model.find_child("Face_Nose_Bridge", true, false) != null, "each procedural protagonist must include a separate nose bridge mesh")
				_check(hero_model.find_child("Anatomical_Neck", true, false) != null, "each procedural protagonist must include a neck mesh")
				_check(hero_model.find_child("Shoe_Rubber_Sole", true, false) != null, "each procedural protagonist must include layered shoe soles")
				_check(_count_named_nodes(hero_model, "Face_Iris") == 2 and _count_named_nodes(hero_model, "Face_Pupil") == 2, "each procedural protagonist must have separately modelled irises and pupils")
				_check(_count_named_nodes(hero_model, "Face_Brow_Ridge") == 2, "each procedural protagonist must have two shaped eyebrow ridges")
				_check(_count_named_nodes(hero_model, "Hand_Finger_") == 8 and _count_named_nodes(hero_model, "Hand_Thumb") == 2, "each procedural protagonist must have eight fingers and two thumbs")
				_check(_count_named_nodes(hero_model, "Jacket_Chest_Pocket") == 2, "each procedural protagonist must have two jacket chest pockets")
				_check(_count_named_nodes(hero_model, "Shoe_Lace") == 6, "each procedural protagonist must have detailed shoe laces")
	var outfit_buttons := game.find_children("*", "Button", true, false)
	var wardrobe_found := false
	for outfit_button in outfit_buttons:
		if String((outfit_button as Button).text).begins_with("OUTFIT:"):
			wardrobe_found = true
	_check(wardrobe_found, "on-foot wardrobe must expose selectable outfit presets")
	if marcus_model != null and felix_model != null and damian_model != null:
		_check(marcus_model.find_children("*", "MeshInstance3D", true, false).size() >= 20 and felix_model.find_children("*", "MeshInstance3D", true, false).size() >= 20 and damian_model.find_children("*", "MeshInstance3D", true, false).size() >= 20, "each protagonist must contain a detailed multi-part visual mesh")
		_check(marcus_model.visible or felix_model.visible or damian_model.visible, "the selected protagonist visual must be visible")
		if bool(marcus_model.get_meta("production_character_glb", false)):
			var jacket_meshes := 0
			var pants_meshes := 0
			for imported_part in marcus_model.find_children("*", "MeshInstance3D", true, false):
				var imported_name := String(imported_part.name)
				if imported_name.begins_with("Jacket_"):
					jacket_meshes += 1
				elif imported_name.begins_with("Pants_"):
					pants_meshes += 1
			_check(jacket_meshes >= 6 and pants_meshes >= 4, "rigged character GLB must expose jacket and trouser meshes to the wardrobe")
			var imported_face := marcus_model.find_child("Face_Jaw", true, false) as MeshInstance3D
			var imported_face_material: Material = imported_face.get_active_material(0) if imported_face != null else null
			_check(imported_face_material != null, "rigged protagonist face must have its own skin material")
			game.call("_cycle_character_outfit")
			var imported_face_after: Material = imported_face.get_active_material(0) if imported_face != null else null
			_check(imported_face_after == imported_face_material, "changing a rigged character outfit must not recolor the face")
			var active_character_animators: Array = marcus_model.find_children("*", "AnimationPlayer", true, false)
			if not active_character_animators.is_empty():
				var active_animator := active_character_animators[0] as AnimationPlayer
				var moving_player := game.get("player") as CharacterBody3D
				game.set("character_index", 0)
				marcus_model.visible = true
				felix_model.visible = false
				damian_model.visible = false
				game.set("driving", false)
				game.set("run_pressed", false)
				moving_player.velocity = Vector3.ZERO
				game.call("_update_character_animation_state", 0.12)
				_check(String(active_animator.current_animation).to_lower().contains("idle"), "standing still must select the idle animation")
				moving_player.velocity = Vector3(2.0, 0.0, 0.0)
				game.call("_update_character_animation_state", 0.12)
				_check(String(active_animator.current_animation).to_lower().contains("walk"), "walking movement must select the walk cycle")
				game.set("run_pressed", true)
				game.set("stamina", 100.0)
				moving_player.velocity = Vector3(7.0, 0.0, 0.0)
				game.call("_update_character_animation_state", 0.12)
				_check(String(active_animator.current_animation).to_lower().contains("run"), "sprinting must select the run cycle")
				moving_player.velocity = Vector3.ZERO
				game.set("run_pressed", false)
				game.call("_update_character_animation_state", 0.12)
		else:
			var clothing_parts := 0
			var untagged_face_material: Material = null
			for model_part in marcus_model.get_children():
				if model_part is MeshInstance3D:
					var mesh_part := model_part as MeshInstance3D
					if mesh_part.has_meta("outfit_category"):
						clothing_parts += 1
					elif is_equal_approx(mesh_part.position.y, 0.98):
						untagged_face_material = mesh_part.material_override
			_check(clothing_parts >= 6, "wardrobe must tag jacket, shirt and trouser meshes explicitly")
			_check(untagged_face_material != null, "protagonist face must remain outside wardrobe material groups")
			game.call("_cycle_character_outfit")
			var face_material_after: Material = null
			for model_part in marcus_model.get_children():
				if model_part is MeshInstance3D and is_equal_approx((model_part as MeshInstance3D).position.y, 0.98):
					face_material_after = (model_part as MeshInstance3D).material_override
			_check(face_material_after == untagged_face_material, "changing an outfit must not recolor the protagonist's face")
	_check(is_instance_valid(game.get("car")), "player vehicle must be created")
	var idle_visuals: Array = game.get("character_visuals")
	_check(idle_visuals.size() == 3, "all three protagonists must be available to the idle pose system")
	if idle_visuals.size() == 3:
		game.set("driving", false)
		game.set("character_idle_clock", 0.0)
		var idle_base_position: Vector3 = (idle_visuals[0] as Node3D).get_meta("idle_base_position")
		var idle_base_rotation: Vector3 = (idle_visuals[0] as Node3D).get_meta("idle_base_rotation")
		game.call("_update_character_idle_poses", 0.5)
		var idle_bob := absf((idle_visuals[0] as Node3D).position.y - idle_base_position.y)
		_check(idle_bob > 0.001 and idle_bob <= 0.0121, "protagonist idle pose must apply a subtle breathing bob")
		game.set("driving", true)
		game.call("_update_character_idle_poses", 0.1)
		_check((idle_visuals[0] as Node3D).position == idle_base_position and (idle_visuals[0] as Node3D).rotation == idle_base_rotation, "protagonist idle sway must reset while driving")
		game.set("driving", false)
	var production_sedan_path := "res://Assets/DhakaVelocity_Super3D_SportSedan_Optimized.glb"
	var has_sedan_glb := ResourceLoader.exists(production_sedan_path)
	_check(has_sedan_glb, "optimized production sport sedan GLB must be committed in Assets")
	var imported_sedan := game.get("sport_model") as Node3D
	var used_sedan_fixture := false
	if not has_sedan_glb and ResourceLoader.exists("res://Tests/Fixtures/SedanImportFixture.glb"):
		var fixture_scene := load("res://Tests/Fixtures/SedanImportFixture.glb") as PackedScene
		if fixture_scene != null:
			imported_sedan = fixture_scene.instantiate() as Node3D
			if imported_sedan != null:
				game.add_child(imported_sedan)
				game.set("sport_model", imported_sedan)
				game.call("_prepare_imported_sedan_wheels", imported_sedan)
				game.call("_setup_imported_sedan_lighting", imported_sedan)
				game.call("_setup_imported_sedan_cabin", imported_sedan)
				game.call("_apply_imported_sedan_paint")
				used_sedan_fixture = true
	_check(not used_sedan_fixture, "CI must exercise the committed production sedan GLB, not the fallback fixture")
	if has_sedan_glb or used_sedan_fixture:
		_check(imported_sedan != null, "sport sedan GLB or test fixture must instantiate")
		if imported_sedan != null:
			if not used_sedan_fixture:
				_check(is_equal_approx(imported_sedan.scale.x, 1.0), "sport sedan GLB must retain its realistic source scale")
				_check(is_equal_approx(imported_sedan.position.y, -0.53) and is_equal_approx(imported_sedan.position.z, 0.05), "sport sedan GLB must align its tyre bottoms and chassis centre to ground")
			var imported_meshes := imported_sedan.find_children("*", "MeshInstance3D", true, false)
			_check(imported_meshes.size() >= (12 if used_sedan_fixture else 20), "sport sedan GLB must import its separate body, cabin, wheel and detail meshes")
			_check(imported_sedan.find_child("Dashboard", true, false) != null, "sport sedan GLB must include its own dashboard geometry")
			_check(imported_sedan.find_child("Cabin_Steering_Wheel", true, false) != null, "imported sedan cockpit must include a steering wheel")
			_check(imported_sedan.find_child("Cabin_Infotainment_Display", true, false) != null, "imported sedan cockpit must include an infotainment display")
			_check(imported_sedan.find_child("Cabin_Gear_Selector_Knob", true, false) != null, "imported sedan cockpit must include a gear selector")
			_check(imported_sedan.find_child("Rear wing", true, false) != null, "sport sedan GLB must include its rear wing geometry")
			var imported_body_panel := imported_sedan.find_child("Sculpted body shell", true, false) as MeshInstance3D
			_check(imported_body_panel != null and imported_body_panel.material_override == null, "imported sedan body must not replace its original textured material with a blanket shader")
			if imported_body_panel != null and imported_body_panel.mesh != null:
				var saved_paint_color: Color = game.get("current_paint_color")
				var saved_finish_index := int(game.get("finish_index"))
				var test_paint_color := Color(0.78, 0.06, 0.08)
				game.set("current_paint_color", test_paint_color)
				game.set("finish_index", 2)
				game.call("_refresh_car_paint")
				var updated_paint_material := imported_body_panel.get_surface_override_material(0) as StandardMaterial3D
				_check(updated_paint_material != null and updated_paint_material.albedo_color.is_equal_approx(test_paint_color), "garage paint selection must tint imported sedan body panels without replacing their texture")
				_check(updated_paint_material != null and is_equal_approx(updated_paint_material.metallic, 0.92), "garage finish selection must update imported sedan metallic paint")
				game.set("current_paint_color", saved_paint_color)
				game.set("finish_index", saved_finish_index)
				game.call("_refresh_car_paint")
			_check(_count_named_nodes(imported_sedan, "Rubber performance tire") == 4, "sport sedan GLB must duplicate its source tyre mesh to all four corners")
			_check(_count_named_nodes(imported_sedan, "GLB_Wheel_Pivot_") == 4, "sport sedan GLB must have four independent wheel pivots")
			var imported_body := imported_sedan.find_child("Sculpted body shell", true, false) as MeshInstance3D
			if imported_body == null:
				imported_body = imported_sedan.find_child("Body", true, false) as MeshInstance3D
			_check(imported_body != null, "imported sport sedan must expose its main body shell")
			if imported_body != null:
				var imported_body_material := imported_body.get_active_material(0) as StandardMaterial3D
				var selected_paint: Color = game.get("current_paint_color")
				_check(imported_body_material != null and imported_body_material.albedo_color.is_equal_approx(selected_paint), "main imported body shell must receive the selected paint without losing its authored material")
			var imported_wheel_pivots: Array = imported_sedan.get_meta("glb_wheel_pivots", [])
			_check(imported_wheel_pivots.size() == 4, "all four imported sedan wheel pivots must be registered")
			if imported_wheel_pivots.size() == 4:
				game.set("selected_suv", false)
				game.set("driving", true)
				game.set("speed", 10.0)
				game.set("steer_input", -1.0)
				game.call("_update_imported_sedan_wheels", 0.1)
				_check((imported_wheel_pivots[0] as Node3D).rotation.x < 0.0, "imported sedan wheels must spin while driving")
				_check((imported_wheel_pivots[0] as Node3D).rotation.y > 0.0, "front imported sedan wheels must steer with left input")
				_check(is_zero_approx((imported_wheel_pivots[2] as Node3D).rotation.y), "rear imported sedan wheels must not steer")
				var imported_steering_wheel := imported_sedan.find_child("Cabin_Steering_Wheel", true, false) as Node3D
				_check(imported_steering_wheel != null and imported_steering_wheel.rotation.z > 0.0, "imported sedan cockpit steering wheel must turn with steering input")
				game.set("driving", false)
				game.set("speed", 0.0)
				game.set("steer_input", 0.0)
			var imported_spotlights: Array = []
			for light_node in imported_sedan.find_children("*", "SpotLight3D", true, false):
				if String(light_node.name).begins_with("Imported_Sedan_Headlight_Spot_"):
					imported_spotlights.append(light_node)
			_check(imported_spotlights.size() == 2, "imported sedan must have two dynamic forward spotlights")
			game.set("headlights_enabled", false)
			game.call("_toggle_headlights")
			if imported_spotlights.size() == 2:
				_check((imported_spotlights[0] as SpotLight3D).visible and (imported_spotlights[1] as SpotLight3D).visible, "imported sedan spotlights must switch on with the headlight control")
			game.call("_toggle_headlights")
			game.call("_update_brake_lights", true)
			var imported_rear_lamp := imported_sedan.find_child("Rear LED lamp", true, false) as MeshInstance3D
			var imported_brake_material := imported_rear_lamp.material_override as StandardMaterial3D if imported_rear_lamp != null else null
			_check(imported_brake_material != null and is_equal_approx(imported_brake_material.emission_energy_multiplier, 2.2), "imported sedan rear LED must brighten under braking")
			game.call("_update_brake_lights", false)
			game.call("_update_reverse_lights", true)
			var imported_reverse_lamps := _count_named_nodes(imported_sedan, "Imported_Sedan_Reverse_Lamp_")
			var imported_reverse_lamp := imported_sedan.find_child("Imported_Sedan_Reverse_Lamp_L", true, false) as MeshInstance3D
			_check(imported_reverse_lamps == 2 and imported_reverse_lamp != null and imported_reverse_lamp.material_override != null, "imported sedan must expose two reverse lamps")
			game.call("_update_reverse_lights", false)
			game.set("steer_input", -1.0)
			game.set("speed", 10.0)
			game.set("signal_blink_timer", 0.0)
			game.call("_update_turn_signals", 0.1)
			var imported_turn_signals: Array = []
			for signal_node in imported_sedan.find_children("*", "MeshInstance3D", true, false):
				if String(signal_node.name).begins_with("Imported_Sedan_Turn_Signal_"):
					imported_turn_signals.append(signal_node)
			var imported_left_signal_on := false
			for signal_node in imported_turn_signals:
				var signal_mesh := signal_node as MeshInstance3D
				var signal_material := signal_mesh.material_override as StandardMaterial3D
				if signal_mesh.position.x < 0.0 and signal_material != null and is_equal_approx(signal_material.emission_energy_multiplier, 2.0):
					imported_left_signal_on = true
			_check(imported_turn_signals.size() == 4 and imported_left_signal_on, "imported sedan turn signals must blink on the selected side")
			game.set("steer_input", 0.0)
			game.set("speed", 0.0)
	if used_sedan_fixture:
		imported_sedan.visible = false
		game.set("sport_model", null)
	var sculpted_sport_body := game.get("car_paint") as MeshInstance3D
	var sculpted_suv_body := game.get("suv_paint") as MeshInstance3D
	_check(sculpted_sport_body != null and sculpted_sport_body.mesh is ArrayMesh, "sport car shell must use a custom chamfered mesh instead of a primitive box")
	_check(sculpted_suv_body != null and sculpted_suv_body.mesh is ArrayMesh, "SUV shell must use a custom chamfered mesh instead of a primitive box")
	if sculpted_sport_body != null and sculpted_sport_body.mesh is ArrayMesh:
		_check((sculpted_sport_body.mesh as ArrayMesh).get_surface_count() == 1, "sport car chamfered body must have a committed mesh surface")
	var player_car_body := game.get("car") as Node3D
	_check(_count_named_nodes(player_car_body, "Body_Fender_Flare_") == 8, "sport car and alternate SUV must each have four curved wheel-arch fender volumes")
	_check(_count_named_nodes(player_car_body, "Front_Grille_Horizontal_Slat") == 10, "sport car and alternate SUV must each have five front grille slats")
	_check(_count_named_nodes(player_car_body, "Sport_Front_Fender_Vent") == 2, "sport car must have two sculpted front-fender vents")
	var suv_body := player_car_body.find_child("MetroSUV", true, false) as Node3D
	_check(suv_body != null and _count_named_nodes(suv_body, "Body_Fender_Flare_") == 4, "SUV must have four curved wheel-arch fender volumes")
	_check(suv_body != null and _count_named_nodes(suv_body, "SUV_Roof_Rail") == 2, "SUV must have a pair of roof rails")
	_check(_count_named_nodes(player_car_body, "Cabin_Dashboard") == 2, "both selectable vehicles must include a separate dashboard")
	var selectable_sedan := game.get("sport_model") as Node3D
	var sedan_steering_wheel := selectable_sedan.find_child("Cabin_Steering_Wheel", true, false) as MeshInstance3D if selectable_sedan != null else null
	var suv_steering_wheel := suv_body.find_child("Cabin_Steering_Wheel", true, false) as MeshInstance3D if suv_body != null else null
	_check(sedan_steering_wheel != null and sedan_steering_wheel.mesh != null, "imported sport sedan must have a separate visible steering wheel mesh")
	_check(suv_steering_wheel != null and suv_steering_wheel.mesh != null, "alternate SUV must have a separate visible steering wheel mesh")
	_check(_count_named_nodes(player_car_body, "Cabin_Front_Seat_Cushion") == 4, "both selectable vehicles must include two front seat cushions")
	_check(_count_named_nodes(player_car_body, "Cabin_Front_Seat_Headrest") == 4, "both selectable vehicles must include two front seat headrests")
	_check(_count_named_nodes(player_car_body, "Cabin_Rear_Seat_Cushion") == 2, "both selectable vehicles must include a rear passenger bench")
	_check(_count_named_nodes(player_car_body, "Cabin_Inner_Door_Card") == 4, "both selectable vehicles must include inner door cards")
	_check(_count_named_nodes(player_car_body, "Vehicle_LED_Projector") == 8, "both selectable vehicles must include four LED projector elements each")
	_check(_count_named_nodes(player_car_body, "Vehicle_Daytime_Running_Light") == 4, "both selectable vehicles must include paired daytime running light strips")
	_check(_count_named_nodes(player_car_body, "Vehicle_Rear_LED_Signature") == 12, "both selectable vehicles must include layered rear LED light signatures")
	var driver_door := game.find_child("Player_Vehicle_Driver_Door_Hinge", true, false) as Node3D
	_check(driver_door != null, "player vehicle must include an animated driver-side door hinge")
	if driver_door != null:
		_check(driver_door.find_child("Driver_Door_Outer_Panel", true, false) != null, "driver door must have a visible outer panel")
		_check(driver_door.find_child("Driver_Door_Window", true, false) != null, "driver door must include window glazing")
	var vehicle_action_button := game.get("enter_exit_button") as Button
	_check(vehicle_action_button != null, "player vehicle enter/exit interaction button must exist")
	if vehicle_action_button != null:
		_check(String(vehicle_action_button.text).begins_with("ENTER"), "vehicle interaction button must start in the on-foot enter state")
	_check(float(game.get("vehicle_interaction_range")) >= 5.0, "vehicle interaction prompt must be reachable from a practical walking distance")
	_check(vehicle_action_button.visible, "vehicle enter prompt must appear when the player is near the car")
	var saved_player_position: Vector3 = game.get("player").global_position
	(game.get("player") as Node3D).global_position = Vector3(1000.0, 0.0, 1000.0)
	game.call("_refresh_interaction_proximity")
	_check(not vehicle_action_button.visible, "vehicle enter prompt must hide when the player is far away")
	(game.get("player") as Node3D).global_position = saved_player_position
	game.call("_refresh_interaction_proximity")
	_check(vehicle_action_button.visible, "vehicle enter prompt must return when the player comes back near the car")
	var steering_buttons: Array = game.get("steering_buttons")
	_check(steering_buttons.size() == 2, "two touch steering buttons must exist")
	var drive_buttons: Array = game.get("vehicle_buttons")
	_check(drive_buttons.size() >= 8, "accelerator, brake, reverse and secondary driving controls must exist")
	if drive_buttons.size() >= 5:
		var accelerator := drive_buttons[2] as Control
		var brake_control := drive_buttons[4] as Control
		_check(accelerator.size.x >= 88.0 and accelerator.size.y >= 88.0, "accelerator must be a large thumb-friendly control")
		_check(brake_control.size.x >= 68.0 and brake_control.size.y >= 68.0, "brake must be a thumb-friendly control")
	game.call("_press_left")
	_check(is_equal_approx(float(game.get("steer_input")), -1.0), "left steering button must steer left")
	game.call("_press_right")
	_check(is_equal_approx(float(game.get("steer_input")), 0.0), "opposite simultaneous steering touches must cancel")
	game.call("_release_left")
	_check(is_equal_approx(float(game.get("steer_input")), 1.0), "releasing left must preserve held right steering")
	game.call("_release_right")
	_check(is_equal_approx(float(game.get("steer_input")), 0.0), "releasing both steering buttons must center steering")
	_check(is_instance_valid(game.get("camera")), "third-person camera must be created")
	_check(game.has_method("_refresh_interaction_proximity"), "nearby interaction checks must use a dedicated refresh function")
	_check(game.get_node_or_null("Velocity/Dhaka_Street_Motorcycle") != null, "player motorcycle visual must be created")
	_check(game.get_node_or_null("Velocity/Dhaka_Street_Motorcycle/Motorcycle_Rider") != null, "motorcycle must include a rider silhouette")
	_check(game.get("bike_wheel_pivots").size() == 2, "motorcycle must have two rolling wheel pivots")
	game.set("player", game.get("car"))
	game.set("bike_selected", false)
	game.set("selected_suv", true)
	game.call("_cycle_vehicle_model")
	_check(bool(game.get("bike_selected")) and bool(game.get("bike_visual").visible), "garage must select and show the motorcycle after the SUV")
	_check(not bool(game.get("suv_visual").visible), "motorcycle selection must hide the SUV body")
	game.call("_cycle_vehicle_model")
	_check(not bool(game.get("bike_selected")) and not bool(game.get("selected_suv")), "cycling after motorcycle must return to sport sedan")
	_check(bool(game.get("sport_model").visible) or bool(game.get("car_paint").visible), "sport sedan visuals must return after leaving motorcycle selection")
	game.set("interaction_proximity_refresh", 0.14)
	game.call("_process", 0.02)
	_check(is_zero_approx(float(game.get("interaction_proximity_refresh"))), "nearby interaction scans must refresh on the 0.15-second interval instead of every rendered frame")

	var traffic: Array = game.get("traffic_cars")
	_check(traffic.size() >= 10, "ten ambient traffic vehicles must populate both directions with varied vehicle classes")
	_check(traffic[4].name == "Traffic_4" and traffic[5].name == "Traffic_5" and traffic[6].name == "Traffic_6" and traffic[7].name == "Traffic_7" and traffic[8].name == "Traffic_8" and traffic[9].name == "Traffic_9", "delivery van, pickup, ambulance, fire response and freight traffic entries must be present")
	var pedestrians: Array = game.get("pedestrians")
	_check(pedestrians.size() >= 8, "six ambient pedestrians and two crossing pedestrians must be created")
	var ayan_crossing: Dictionary = {}
	var mira_crossing: Dictionary = {}
	for pedestrian_data in pedestrians:
		var pedestrian_entry: Dictionary = pedestrian_data
		if String(pedestrian_entry.get("name", "")) == "Ayan":
			ayan_crossing = pedestrian_entry
		elif String(pedestrian_entry.get("name", "")) == "Mira":
			mira_crossing = pedestrian_entry
	_check(not ayan_crossing.is_empty() and not mira_crossing.is_empty(), "Ayan and Mira must be assigned to the marked central zebra crossings")
	var homes: Array = game.get("character_home_nodes")
	_check(homes.size() == 3, "all three protagonist homes must be created")
	_check(_count_world_asset_instances(game, "Dhaka_Home_Interior_Bedroom") == 1, "first protagonist home must use its authored bedroom interior kit")
	_check(_count_world_asset_instances(game, "Dhaka_Home_Interior_Living") == 1, "second protagonist home must use its authored living-room interior kit")
	_check(_count_world_asset_instances(game, "Dhaka_Home_Interior_Dining") == 1, "third protagonist home must use its authored kitchen and dining interior kit")
	for home_node in homes:
		var home_root := home_node as Node3D
		var home_suffix := String(home_root.name).trim_prefix("Home_")
		var detailed_interior := home_root.find_child("Home_Interior_" + home_suffix, true, false) as Node3D
		_check(is_instance_valid(detailed_interior) and detailed_interior.find_children("*", "MeshInstance3D", true, false).size() >= 4, "each protagonist home must expose multiple detailed imported furniture meshes")
		var furniture_collision_count := 0
		for furniture_body in home_root.get_tree().get_nodes_in_group("home_interior_furniture_collision"):
			if home_root.is_ancestor_of(furniture_body) and not furniture_body.find_children("*", "CollisionShape3D", true, false).is_empty():
				furniture_collision_count += 1
		_check(furniture_collision_count >= 2, "each detailed home interior must include furniture collision proxies")
	# Three-storey property interiors must expose collision-backed floor slabs and a working elevator transition.
	var interior_audit: Dictionary = game.get_property_interior_audit()
	_check(int(interior_audit.get("interior_count", 0)) == 3, "all three property interiors must be built")
	_check(interior_audit.get("floor_counts", []) == [3, 3, 3], "each property interior must contain three storey roots")
	_check(interior_audit.get("elevator_counts", []) == [3, 3, 3], "each property interior must expose elevator landings on all floors")
	game._enter_property_interior(0)
	_check(int(game.get("active_property_floor")) == 1 and int(game.get("active_property_interior_index")) == 0, "property entry must start on the ground floor")
	game._move_property_floor_up()
	_check(int(game.get("active_property_floor")) == 2, "elevator must travel from floor one to floor two")
	game._move_property_floor_up()
	_check(int(game.get("active_property_floor")) == 3, "elevator must travel from floor two to floor three")
	game._move_property_floor_up()
	_check(int(game.get("active_property_floor")) == 3, "elevator must clamp at the top floor")
	game._move_property_floor_down()
	_check(int(game.get("active_property_floor")) == 2, "elevator must travel down one floor")
	game._exit_property_interior()
	_check(int(game.get("active_property_interior_index")) == -1, "property exit must return the player to the city")
	_check(game.get_node_or_null("Metro_Core_Grand_City_Mall") != null, "Grand City Mall landmark blockout must be present")
	_check(game.get_node_or_null("Metro_Core_Stadium") != null, "Metro City Stadium landmark blockout must be present")
	_check(game.get_node_or_null("Metro_Core_Starlight_Cinema") != null, "Starlight Cinema landmark blockout must be present")
	_check(game.get_node_or_null("Buriganga_River_Water/River_Water_Surface") != null, "south river must have an animated water surface")
	_check(game.get_node_or_null("South_River_Port/Buriganga_Cargo_Launch") != null, "river port must include its cargo launch")
	_check(game.get_node_or_null("South_River_Port/River_Port_Container_Crane") != null, "river port must include a container gantry crane")
	var river_surface := game.get_node_or_null("Buriganga_River_Water/River_Water_Surface") as MeshInstance3D
	if river_surface != null:
		var river_material := river_surface.material_override as ShaderMaterial
		_check(river_material != null and river_material.shader != null, "river water must use the animated water shader")
		if river_material != null and river_material.shader != null:
			_check(river_material.shader.code.contains("TIME"), "river shader must animate its water surface")
		_check(river_surface.position.y > 0.018, "river water must render above the mainland terrain overlay")
		var river_mesh := river_surface.mesh as PlaneMesh
		_check(river_mesh != null and river_mesh.subdivide_width >= 16 and river_mesh.subdivide_depth >= 16, "river surface must have enough vertices for wave displacement")
	var landmass_surface := game.get_node_or_null("World_Landmass_Surface") as MeshInstance3D
	_check(landmass_surface != null and landmass_surface.mesh is ArrayMesh, "world must use a triangulated irregular landmass surface")
	_check(game.get_node_or_null("Coastline_Sand_Band") != null, "landmass must have a distinct natural shoreline band")
	var shoreline_sea_surface := game.get_node_or_null("Open_Water_Sea_Surface") as MeshInstance3D
	_check(shoreline_sea_surface != null and int(shoreline_sea_surface.get_meta("coastline_sample_count", 0)) >= 100, "mainland coast must use a refined multi-sample irregular shoreline")
	var shoreline_rocks := game.get_node_or_null("Coastal_Rock_Outcrops") as MultiMeshInstance3D
	_check(shoreline_rocks != null and shoreline_rocks.multimesh != null and shoreline_rocks.multimesh.instance_count >= 24, "coastline must include a mobile-friendly instanced rock belt")
	var coastline_band := game.get_node_or_null("Coastline_Sand_Band") as MeshInstance3D
	if coastline_band != null:
		var shoreline_material := coastline_band.material_override as ShaderMaterial
		_check(shoreline_material != null and shoreline_material.shader != null and shoreline_material.shader.code.contains("moisture") and shoreline_material.shader.code.contains("tidal_ripple"), "shoreline sand must render wet-dry tidal variation and fine ripple detail")
	var open_sea := game.get_node_or_null("Open_Water_Sea_Surface") as MeshInstance3D
	_check(open_sea != null and open_sea.mesh is PlaneMesh, "irregular landmass must be surrounded by an open sea surface")
	if open_sea != null and open_sea.mesh is PlaneMesh:
		_check((open_sea.mesh as PlaneMesh).subdivide_width >= 48 and (open_sea.mesh as PlaneMesh).subdivide_depth >= 48, "sea surface must have sufficient tessellation for animated wave shading")
	var expansion_gateway := game.get_node_or_null("World_Expansion_Gateway") as Node3D
	_check(expansion_gateway != null and expansion_gateway.has_meta("reserved_region_slot"), "future region must have a fixed reserved connection point without adding a new region")
	if expansion_gateway != null:
		_check(String(expansion_gateway.get_meta("reserved_region_slot")) == "NORTH_EXPANSION_01", "future expansion gateway must keep its stable north-region slot identifier")
	_check(game.get_node_or_null("North_University_District") != null, "expanded northern university district must exist")
	var university := game.get_node_or_null("North_University_District") as Node3D
	if university != null:
		_check(university.position.z == -520.0, "university district must be spatially separated beyond the industrial estate")
		var university_hall := university.get_node_or_null("University_Main_Hall") as Node3D
		var university_library := university.get_node_or_null("University_Library") as Node3D
		var university_pitch := university.get_node_or_null("University_Sports_Ground") as Node3D
		_check(university_hall != null and university_library != null, "campus must include separate main hall and library buildings")
		_check(university_pitch != null, "campus must include a sports ground")
		if university_hall != null:
			_check(not university_hall.find_children("*", "CollisionShape3D", true, false).is_empty(), "university main hall must have physical collision")
		if university_pitch != null:
			_check(not university_pitch.find_children("*", "CollisionShape3D", true, false).is_empty(), "university sports ground must have a walkable collision surface")
	_check(game.get_node_or_null("University_North_Connector") != null, "new university arterial must connect the northern district to Metro Core")
	_check(game.get_node_or_null("University_Bus_Stop_01") != null and game.get_node_or_null("University_Bus_Stop_02") != null, "university shuttle must have two physical passenger shelters")
	var suburban_neighbourhoods: Array[Node] = game.get_tree().get_nodes_in_group("metro_suburban_neighbourhood")
	_check(suburban_neighbourhoods.size() == 4, "primary world must include four distinct suburban neighbourhood pockets")
	_check(_count_world_asset_instances(game, "Dhaka_Suburban_Townhouse") >= 12, "suburban belt must use twelve authored townhouse GLBs")
	for suburban_area in suburban_neighbourhoods:
		_check(int(suburban_area.get_meta("built_home_count", 0)) == 3, "each suburban pocket must contain three spaced townhouse homes")
		_check(not suburban_area.find_children("*", "CollisionShape3D", true, false).is_empty(), "suburban streets and homes must include collision geometry")
	var landmass_collision := game.get_node_or_null("World_Landmass_Collision") as StaticBody3D
	_check(landmass_collision != null, "world must use a coast-shaped landmass collision boundary")
	if landmass_collision != null:
		var land_collision_shape := landmass_collision.get_node_or_null("Landmass_Floor_Collision") as CollisionShape3D
		_check(land_collision_shape != null and land_collision_shape.shape is ConcavePolygonShape3D, "landmass collision must follow the triangulated coastline instead of a rectangular floor")
		if land_collision_shape != null and land_collision_shape.shape is ConcavePolygonShape3D:
			_check((land_collision_shape.shape as ConcavePolygonShape3D).get_faces().size() >= 60, "coast collision must contain enough triangles to preserve the irregular boundary")
	var mainland_heightfield := game.get_node_or_null("Mainland_Hills_And_Valleys") as MeshInstance3D
	_check(mainland_heightfield != null and mainland_heightfield.mesh is ArrayMesh, "mainland must contain a generated non-flat terrain heightfield")
	if mainland_heightfield != null:
		_check(int(mainland_heightfield.get_meta("heightfield_vertex_count", 0)) > 2500, "expanded mainland heightfield must cover substantial non-urban terrain")
		_check(float(mainland_heightfield.get_meta("terrain_grid_step", 999.0)) <= 20.0, "mainland terrain resolution must be suitable for rolling hills and valleys")
		_check(float(mainland_heightfield.get_meta("mainland_scale", 0.0)) >= 1.8, "mainland landmass must be expanded without moving the city core")
		var terrain_bounds: AABB = mainland_heightfield.mesh.get_aabb()
		_check(terrain_bounds.size.x > 1750.0 and terrain_bounds.size.z > 2000.0, "expanded heightfield must cover a substantially larger irregular mainland")
		var terrain_material := mainland_heightfield.material_override as ShaderMaterial
		_check(terrain_material != null and terrain_material.shader != null and terrain_material.shader.resource_path == "res://Assets/Materials/world_terrain.gdshader", "expanded terrain must use the procedural multi-biome slope-aware material")
	var terrain_body := game.get_node_or_null("Mainland_Terrain_Collision") as StaticBody3D
	_check(terrain_body != null, "mainland heightfield must have matching terrain collision")
	if terrain_body != null:
		var terrain_shape := terrain_body.get_node_or_null("Heightfield_Collision") as CollisionShape3D
		_check(terrain_shape != null and terrain_shape.shape is ConcavePolygonShape3D, "hills and valleys must have collidable terrain geometry")
	var grassland_detail := game.get_node_or_null("Mainland_Grassland_Detail") as MultiMeshInstance3D
	_check(grassland_detail != null and grassland_detail.multimesh != null and grassland_detail.multimesh.instance_count >= 400, "open mainland fields must include a dense, single-draw-call grass detail layer")
	var field_shrubs := game.get_node_or_null("Mainland_Field_Shrub_Detail") as MultiMeshInstance3D
	_check(field_shrubs != null and field_shrubs.multimesh != null and field_shrubs.multimesh.instance_count >= 250, "open mainland fields must include a layered instanced shrub detail pass")
	var river_reeds := game.get_node_or_null("Mainland_Riverbank_Reeds") as MultiMeshInstance3D
	_check(river_reeds != null and river_reeds.multimesh != null and river_reeds.multimesh.instance_count >= 150, "mainland riverbanks must include instanced wetland reeds")
	var forest_canopies := game.get_node_or_null("Mainland_Forest_Canopies") as MultiMeshInstance3D
	_check(forest_canopies != null and forest_canopies.multimesh != null and forest_canopies.multimesh.instance_count >= 180, "expanded mainland must include dense instanced forest belts")
	var rural_road_network := game.get_node_or_null("Mainland_Rural_Road_Network") as Node3D
	_check(rural_road_network != null and int(rural_road_network.get_meta("road_segment_count", 0)) >= 80, "expanded mainland must contain four connected rural road corridors")
	if rural_road_network != null:
		var rural_road_collision := rural_road_network.get_node_or_null("Mainland_Rural_Road_Collision") as StaticBody3D
		var rural_road_shape: CollisionShape3D = null
		if rural_road_collision != null:
			rural_road_shape = rural_road_collision.get_node_or_null("Road_Collision") as CollisionShape3D
		_check(rural_road_shape != null and rural_road_shape.shape is ConcavePolygonShape3D, "rural road network must use one combined collidable road mesh")
		var rural_markings := rural_road_network.get_node_or_null("Rural_Road_Markings") as MeshInstance3D
		_check(rural_markings != null and rural_markings.mesh is ArrayMesh, "rural roads must include a dedicated lane-marking mesh")
		if rural_markings != null:
			_check(int(rural_markings.get_meta("centre_dash_count", 0)) >= 40, "rural roads must include repeated dashed centreline markings")
			_check(int(rural_markings.get_meta("edge_line_segment_count", 0)) >= 80, "rural roads must include continuous shoulder guidance lines")
		_check(int(rural_road_network.get_meta("road_dash_count", 0)) >= 40, "rural road network must report its generated centreline dashes")
	_check(_count_world_asset_instances(game, "Dhaka_Rural_Road_Sign") == 4, "each rural settlement approach must use an authored reflective road sign")
	_check(_count_named_nodes(game, "Road_Sign_Collision") == 4, "all rural road signs must have lightweight collision proxies")
	var rural_settlements: Array[Node] = game.get_tree().get_nodes_in_group("mainland_rural_settlement")
	_check(rural_settlements.size() == 4, "four small rural settlements must be distributed around the existing mainland")
	for settlement_node in rural_settlements:
		_check(int(settlement_node.get_meta("built_house_count", 0)) >= 5, "each rural settlement must contain several houses")
		var settlement_collisions: Array[Node] = settlement_node.find_children("*", "CollisionShape3D", true, false)
		_check(settlement_collisions.size() >= 6, "rural settlements must have collidable house and ground geometry")

	_check(_count_world_asset_instances(game, "Dhaka_Rural_House") >= 10, "rural villages must use authored one-storey Dhaka house GLBs")
	_check(_count_world_asset_instances(game, "Dhaka_Market_Stall") >= 1, "south market village must include an authored market stall")
	_check(_count_world_asset_instances(game, "Dhaka_Roadside_Tea_Stall") >= 1, "south market village must include an authored roadside tea stall")
	_check(_count_world_asset_instances(game, "Dhaka_Neighbourhood_Mosque") >= 1, "north river village must include an authored neighbourhood mosque")
	_check(_count_world_asset_instances(game, "Dhaka_Fuel_Station") >= 1, "western mainland arterial must include an authored fuel station")
	_check(game.get_node_or_null("Mainland_Western_Fuel_Station") != null, "fuel station must be placed as a service destination on the primary mainland")
	_check(_count_world_asset_instances(game, "Dhaka_Commercial_Airliner") >= 1, "airport apron must use the authored commercial airliner GLB")
	_check(_count_world_asset_instances(game, "Dhaka_Lakeside_Pavilion") >= 1, "lakeside park must include its authored pavilion GLB")
	_check(_count_world_asset_instances(game, "Dhaka_River_Cargo_Launch") >= 1, "river port must use the authored cargo launch GLB")
	_check(_count_world_asset_instances(game, "Dhaka_Industrial_Warehouse") >= 4, "north industrial estate must use four authored warehouse GLBs")
	var imported_warehouse := game.find_child("Dhaka_Industrial_Warehouse", true, false) as Node3D
	_check(imported_warehouse != null, "authored warehouse GLB must be present for distance-visibility checks")
	if imported_warehouse != null:
		var warehouse_meshes: Array[Node] = imported_warehouse.find_children("*", "MeshInstance3D", true, false)
		_check(not warehouse_meshes.is_empty(), "authored warehouse must expose imported mesh nodes")
		if not warehouse_meshes.is_empty():
			_check((warehouse_meshes[0] as MeshInstance3D).visibility_range_end >= 600.0, "quality-tiered GLB visibility must preserve landmark readability at balanced quality")
	_check(_count_world_asset_instances(game, "Dhaka_Utility_Pole") >= 8, "rural road corridors must include authored electrical utility poles")

	var sea_surface := game.get_node_or_null("Open_Water_Sea_Surface") as MeshInstance3D
	_check(sea_surface != null and float(sea_surface.get_meta("sea_extent", 0.0)) >= 3000.0, "ocean surface must extend beyond the enlarged irregular coastline")
	var future_gateway := game.get_node_or_null("World_Expansion_Gateway") as Node3D
	_check(future_gateway != null and str(future_gateway.get_meta("reserved_region_slot", "")) == "NORTH_EXPANSION_01", "future expansion gateway must remain reserved and connected after mainland scaling")
	if future_gateway != null:
		_check(future_gateway.position.z < -1000.0, "reserved expansion gateway must move to the new northern coastline")
	_check(game.get_node_or_null("Mainland_Meandering_River") is MeshInstance3D, "mainland must include a winding river feature")
	_check(game.get_node_or_null("Mainland_Wetland_Pool_00") is MeshInstance3D, "mainland must include wetland pools")
	var mainland_river := game.get_node_or_null("Mainland_Meandering_River") as MeshInstance3D
	if mainland_river != null:
		var mainland_river_material := mainland_river.material_override as ShaderMaterial
		_check(mainland_river_material != null and mainland_river_material.shader != null and mainland_river_material.shader.code.contains("TIME"), "mainland river must use animated reflective water shading")
	_check(game.get_node_or_null("Mainland_River_Banks") is MeshInstance3D, "mainland river must include raised natural riverbank edges")
	var river_bridge := game.get_node_or_null("Mainland_River_Bridge") as Node3D
	_check(river_bridge != null, "expanded mainland must include a driveable elevated river bridge")
	if river_bridge != null:
		_check(river_bridge.get_node_or_null("Bridge_Road_Deck") is StaticBody3D, "river bridge deck must be a collidable driveable surface")
		_check(river_bridge.get_node_or_null("Bridge_West_Approach") is StaticBody3D and river_bridge.get_node_or_null("Bridge_East_Approach") is StaticBody3D, "river bridge must include two sloped road approaches")
		_check(int(river_bridge.get_meta("pier_count", 0)) == 2 and float(river_bridge.get_meta("deck_height", 0.0)) > float(river_bridge.get_meta("river_level", 0.0)) + 4.0, "river bridge must be elevated and supported by two piers")
		var bridge_rails := 0
		for child in river_bridge.get_children():
			if String(child.name).begins_with("Bridge_Parapet_"):
				bridge_rails += 1
		_check(bridge_rails == 2, "river bridge must have two collidable safety parapets")

		_check(river_bridge.get_node_or_null("Bridge_Superstructure") is Node3D, "river bridge must include visible steel longitudinal girders and cross diaphragms")
		var bridge_superstructure := river_bridge.get_node("Bridge_Superstructure")
		_check(bridge_superstructure.get_child_count() >= 11, "bridge superstructure must include two girders and repeated cross diaphragms")
		var bridge_markings := river_bridge.get_node_or_null("Bridge_Lane_Markings") as Node3D
		_check(bridge_markings != null and bridge_markings.get_child_count() >= 4, "bridge deck must include dashed centreline and edge guidance")
		var bridge_reflectors := river_bridge.get_node_or_null("Bridge_Reflectors") as Node3D
		_check(bridge_reflectors != null and bridge_reflectors.get_child_count() == 28, "bridge parapets must include repeated retroreflective studs")
		var bridge_lighting := river_bridge.get_node_or_null("Bridge_Lighting_Masts") as Node3D
		_check(bridge_lighting != null and bridge_lighting.get_child_count() == 16, "bridge must include four paired low-cost emissive lighting masts")

	if rural_road_network != null:
		_check(int(rural_road_network.get_meta("road_segments_skipped_for_bridge", 0)) >= 3, "low rural road geometry must be removed from the elevated bridge crossing")
	var rectangular_ground_found := false
	for static_node in game.find_children("*", "StaticBody3D", true, false):
		for collision_node in static_node.find_children("*", "CollisionShape3D", true, false):
			var ground_shape := (collision_node as CollisionShape3D).shape
			if ground_shape is BoxShape3D and (ground_shape as BoxShape3D).size.x >= 1399.0 and (ground_shape as BoxShape3D).size.z >= 1399.0:
				rectangular_ground_found = true
	_check(not rectangular_ground_found, "world must not retain a giant rectangular ground collider beneath the ocean")
	for connector_name in ["Airport_Expressway_Connector", "Defence_Access_Road", "River_Port_Arterial", "Industrial_North_Arterial", "Airport_Lakeside_Parkway", "University_North_Connector"]:
		var connector_node := game.get_node_or_null(connector_name)
		_check(connector_node != null, "%s must connect its outer district" % connector_name)
		if connector_node != null:
			var connector_collisions: Array = connector_node.find_children("*", "CollisionShape3D", true, false)
			_check(not connector_collisions.is_empty(), "%s must have road collision" % connector_name)
			_check(connector_node.find_child("Wayfinding_Sign", true, false) != null, "%s must have roadside wayfinding signage" % connector_name)

	_check(game.get("city_environment") != null, "world environment must be initialized")
	var road_material := game.get("city_road_material") as ShaderMaterial
	_check(road_material != null and road_material.shader != null, "shared procedural asphalt shader must be applied to city roads")
	if road_material != null and road_material.shader != null:
		_check(road_material.shader.resource_path == "res://Assets/Materials/road_asphalt.gdshader", "city roads must use the authored asphalt material resource")
	var asphalt_surfaces: Array = []
	for mesh_node in game.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := mesh_node as MeshInstance3D
		if mesh_instance.material_override == road_material:
			asphalt_surfaces.append(mesh_instance)
	_check(asphalt_surfaces.size() >= 15, "central streets and five district connectors must use asphalt surfaces")
	var shared_road_shapes: Dictionary = game.get("city_road_shape_cache")
	_check(shared_road_shapes.size() < asphalt_surfaces.size(), "road collision shapes must be shared by matching dimensions")
	var shared_road_mesh_found := false
	for first_index in range(asphalt_surfaces.size()):
		for second_index in range(first_index + 1, asphalt_surfaces.size()):
			var first_surface := asphalt_surfaces[first_index] as MeshInstance3D
			var second_surface := asphalt_surfaces[second_index] as MeshInstance3D
			if first_surface.mesh == second_surface.mesh:
				shared_road_mesh_found = true
				break
		if shared_road_mesh_found:
			break
	_check(shared_road_mesh_found, "matching road dimensions must reuse the same mesh resource")
	_check(game.get("city_sky_material") != null, "dynamic procedural sky material must be initialized")
	if game.get("city_sky_material") != null:
		var sky_material := game.get("city_sky_material") as ProceduralSkyMaterial
		var noon_sky_color: Color = sky_material.sky_top_color
		game.set("time_of_day", 0.0)
		game.call("_update_day_night_visuals")
		var night_sky_color: Color = sky_material.sky_top_color
		var runway_night_lights := game.find_child("Airport_Runway_Edge_Lights", true, false) as Node3D
		_check(runway_night_lights != null and runway_night_lights.visible, "airport runway edge lights must switch on at night")
		_check(noon_sky_color != night_sky_color, "sky color must change between daylight and night")
		var window_materials: Array = game.get("city_window_materials")
		_check(not window_materials.is_empty(), "city building windows must have night-light materials")
		_check(window_materials.size() == 1, "city windows must share one material for mobile memory efficiency")
		if not window_materials.is_empty():
			var first_window := window_materials[0] as StandardMaterial3D
			_check(first_window.emission_energy_multiplier > 0.0, "building windows must glow at night")
		game.set("time_of_day", 0.36)
		game.call("_update_day_night_visuals")
		var runway_day_lights := game.find_child("Airport_Runway_Edge_Lights", true, false) as Node3D
		_check(runway_day_lights != null and not runway_day_lights.visible, "airport runway edge lights must switch off in daylight")
	_check(is_instance_valid(game.get("graphics_quality_button")), "graphics quality control must exist")
	_check(is_instance_valid(game.get("pause_menu_panel")), "pause menu must exist")
	_check(is_instance_valid(game.get("life_menu_panel")), "personal life menu must exist")
	_check(is_instance_valid(game.get("phone_menu_panel")), "phone menu must exist")
	_check(bool(game.get("interactive_shop_created")), "enterable shop must be built")

	var ayan_wait_body := ayan_crossing.get("body") as CharacterBody3D
	var mira_wait_body := mira_crossing.get("body") as CharacterBody3D
	var ayan_wait_x := ayan_wait_body.position.x if ayan_wait_body != null else 0.0
	var mira_wait_x := mira_wait_body.position.x if mira_wait_body != null else 0.0
	game.call("_move_pedestrians", 0.5)
	_check(ayan_wait_body != null and is_equal_approx(ayan_wait_body.position.x, ayan_wait_x), "Ayan must wait at the curb while vehicle traffic has green")
	_check(mira_wait_body != null and is_equal_approx(mira_wait_body.position.x, mira_wait_x), "Mira must wait at the curb while vehicle traffic has green")
	var positive_lamps: Array = game.get("traffic_positive_red_lamps")
	var negative_lamps: Array = game.get("traffic_negative_red_lamps")
	_check(not positive_lamps.is_empty() and not negative_lamps.is_empty(), "both traffic signal heads must be built")
	var pedestrian_wait_lamps: Array = game.get("pedestrian_wait_lamps")
	var pedestrian_walk_lamps: Array = game.get("pedestrian_walk_lamps")
	_check(pedestrian_wait_lamps.size() == 4 and pedestrian_walk_lamps.size() == 4, "four protected pedestrian crossing signals must be built at the central junction")
	_check((pedestrian_wait_lamps[0] as MeshInstance3D).visible, "pedestrian signals must default to WAIT")
	var wheel_pivots: Array = game.get("traffic_wheel_pivots")
	_check(wheel_pivots.size() == 41, "ten traffic models must create 41 wheel pivots across four-wheel cars, the three-wheel CNG and six-wheel cargo truck")

	# Exercise all four traffic phases, not just the initial signal state.
	game.call("_update_traffic_lights", 10.1)
	_check(int(game.get("traffic_light_phase")) == 1, "north/south traffic must enter yellow after green")
	game.call("_update_traffic_lights", 2.1)
	_check(int(game.get("traffic_light_phase")) == 2, "opposing traffic must receive green after yellow")
	game.call("_update_traffic_lights", 10.1)
	_check(int(game.get("traffic_light_phase")) == 3, "opposing traffic must enter yellow after green")
	game.call("_update_traffic_lights", 2.1)
	_check(int(game.get("traffic_light_phase")) == 4, "all vehicle approaches must enter a protected all-red phase")
	_check((pedestrian_wait_lamps[0] as MeshInstance3D).visible == false and (pedestrian_walk_lamps[0] as MeshInstance3D).visible, "pedestrians must receive WALK only during the all-red phase")
	var traffic_for_crossing: Array = game.get("traffic_cars")
	var north_south_car := traffic_for_crossing[0] as Node3D
	var east_west_car := traffic_for_crossing[1] as Node3D
	north_south_car.position.z = -8.0
	east_west_car.position.z = 8.0
	game.call("_move_traffic", 0.5)
	_check(bool(north_south_car.get_meta("traffic_stopped", false)) and bool(east_west_car.get_meta("traffic_stopped", false)), "all-red phase must mark both vehicle approaches stopped during pedestrian WALK")
	var traffic_brake_lamp_sets: Array = game.get("traffic_brake_lamps")
	var stopped_brake_lamps: Array = traffic_brake_lamp_sets[0]
	var stopped_brake_material := (stopped_brake_lamps[0] as MeshInstance3D).material_override as StandardMaterial3D
	_check(stopped_brake_material != null and is_equal_approx(stopped_brake_material.emission_energy_multiplier, 1.0), "ambient traffic brake lamps must brighten when a vehicle stops")
	var ayan_body := ayan_crossing.get("body") as CharacterBody3D
	var ayan_start_x := ayan_body.position.x if ayan_body != null else 0.0
	game.call("_move_pedestrians", 1.0)
	_check(ayan_body != null and ayan_body.position.x > ayan_start_x, "Ayan must begin crossing only during the protected WALK phase")
	_check(String(ayan_crossing.get("routine_state", "")) == "crossing safely", "crossing pedestrian routine must report a safe crossing while moving")
	game.call("_move_pedestrians", 5.0)
	_check(bool(ayan_crossing.get("crossing_complete", false)) and is_equal_approx(ayan_body.position.x, 8.6), "Ayan must reach the far curb within the protected WALK window")
	var mira_body := mira_crossing.get("body") as CharacterBody3D
	_check(bool(mira_crossing.get("crossing_complete", false)) and mira_body != null and is_equal_approx(mira_body.position.x, -8.6), "Mira must complete the opposite-direction crossing safely")
	game.call("_update_traffic_lights", 6.6)
	_check(int(game.get("traffic_light_phase")) == 0, "traffic cycle must return to its first green phase after the crossing window")
	# An active ambulance must receive traffic priority even when its lane has green.
	var game_emergency_system = game.get("emergency_response_system")
	var emergency_traffic_test_vehicle := Node3D.new()
	game_emergency_system.add_child(emergency_traffic_test_vehicle)
	emergency_traffic_test_vehicle.global_position = north_south_car.global_position + Vector3(0.0, 0.0, 4.0)
	var emergency_units: Array = game_emergency_system.get("active_units")
	emergency_units.append({"vehicle": emergency_traffic_test_vehicle, "phase": "enroute"})
	game.call("_move_traffic", 0.1)
	_check(bool(north_south_car.get_meta("traffic_stopped", false)), "traffic must yield to an approaching ambulance even during a green signal")
	emergency_units.clear()
	emergency_traffic_test_vehicle.queue_free()
	game.call("_move_traffic", 0.1)
	_check(not bool(north_south_car.get_meta("traffic_stopped", true)), "traffic must resume after the ambulance clears the street")
	game.call("_move_traffic", 0.1)
	_check(not bool(north_south_car.get_meta("traffic_stopped", true)), "ambient traffic must release its stop state when its lane turns green")
	_check(is_equal_approx(stopped_brake_material.emission_energy_multiplier, 0.18), "ambient traffic brake lamps must return to dim running state when the vehicle moves")
	game.call("_move_pedestrians", 0.1)
	_check(String(ayan_crossing.get("routine_state", "")) == "waiting at crossing", "crossing pedestrians must wait when vehicle traffic resumes")
	_check((pedestrian_wait_lamps[0] as MeshInstance3D).visible and not (pedestrian_walk_lamps[0] as MeshInstance3D).visible, "pedestrian signals must return to WAIT when traffic resumes")
	_check(is_equal_approx(float(ayan_crossing.get("crossing_direction", 0.0)), -1.0) and is_equal_approx(float(mira_crossing.get("crossing_direction", 0.0)), 1.0), "crossing pedestrians must reverse direction after reaching the far curb")
	game.call("_update_traffic_lights", 10.1)
	game.call("_update_traffic_lights", 2.1)
	game.call("_update_traffic_lights", 10.1)
	game.call("_update_traffic_lights", 2.1)
	_check(int(game.get("traffic_light_phase")) == 4, "the next traffic cycle must provide another protected crossing window")
	game.call("_move_pedestrians", 6.0)
	_check(is_equal_approx(ayan_body.position.x, -8.6) and is_equal_approx(mira_body.position.x, 8.6), "both NPCs must safely complete their return crossing on the next WALK phase")

	# Emergency response lifecycle: duplicate protection, siren cutoff and unit cleanup.
	var emergency_lifecycle_script := load("res://Scripts/EmergencyResponseSystem.gd") as Script
	var emergency_lifecycle: Node3D = emergency_lifecycle_script.new() as Node3D
	root.add_child(emergency_lifecycle)
	var emergency_spawn := Vector3(250.0, 0.0, 250.0)
	var emergency_target := emergency_spawn + Vector3(0.0, 0.0, 0.5)
	_check(bool(emergency_lifecycle.call("dispatch", {"name": "SmokeTestNPC", "position": emergency_target, "state": "injured"}, emergency_spawn)), "emergency manager must accept a new response request")
	_check(not bool(emergency_lifecycle.call("dispatch", {"name": "SmokeTestNPC", "position": emergency_target, "state": "injured"}, emergency_spawn)), "emergency manager must reject duplicate pending or active incidents")
	var lifecycle_units: Array = emergency_lifecycle.get("active_units")
	_check(lifecycle_units.size() == 1, "accepted emergency request must create exactly one active ambulance")
	if not lifecycle_units.is_empty():
		var lifecycle_ambulance := lifecycle_units[0]["vehicle"] as Node3D
		var lifecycle_siren := lifecycle_ambulance.get_node_or_null("Emergency_Siren") as AudioStreamPlayer3D
		_check(lifecycle_siren != null and lifecycle_siren.stream is AudioStreamWAV, "ambulance must have its generated siren audio stream")
		emergency_lifecycle.call("_process", 0.1)
		_check(String(lifecycle_units[0].get("phase", "")) == "onscene", "ambulance must enter the on-scene phase when it reaches the incident")
		_check(lifecycle_siren != null and not lifecycle_siren.playing, "ambulance siren must stop after arriving at the incident")
		emergency_lifecycle.call("_process", 4.1)
		_check(String(lifecycle_units[0].get("phase", "")) == "returning", "ambulance must return after completing on-scene assistance")
		emergency_lifecycle.call("_process", 0.1)
		_check(lifecycle_units.is_empty(), "ambulance must be removed after returning to its dispatch point")
	_check(int(emergency_lifecycle.get("response_count")) == 1, "duplicate emergency requests must not inflate the response count")
	root.remove_child(emergency_lifecycle)
	emergency_lifecycle.queue_free()

	var queue_manager: Node3D = emergency_lifecycle_script.new() as Node3D
	root.add_child(queue_manager)
	var accepted_emergency_calls := 0
	for call_index in range(10):
		if bool(queue_manager.call("dispatch", {"name": "QueueNPC%02d" % call_index, "position": Vector3(300.0 + call_index, 0.0, 300.0), "state": "injured"}, Vector3(300.0, 0.0, 300.0))):
			accepted_emergency_calls += 1
	var queued_calls: Array = queue_manager.get("pending_calls")
	var queued_units: Array = queue_manager.get("active_units")
	_check(accepted_emergency_calls == 10, "emergency manager must accept two active and eight queued calls")
	_check(queued_units.size() == 2 and queued_calls.size() == 8, "emergency manager must enforce its active-unit and pending-queue limits")
	_check(not bool(queue_manager.call("dispatch", {"name": "OverflowNPC", "position": Vector3.ZERO, "state": "injured"}, Vector3.ZERO)), "emergency manager must reject calls when its pending queue is full")
	_check(int(queue_manager.get("response_count")) == 2, "queued emergency calls must not spawn extra ambulances before a unit becomes available")
	root.remove_child(queue_manager)
	queue_manager.queue_free()
	emergency_lifecycle.queue_free()

	# Cycle all saved graphics presets and verify the cycle is stable.
	var starting_quality := int(game.get("graphics_quality"))
	var city_details: Array = game.find_children("*", "MultiMeshInstance3D", true, false)
	_check(not city_details.is_empty(), "city must use batched detail meshes for mobile rendering")
	if not city_details.is_empty():
		var graphics_environment := game.get("city_environment") as Environment
		var graphics_sun := game.get("city_sun") as DirectionalLight3D
		game.set("graphics_quality", 0)
		game.call("_apply_graphics_upgrade")
		var performance_detail_range := (city_details[0] as MultiMeshInstance3D).visibility_range_end
		var performance_shadow_distance := graphics_sun.directional_shadow_max_distance if graphics_sun != null else 0.0
		if graphics_environment != null:
			_check(not graphics_environment.glow_enabled, "performance preset must disable costly screen glow")
		if graphics_sun != null:
			_check(not graphics_sun.shadow_enabled, "performance preset must disable directional shadows")
		game.set("graphics_quality", 2)
		game.call("_apply_graphics_upgrade")
		var quality_detail_range := (city_details[0] as MultiMeshInstance3D).visibility_range_end
		_check(quality_detail_range > performance_detail_range, "quality presets must extend distant city detail visibility")
		if graphics_environment != null:
			_check(graphics_environment.glow_enabled, "quality preset must enable screen glow")
		if graphics_sun != null:
			_check(graphics_sun.shadow_enabled and graphics_sun.directional_shadow_max_distance > performance_shadow_distance, "quality preset must extend directional shadow coverage")
		game.set("graphics_quality", starting_quality)
		game.call("_apply_graphics_upgrade")
	for preset_index in range(3):
		game.call("_cycle_graphics_quality")
	_check(int(game.get("graphics_quality")) == starting_quality, "graphics presets must cycle through all three modes")
	var body_paint := game.get("car_paint") as MeshInstance3D
	_check(body_paint != null, "player car body paint must exist")
	var player_car := game.get("car") as Node3D
	var sport_pivots: Array = game.get("sport_wheel_pivots")
	var sport_discs := 0
	var sport_spokes := 0
	var sport_calipers := 0
	for wheel_pivot in sport_pivots:
		sport_discs += _count_named_nodes(wheel_pivot as Node, "Performance_Brake_Disc")
		sport_spokes += _count_named_nodes(wheel_pivot as Node, "Alloy_Spoke_")
		sport_calipers += _count_named_nodes(wheel_pivot as Node, "Performance_Brake_Caliper")
	_check(sport_discs == 4, "sport car must have four visible performance brake discs")
	_check(sport_spokes == 20, "sport car must have five detailed alloy spokes on each wheel")
	var suv_pivots: Array = game.get("suv_wheel_pivots")
	var suv_discs := 0
	var suv_spokes := 0
	for wheel_pivot in suv_pivots:
		suv_discs += _count_named_nodes(wheel_pivot as Node, "Performance_Brake_Disc")
		suv_spokes += _count_named_nodes(wheel_pivot as Node, "Alloy_Spoke_")
	_check(suv_discs == 4, "SUV must also receive four performance brake discs")
	_check(suv_spokes == 20, "SUV must also receive twenty alloy spokes")
	_check(sport_calipers == 4, "sport car must have four brake calipers")
	# Reuse imported_sedan from the earlier GLB fixture checks in this same function.
	_check(imported_sedan != null, "the detailed imported sport sedan must be loaded")
	if imported_sedan != null:
		var imported_wheel_pivots: Array = imported_sedan.get_meta("glb_wheel_pivots", [])
		_check(imported_wheel_pivots.size() == 4, "imported sedan must build four independent wheel pivots")
		for imported_pivot_value in imported_wheel_pivots:
			var imported_pivot := imported_pivot_value as Node3D
			_check(imported_pivot != null and imported_pivot.find_children("*", "MeshInstance3D", true, false).size() >= 5, "each imported sedan wheel pivot must contain the full tire and alloy assembly")
			if imported_pivot != null:
				_check(absf(imported_pivot.position.x) >= 0.85 and absf(imported_pivot.position.x) <= 1.15, "imported wheel pivots must align with the left/right chassis edges")
				_check(absf(imported_pivot.position.z) >= 1.1 and absf(imported_pivot.position.z) <= 1.6, "imported wheel pivots must align with the front/rear axle positions")
				_check(imported_pivot.position.y >= 0.2 and imported_pivot.position.y <= 0.55, "imported wheel centers must sit at the expected ride height")
	if body_paint != null:
		var body_material := body_paint.material_override as StandardMaterial3D
		_check(body_material != null and body_material.metallic > 0.0, "player car paint must receive metallic finish")

	# Character animation selection is throttled to reduce repeated rig-tree traversal on mobile.
	game.set("driving", false)
	game.set("character_animation_refresh", 0.0)
	game.call("_update_character_animation_state", 0.05)
	_check(is_equal_approx(float(game.get("character_animation_refresh")), 0.05), "character animation refresh must accumulate below its 0.12-second interval")
	game.call("_update_character_animation_state", 0.08)
	_check(float(game.get("character_animation_refresh")) < 0.02, "character animation selection must refresh at roughly 8 Hz instead of every frame")

	# Exercise the shop economy and consumable stamina loop.
	game.set("cash_balance", 250)
	game.set("water_bottles", 0)
	game.set("stamina", 40.0)
	game.call("_buy_shop_water")
	_check(int(game.get("water_bottles")) == 1, "shop purchase must add one water bottle")
	_check(int(game.get("cash_balance")) == 230, "shop purchase must deduct the correct base price")
	game.call("_drink_shop_water")
	_check(int(game.get("water_bottles")) == 0, "drinking water must consume one bottle")
	_check(is_equal_approx(float(game.get("stamina")), 85.0), "drinking water must restore 45 stamina")

	# Complete the first protagonist mission by reaching its destination.
	var mission_steps: Array = game.get("character_mission_steps")
	var mission_active: Array = game.get("character_mission_active")
	var mission_completed: Array = game.get("character_mission_completed")
	mission_steps[0] = 0
	mission_active[0] = false
	mission_completed[0] = 0
	game.set("character_index", 0)
	var catalog_before := String(game.call("_get_personal_mission_catalog_text", 0))
	_check(catalog_before.contains("A FAMILY FAVOUR") and catalog_before.contains("NORTH SIDE DELIVERY") and catalog_before.contains("HOME IS NOT SAFE"), "personal mission menu must list every mission in the protagonist story arc")
	_check(catalog_before.contains("AVAILABLE") and catalog_before.contains("LOCKED"), "mission catalog must distinguish available and locked missions")
	var first_mission: Dictionary = game.call("_get_personal_missions", 0)[0]
	var mission_target: Vector3 = first_mission["target"]
	var cash_before_mission := int(game.get("cash_balance"))
	(game.get("player") as Node3D).global_position = mission_target + Vector3(0.0, 1.0, 0.0)
	game.call("_toggle_personal_mission")
	game.call("_close_story_dialogue")
	game.call("_update_personal_life")
	_check(int(mission_steps[0]) == 0, "reaching a story target must wait for an explicit interaction")
	_check(bool(game.get("story_interaction_pending")) and String(game.get("story_dialogue_continue").text) == "INTERACT", "reaching a story target must present an interact prompt")
	game.call("_on_story_dialogue_continue")
	_check(int(mission_steps[0]) == 1, "confirming the story interaction must advance chapter progress")
	_check(int(game.get("cash_balance")) == cash_before_mission + int(first_mission["reward"]), "mission completion must pay its reward")
	var catalog_after := String(game.call("_get_personal_mission_catalog_text", 0))
	_check(catalog_after.contains("COMPLETED") and catalog_after.contains("NORTH SIDE DELIVERY"), "mission catalog must update completion status while preserving later mission entries")
	var world_stats := String(game.call("_get_world_statistics_text"))
	_check(world_stats.contains("STORY") and world_stats.contains("/37 chapters completed"), "world statistics must summarize all three protagonists' story progress")
	_check(world_stats.contains("Fuel") and world_stats.contains("Condition") and world_stats.contains("Reputation"), "world statistics must expose vehicle and city progression")
	game.call("_manual_save_game")
	_check(FileAccess.file_exists("user://dhaka_velocity.cfg"), "manual save action must write the persistent game file")


	# Fuel grades affect engine response and economy; pump purchases support partial fills and discounts.
	var fuel_script := load("res://Scripts/VehicleFuelSystem.gd") as Script
	_check(fuel_script != null, "vehicle fuel system script must load")
	if fuel_script != null:
		var fuel_model = fuel_script.new()
		_check(fuel_model.get_grade_name(0) == "REGULAR", "default fuel grade must be regular")
		_check(float(fuel_model.get_power_multiplier(2)) > float(fuel_model.get_power_multiplier(0)), "racing fuel must improve engine response")
		_check(float(fuel_model.get_consumption_multiplier(2)) > float(fuel_model.get_consumption_multiplier(0)), "racing fuel must consume more fuel")
		_check(int(fuel_model.get_refuel_quote(50.0, 0)) == 100, "regular fuel quote must use the base pump price")
		var full_receipt: Dictionary = fuel_model.purchase_refuel(50.0, 200, 0)
		_check(int(full_receipt.get("added", 0)) == 50 and int(full_receipt.get("cash_after", 0)) == 100, "fuel pump must refill the tank and charge the correct amount")
		var partial_receipt: Dictionary = fuel_model.purchase_refuel(10.0, 30, 2)
		_check(int(partial_receipt.get("added", 0)) == 7 and float(partial_receipt.get("fuel_after", 0.0)) == 17.0, "limited cash must buy only an affordable partial refuel")
		var discounted_quote: int = fuel_model.get_refuel_quote(50.0, 1, 0.1)
		_check(discounted_quote < fuel_model.get_refuel_quote(50.0, 1), "city reputation discount must reduce premium fuel price")

	# Property ownership, passive income, collection and save/load integrity.
	var property_script := load("res://Scripts/PropertyPortfolio.gd") as Script
	_check(property_script != null, "property portfolio script must load")
	if property_script != null:
		var portfolio = property_script.new()
		var poor_purchase: Dictionary = portfolio.purchase(0, 1000)
		_check(not bool(poor_purchase.get("success", false)) and int(poor_purchase.get("shortfall", 0)) == 41000, "property purchase must reject insufficient funds with exact shortfall")
		var purchase: Dictionary = portfolio.purchase(0, 50000)
		_check(bool(purchase.get("success", false)) and int(purchase.get("cash_after", 0)) == 8000, "property purchase must deduct exact asking price")
		_check(not bool(portfolio.purchase(0, 50000).get("success", false)), "owned property cannot be purchased twice")
		portfolio.advance(239.0)
		_check(int(portfolio.get_property_info(0).get("pending", 0)) == 0, "property rent must not mature early")
		portfolio.advance(1.0)
		_check(int(portfolio.get_property_info(0).get("pending", 0)) == 420, "owned property must accrue its advertised rent on schedule")
		var saved_state: Dictionary = portfolio.get_save_data()
		var restored = property_script.new()
		restored.load_save_data(saved_state)
		_check(bool(restored.get_property_info(0).get("owned", false)) and int(restored.get_property_info(0).get("pending", 0)) == 420, "property ownership and rent must survive save/load")
		_check(int(restored.collect_rent(0)) == 420 and int(restored.collect_rent(0)) == 0, "rent collection must pay once and clear the balance")
		_check(int(restored.collect_rent(1)) == 0, "unowned property cannot generate collectable rent")
		var upgrade_result: Dictionary = restored.upgrade(0, 10000)
		_check(bool(upgrade_result.get("success", false)) and int(upgrade_result.get("level", 0)) == 1, "owned property must support a paid level-one upgrade")
		_check(int(restored.get_property_info(0).get("rent_per_cycle", 0)) == 567, "property upgrade must increase advertised rent by 35 percent")
		var upgraded_save: Dictionary = restored.get_save_data()
		var upgraded_restore = property_script.new()
		upgraded_restore.load_save_data(upgraded_save)
		_check(int(upgraded_restore.get_property_info(0).get("upgrade_level", 0)) == 1, "property upgrade level must persist across save/load")
		# Edge cases: invalid IDs, fractional timer persistence and the three-level cap.
		_check(portfolio.get_property_info(-1).is_empty(), "invalid property index must return an empty record")
		_check(not bool(portfolio.purchase(-1, 100000).get("success", false)), "invalid property purchase index must be rejected")
		_check(int(portfolio.collect_rent(-1)) == 0, "invalid property rent collection must pay nothing")
		var timed_property = property_script.new()
		_check(bool(timed_property.purchase(1, 100000).get("success", false)), "second property must be purchasable")
		timed_property.advance(120.0)
		var timed_property_restore = property_script.new()
		timed_property_restore.load_save_data(timed_property.get_save_data())
		timed_property_restore.advance(120.0)
		_check(int(timed_property_restore.get_property_info(1).get("pending", 0)) == 680, "partial property rent timer must survive save/load")
		var capped_property = property_script.new()
		capped_property.purchase(0, 1000000)
		for level_index in range(3):
			var cap_upgrade: Dictionary = capped_property.upgrade(0, 1000000)
			_check(bool(cap_upgrade.get("success", false)), "property upgrades must succeed through level three")
		_check(int(capped_property.get_property_info(0).get("upgrade_level", 0)) == 3, "property upgrade level must stop at three")
		_check(not bool(capped_property.upgrade(0, 1000000).get("success", false)), "property cannot be upgraded beyond level three")
		capped_property.advance(480.0)
		_check(int(capped_property.get_property_info(0).get("pending", 0)) == 1722, "level-three property must accrue two correctly upgraded rent cycles")


	# Taxi passenger jobs require a vehicle pickup and a vehicle drop-off.
	var passenger_script := load("res://Scripts/PassengerTripSystem.gd") as Script
	_check(passenger_script != null, "passenger trip system script must load")
	if passenger_script != null:
		var trip = passenger_script.new()
		trip.start()
		_check(not trip.pickup(false), "taxi passenger cannot be collected on foot")
		_check(trip.pickup(true) and trip.is_passenger_onboard(), "taxi passenger must board only after vehicle pickup")
		_check(not trip.deliver(false), "taxi trip cannot be completed on foot")
		_check(trip.deliver(true), "taxi trip must complete after vehicle drop-off")
		trip.reset()
		_check(int(trip.state) == 0, "completed passenger trip must reset cleanly")
		trip.start()
		trip.cancel()
		_check(int(trip.state) == 4, "passenger trip cancellation must close the active trip")

	# Civic services: hospital treatment and police-station bail payments.
	var institution_script := load("res://Scripts/CityInstitutionSystem.gd") as Script
	_check(institution_script != null, "city institution service script must load")
	if institution_script != null:
		var services = institution_script.new()
		var treatment: Dictionary = services.treat(100, 40.0)
		_check(bool(treatment.get("success", false)) and float(treatment.get("stamina_after", 0.0)) == 100.0 and int(treatment.get("cash_after", 0)) == 20, "hospital treatment must restore stamina and charge the fixed fee")
		_check(not bool(services.treat(20, 40.0).get("success", false)), "hospital treatment must reject insufficient funds")
		var bail: Dictionary = services.pay_bail(1000, 3)
		_check(bool(bail.get("success", false)) and int(bail.get("fine", 0)) == 750 and int(bail.get("cash_after", 0)) == 250, "police bail must scale with wanted level")
		_check(not bool(services.pay_bail(100, 2).get("success", false)), "police bail must reject insufficient funds")
		_check(not bool(services.pay_bail(1000, 0).get("success", false)), "police station must not charge bail without a wanted level")

	# Bank account deposits and withdrawals must preserve the total cash balance.
	var bank_script := load("res://Scripts/BankingSystem.gd") as Script
	_check(bank_script != null, "banking system script must load")
	if bank_script != null:
		var bank = bank_script.new()
		var deposit: Dictionary = bank.deposit(1200, 400, 1200)
		_check(bool(deposit.get("success", false)) and int(deposit.get("cash_after", 0)) == 0 and int(deposit.get("balance_after", 0)) == 1600, "bank deposit must move wallet cash into account without loss")
		var withdraw: Dictionary = bank.withdraw(0, 1600, 500)
		_check(bool(withdraw.get("success", false)) and int(withdraw.get("cash_after", 0)) == 500 and int(withdraw.get("balance_after", 0)) == 1100, "bank withdrawal must move account funds into wallet")
		_check(not bool(bank.withdraw(0, 100, 500).get("success", false)), "bank must reject withdrawals above account balance")
		_check(not bool(bank.deposit(0, 100, 500).get("success", false)), "bank must reject deposits above wallet cash")
		_check(not bool(bank.deposit(1200, 400, -100).get("success", false)), "bank must reject negative deposit amounts")
		_check(not bool(bank.withdraw(0, 1600, -100).get("success", false)), "bank must reject negative withdrawal amounts")
		_check(not bool(bank.withdraw(0, 1600, 0).get("success", false)), "bank must reject zero-value withdrawals")
		var clamped_deposit: Dictionary = bank.deposit(250, 50, 9999)
		_check(bool(clamped_deposit.get("success", false)) and int(clamped_deposit.get("amount", 0)) == 250 and int(clamped_deposit.get("cash_after", -1)) == 0 and int(clamped_deposit.get("balance_after", -1)) == 300, "bank must clamp oversized deposits to available wallet cash without creating money")


	# Multi-route city racing, checkpoint progression, rewards and persistent best times.
	var race_script := load("res://Scripts/RaceSystem.gd") as Script
	_check(race_script != null, "race system script must load")
	if race_script != null:
		var races = race_script.new()
		_check(races.get_race_count() == 3, "three city race events must be registered")
		_check(not races.start(9), "invalid race index must be rejected")
		_check(races.start(0), "valid race must start")
		_check(not races.start(1), "overlapping races must be rejected")
		races.advance_time(12.5)
		var race_result: Dictionary = {}
		for checkpoint in range(8):
			race_result = races.advance_checkpoint()
		_check(bool(race_result.get("completed", false)) and int(race_result.get("reward", 0)) == 800, "metro sprint must complete after all checkpoints and award its prize")
		_check(is_equal_approx(float(race_result.get("time", 0.0)), 12.5), "race timer must measure elapsed driving time")
		var race_save: Dictionary = races.get_save_data()
		var restored_races = race_script.new()
		restored_races.load_save_data(race_save)
		_check(is_equal_approx(float(restored_races.get_race_info(0).get("best_time", 0.0)), 12.5) and int(restored_races.get_race_info(0).get("completed", 0)) == 1, "best race time and completion count must persist")
		restored_races.start(1)
		restored_races.cancel()
		_check(int(restored_races.active_race) == -1, "race cancellation must return the system to free roam")

	# Collectible heritage tokens are unique, reward-bearing and persistent.
	var collectible_script := load("res://Scripts/CollectibleSystem.gd") as Script
	_check(collectible_script != null, "collectible system script must load")
	if collectible_script != null:
		var tokens = collectible_script.new()
		_check(tokens.get_count() == 12 and tokens.get_collected_count() == 0, "twelve heritage tokens must be available at a fresh save")
		var token_result: Dictionary = tokens.collect(0)
		_check(bool(token_result.get("success", false)) and int(token_result.get("reward", 0)) == 75, "collecting a token must award its fixed reward")
		_check(not bool(tokens.collect(0).get("success", false)), "a collected token cannot be collected twice")
		var token_save: Dictionary = tokens.get_save_data()
		var restored_tokens = collectible_script.new()
		restored_tokens.load_save_data(token_save)
		_check(restored_tokens.is_collected(0) and restored_tokens.get_collected_count() == 1, "collected token progress must persist across save/load")
		_check(not bool(restored_tokens.collect(-1).get("success", false)), "invalid collectible index must be rejected")

	# Business ownership, passive income, paid upgrades and save/load.
	var business_script := load("res://Scripts/BusinessPortfolio.gd") as Script
	_check(business_script != null, "business portfolio script must load")
	if business_script != null:
		var businesses = business_script.new()
		var denied: Dictionary = businesses.purchase(0, 5000)
		_check(not bool(denied.get("success", false)) and int(denied.get("shortfall", 0)) == 25000, "business acquisition must reject insufficient capital")
		var acquired: Dictionary = businesses.purchase(0, 35000)
		_check(bool(acquired.get("success", false)) and int(acquired.get("cash_after", 0)) == 5000, "business purchase must deduct the correct price")
		businesses.advance(300.0)
		_check(int(businesses.get_business_info(0).get("pending", 0)) == 450, "business must generate its scheduled passive income")
		var collected: int = businesses.collect_income(0)
		_check(collected == 450 and businesses.collect_income(0) == 0, "business income must be collected only once")
		var upgrade: Dictionary = businesses.upgrade(0, 10000)
		_check(bool(upgrade.get("success", false)) and int(businesses.get_business_info(0).get("income_per_cycle", 0)) == 585, "business upgrade must increase revenue by 30 percent")
		var business_save: Dictionary = businesses.get_save_data()
		var restored_businesses = business_script.new()
		restored_businesses.load_save_data(business_save)
		_check(bool(restored_businesses.get_business_info(0).get("owned", false)) and int(restored_businesses.get_business_info(0).get("upgrade_level", 0)) == 1, "business ownership and upgrade level must persist")
		# Edge cases: invalid IDs, fractional timer persistence and the three-level cap.
		_check(businesses.get_business_info(-1).is_empty(), "invalid business index must return an empty record")
		_check(not bool(businesses.purchase(-1, 100000).get("success", false)), "invalid business purchase index must be rejected")
		_check(int(businesses.collect_income(-1)) == 0, "invalid business income collection must pay nothing")
		var timed_businesses = business_script.new()
		_check(bool(timed_businesses.purchase(1, 100000).get("success", false)), "second business must be purchasable")
		timed_businesses.advance(150.0)
		var timed_business_restore = business_script.new()
		timed_business_restore.load_save_data(timed_businesses.get_save_data())
		timed_business_restore.advance(150.0)
		_check(int(timed_business_restore.get_business_info(1).get("pending", 0)) == 600, "partial business income timer must survive save/load")
		var capped_businesses = business_script.new()
		capped_businesses.purchase(0, 1000000)
		for level_index in range(3):
			var cap_upgrade: Dictionary = capped_businesses.upgrade(0, 1000000)
			_check(bool(cap_upgrade.get("success", false)), "business upgrades must succeed through level three")
		_check(int(capped_businesses.get_business_info(0).get("upgrade_level", 0)) == 3, "business upgrade level must stop at three")
		_check(not bool(capped_businesses.upgrade(0, 1000000).get("success", false)), "business cannot be upgraded beyond level three")
		capped_businesses.advance(600.0)
		_check(int(capped_businesses.get_business_info(0).get("pending", 0)) == 1710, "level-three business must accrue two correctly upgraded income cycles")


	# Hotel check-in and driving academy lessons must enforce prices and progression.
	var facility_script := load("res://Scripts/CityFacilitySystem.gd") as Script
	_check(facility_script != null, "city facility system script must load")
	if facility_script != null:
		var facilities = facility_script.new()
		var hotel: Dictionary = facilities.hotel_check_in(200,35.0)
		_check(bool(hotel.get("success",false)) and int(hotel.get("cash_after",0)) == 80 and float(hotel.get("stamina_after",0.0)) == 100.0, "hotel check-in must restore stamina and charge the correct fee")
		_check(not bool(facilities.hotel_check_in(50,35.0).get("success",false)), "hotel must reject insufficient funds")
		var lesson: Dictionary = facilities.train_driving(1000,0)
		_check(bool(lesson.get("success",false)) and int(lesson.get("level",0)) == 1 and int(lesson.get("cash_after",0)) == 400, "driving academy must unlock the first skill level")
		_check(not bool(facilities.train_driving(100,1).get("success",false)), "driving lessons must reject insufficient funds")
		_check(not bool(facilities.train_driving(10000,3).get("success",false)), "driving academy must enforce its maximum skill level")

	# Public transport buses follow fixed city routes and pause at designated stops.
	var transport_script := load("res://Scripts/PublicTransportSystem.gd") as Script
	_check(transport_script != null, "public transport system script must load")
	if transport_script != null:
		var transport = transport_script.new()
		_check(transport.get_bus_count() == 3, "metro loop, airport feeder and north campus shuttle buses must be registered")
		var campus_bus_info: Dictionary = transport.get_bus_info(2)
		_check(String(campus_bus_info.get("route_name", "")) == "NORTH CAMPUS SHUTTLE", "third public bus must serve the university district")
		var campus_bus_start: Vector3 = campus_bus_info["initial_position"]
		var campus_bus_stop: Dictionary = transport.advance(2, campus_bus_start, 20.0)
		_check(bool(campus_bus_stop.get("stopped", false)) and campus_bus_stop.get("position") == Vector3(0.0,0.0,-405.0), "campus shuttle must stop at the north arterial interchange")
		var bus_info: Dictionary = transport.get_bus_info(0)
		var bus_start: Vector3 = bus_info["initial_position"]
		var moving: Dictionary = transport.advance(0,bus_start,20.0)
		_check(bool(moving.get("stopped",false)) and moving.get("position") == Vector3(0.0,0.0,-89.5), "metro bus must reach and stop at its first passenger stop")
		var waiting: Dictionary = transport.advance(0,moving["position"],1.0)
		_check(bool(waiting.get("stopped",false)) and waiting.get("position") == moving["position"], "bus must remain stationary during passenger dwell time")
		var resumed: Dictionary = transport.advance(0,waiting["position"],4.0)
		_check(resumed.get("position") != waiting.get("position"), "bus must resume its route after the stop dwell timer")
		_check(transport.advance(9,bus_start,1.0).is_empty(), "invalid bus index must be rejected")

	# Police arrest requires close proximity and a stationary target for the full hold duration.
	var arrest_script := load("res://Scripts/PolicePursuitSystem.gd") as Script
	_check(arrest_script != null, "police arrest system script must load")
	if arrest_script != null:
		var arrest_system = arrest_script.new()
		arrest_system.report_crime(2.0)
		_check(not bool(arrest_system.call("_advance_arrest", 2.0, 0.0, 1.0)), "police must not arrest before the hold duration")
		_check(not bool(arrest_system.call("_advance_arrest", 6.0, 0.0, 1.0)), "moving out of arrest range must reset the arrest timer")
		_check(not bool(arrest_system.call("_advance_arrest", 2.0, 0.0, 1.0)), "arrest timer must restart after escaping the capture radius")
		_check(bool(arrest_system.call("_advance_arrest", 2.0, 0.0, 1.6)), "police must arrest a stationary target after 2.5 seconds in range")
		arrest_system.call("_advance_arrest", 2.0, 0.0, 2.0)
		arrest_system.report_crime(1.0)
		_check(not bool(arrest_system.call("_advance_arrest", 2.0, 0.0, 1.0)), "a new crime must reset the arrest hold timer")
		arrest_system.clear_wanted()
		arrest_system.free()

	# Wanted level and police dispatch state must escalate, cap at five stars and decay.
	var police_script := load("res://Scripts/PolicePursuitSystem.gd") as Script
	_check(police_script != null, "police pursuit system script must load")
	if police_script != null:
		var police_system = police_script.new()
		_check(int(police_system.report_crime(1.0)) == 1, "a minor traffic offence must create one wanted star")
		_check(int(police_system.report_crime(2.0)) == 3, "a more serious incident must escalate the wanted level")
		_check(int(police_system.report_crime(9.0)) == 5, "wanted level must be capped at five stars")
		police_system.call("_advance_wanted", 29.0)
		_check(int(police_system.get("wanted_level")) == 5, "wanted stars must not decay during the initial cooldown")
		police_system.call("_advance_wanted", 12.0)
		_check(int(police_system.get("wanted_level")) == 4, "wanted level must decay one star after the cooldown")
		police_system.call("clear_wanted")
		_check(int(police_system.get("wanted_level")) == 0, "clearing wanted level must reset all stars")
		_check(is_equal_approx(float(police_system.get("heat")), 0.0), "clearing wanted level must reset accumulated heat")
		root.add_child(police_system)
		var police_test_target := CharacterBody3D.new()
		police_test_target.position = Vector3(0.0, 0.0, 0.0)
		root.add_child(police_test_target)
		police_system.call("set_target", police_test_target)
		police_system.call("report_crime", 2.0)
		police_system.call("_spawn_police_unit")
		var police_audit: Dictionary = police_system.call("get_pursuit_audit")
		var dispatched_units: Array = police_system.get("police_units")
		_check(not dispatched_units.is_empty() and bool(dispatched_units[0].get_meta("authored_police_occupant", false)), "police response vehicle must include its authored officer visual when the hero asset pack is present")
		_check(int(police_audit.get("active_units", 0)) == 1, "police dispatch must create an active response unit")
		_check(int(police_audit.get("active_sirens", 0)) == 1, "every dispatched police unit must start its spatial emergency siren")
		_check((police_audit.get("pursuit_roles", []) as Array).has(0), "first police response unit must take the primary intercept role")
		police_system.call("clear_wanted")
		police_test_target.queue_free()
		police_system.queue_free()

	# Shop snack purchase, consumption, stamina restoration and persistence.
	game.set("cash_balance", 200)
	game.set("snack_bars", 0)
	game.set("stamina", 40.0)
	game.call("_buy_shop_snack")
	_check(int(game.get("cash_balance")) == 165, "buying a snack must deduct its $35 base price")
	_check(int(game.get("snack_bars")) == 1, "buying a snack must add one item to inventory")
	game.call("_eat_shop_snack")
	_check(int(game.get("snack_bars")) == 0, "eating a snack must consume one inventory item")
	_check(is_equal_approx(float(game.get("stamina")), 75.0), "eating a snack must restore 35 stamina")
	var economy_config := ConfigFile.new()
	_check(economy_config.load("user://dhaka_velocity.cfg") == OK, "shop inventory must save to the persistent game file")
	_check(int(economy_config.get_value("economy", "snack_bars", -1)) == 0, "snack inventory must persist after consumption")

	# Repeatable side job: pickup, delivery, time bonus, cash reward and persistence.
	game.set("character_mission_active", [false, false, false])
	game.set("side_job_active", false)
	game.set("side_job_index", 0)
	game.set("side_job_completed", 0)
	game.set("cash_balance", 0)
	game.call("_toggle_side_job")
	_check(bool(game.get("side_job_active")), "side job must start from the life menu")
	_check(int(game.get("side_job_stage")) == 0, "side job must begin at the pickup stage")
	var pickup_position: Vector3 = game.get("side_job_pickups")[0]
	game.get("player").global_position = pickup_position
	game.call("_update_side_job", 0.1)
	_check(int(game.get("side_job_stage")) == 1, "reaching the pickup must advance the job to delivery")
	var dropoff_position: Vector3 = game.get("side_job_dropoffs")[0]
	game.get("player").global_position = dropoff_position
	game.call("_update_side_job", 0.1)
	_check(not bool(game.get("side_job_active")), "reaching the dropoff must complete the side job")
	_check(int(game.get("side_job_completed")) == 1, "completed side jobs must increment the career counter")
	_check(int(game.get("cash_balance")) > 0, "a completed side job must pay its cash reward and time bonus")
	var side_job_config := ConfigFile.new()
	_check(side_job_config.load("user://dhaka_velocity.cfg") == OK, "side job progress must save to the game file")
	_check(int(side_job_config.get_value("side_jobs", "completed", 0)) == 1, "side job completion count must persist")

	# Main menu entries now open real garage, settings and credits UI.
	var settings_ui: Control = game.get("settings_panel") as Control
	var credits_ui: Control = game.get("credits_panel") as Control
	var garage_ui: ScrollContainer = game.get("garage_scroll") as ScrollContainer
	_check(is_instance_valid(settings_ui), "dedicated settings panel must be created")
	_check(is_instance_valid(credits_ui), "dedicated credits panel must be created")
	_check(is_instance_valid(garage_ui), "garage customization drawer must be available")
	game.call("_open_main_menu_settings")
	_check(settings_ui.visible and paused, "main menu settings must open as a modal pause page")
	game.call("_on_master_volume_changed", 0.35)
	_check(is_equal_approx(float(game.get("master_volume_linear")), 0.35), "master volume slider must update the saved audio setting")
	_check(is_equal_approx(AudioServer.get_bus_volume_linear(AudioServer.get_bus_index("Master")), 0.35), "master volume slider must affect the actual audio bus")
	game.call("_toggle_camera_mode")
	_check(bool(game.get("first_person_mode")), "camera settings must switch to first-person view while on foot")
	game.call("_toggle_camera_mode")
	_check(not bool(game.get("first_person_mode")), "camera settings must switch back to third-person view")
	game.call("_toggle_steering_mode")
	_check(int(game.get("steering_mode")) == 1, "settings must switch to virtual-wheel steering")
	game.call("_toggle_steering_mode")
	_check(int(game.get("steering_mode")) == 0, "settings must switch back to button steering")
	game.call("_close_settings_panel")
	_check(not settings_ui.visible and not paused, "closing settings from the main menu must return to active gameplay")
	var ui_settings_config := ConfigFile.new()
	_check(ui_settings_config.load("user://dhaka_velocity.cfg") == OK, "settings must save to the persistent game configuration")
	_check(is_equal_approx(float(ui_settings_config.get_value("audio", "master_volume", -1.0)), 0.35), "master volume preference must persist")
	game.get("main_menu_panel").visible = true
	game.get("main_menu_backdrop").visible = true
	paused = true
	game.call("_show_game_credits")
	_check(credits_ui.visible, "credits entry must open a dedicated credits panel")
	game.call("_close_credits_panel")
	_check(not credits_ui.visible and game.get("main_menu_panel").visible, "credits back button must return to the main menu")
	game.call("_open_main_menu_garage")
	_check(is_instance_valid(garage_ui) and garage_ui.visible, "garage entry must expose the real vehicle customization controls")
	_check(String(game.get("status_label").text).contains("GARAGE"), "garage entry must confirm the opened customization area")
	game.call("_toggle_pause_menu")
	_check(bool(game.get("pause_menu_panel").visible) and paused, "pause button must open a paused game menu")
	game.call("_show_settings_panel", true)
	_check(settings_ui.visible and not game.get("pause_menu_panel").visible and paused, "pause menu settings must open without resuming the world")
	game.call("_close_settings_panel")
	_check(not settings_ui.visible and game.get("pause_menu_panel").visible and paused, "closing pause settings must return to the paused menu")
	game.call("_toggle_pause_menu")
	_check(not game.get("pause_menu_panel").visible and not paused, "resume must close the pause menu and unpause the world")


	# Whole-world visual quality regression: architecture PBR facade and wind-animated forest canopy.
	var city_buildings := game.find_children("City_Apartment_Building", "StaticBody3D", true, false)
	_check(not city_buildings.is_empty(), "city apartment buildings must exist for the visual material pass")
	if not city_buildings.is_empty():
		var sample_visual_building := city_buildings[0] as Node3D
		var facade := sample_visual_building.find_child("Architecture_Facade_Main", true, false) as MeshInstance3D
		var authored_apartment := sample_visual_building.find_child("Dhaka_Apartment_Block", true, false) as Node3D
		var authored_office := sample_visual_building.find_child("Dhaka_Office_Tower", true, false) as Node3D
		_check(is_instance_valid(facade) or is_instance_valid(authored_apartment) or is_instance_valid(authored_office), "city building must use either a detailed procedural facade or an authored modular architecture GLB")
		if is_instance_valid(facade):
			var facade_material := facade.material_override as ShaderMaterial
			_check(facade_material != null and facade_material.shader != null, "building facade must use the procedural concrete shader")
		else:
			var authored_meshes: Array = sample_visual_building.find_children("*", "MeshInstance3D", true, false)
			_check(authored_meshes.size() >= 4, "authored city architecture must contain detailed facade geometry")
	var canopy := game.find_child("Mainland_Forest_Canopies", true, false) as MultiMeshInstance3D
	_check(is_instance_valid(canopy), "mainland forest canopy multimesh must exist")
	if is_instance_valid(canopy):
		var foliage_material := canopy.material_override as ShaderMaterial
		_check(foliage_material != null and foliage_material.shader != null, "forest canopy must use wind-animated foliage shader")


	# Dynamic atmosphere grading must respond to day/night and rain without breaking world clock.
	var saved_time_of_day: float = game.get("time_of_day")
	var saved_rain_enabled: bool = game.get("rain_enabled")
	game.set("time_of_day", 0.02)
	game.call("_update_day_night_visuals")
	var night_brightness: float = game.get("city_environment").adjustment_brightness
	game.set("time_of_day", 0.50)
	game.call("_update_day_night_visuals")
	var day_brightness: float = game.get("city_environment").adjustment_brightness
	_check(night_brightness < day_brightness, "night colour grade must be subtly darker than daytime")
	var terrain_instance := game.find_child("Mainland_Hills_And_Valleys", true, false) as MeshInstance3D
	_check(is_instance_valid(terrain_instance) and terrain_instance.material_override is ShaderMaterial, "mainland heightfield must use the weather-aware terrain shader")
	var terrain_material: ShaderMaterial = terrain_instance.material_override as ShaderMaterial if is_instance_valid(terrain_instance) else null
	var dry_terrain_wetness := float(terrain_material.get_shader_parameter("wetness")) if terrain_material != null else -1.0
	var dry_canopy_wind := float((canopy.material_override as ShaderMaterial).get_shader_parameter("wind_strength")) if is_instance_valid(canopy) and canopy.material_override is ShaderMaterial else -1.0
	game.set("rain_enabled", true)
	game.call("_update_day_night_visuals")
	game.call("_apply_road_weather_visuals")
	_check(is_equal_approx(game.get("city_sun").light_indirect_energy, 0.72), "rain must reduce indirect sunlight energy")
	var rainy_terrain_wetness := float(terrain_material.get_shader_parameter("wetness")) if terrain_material != null else -1.0
	_check(rainy_terrain_wetness > dry_terrain_wetness, "rain must make the whole mainland terrain visibly wetter and more reflective")
	var rainy_sea_surface := game.find_child("Open_Water_Sea_Surface", true, false) as MeshInstance3D
	var rainy_river_surface := game.find_child("Mainland_Meandering_River", true, false) as MeshInstance3D
	_check(is_instance_valid(rainy_sea_surface) and rainy_sea_surface.material_override is ShaderMaterial, "open sea must expose its dynamic water material")
	_check(is_instance_valid(rainy_river_surface) and rainy_river_surface.material_override is ShaderMaterial, "mainland river must expose its dynamic water material")
	var sea_rain_intensity := float((rainy_sea_surface.material_override as ShaderMaterial).get_shader_parameter("rain_intensity")) if is_instance_valid(rainy_sea_surface) else -1.0
	var river_rain_intensity := float((rainy_river_surface.material_override as ShaderMaterial).get_shader_parameter("rain_intensity")) if is_instance_valid(rainy_river_surface) else -1.0
	_check(is_equal_approx(sea_rain_intensity, 1.0), "rain must add visible ripple response to the open sea")
	_check(is_equal_approx(river_rain_intensity, 1.0), "rain must add visible ripple response to the river and wetland pools")
	var canopy_rain_wetness := float((canopy.material_override as ShaderMaterial).get_shader_parameter("rain_wetness")) if is_instance_valid(canopy) and canopy.material_override is ShaderMaterial else -1.0
	_check(is_equal_approx(canopy_rain_wetness, 1.0), "rain must darken and wet the mainland forest canopy material")
	var rainy_canopy_wind := float((canopy.material_override as ShaderMaterial).get_shader_parameter("wind_strength")) if is_instance_valid(canopy) and canopy.material_override is ShaderMaterial else -1.0
	_check(rainy_canopy_wind > dry_canopy_wind, "rain must increase wind sway across the mainland forest canopy")
	var wet_facade_found := false
	for candidate in game.find_children("*", "MeshInstance3D", true, false):
		var facade_mesh := candidate as MeshInstance3D
		var facade_candidates: Array[Material] = []
		if facade_mesh.material_override != null:
			facade_candidates.append(facade_mesh.material_override)
		if facade_mesh.mesh != null:
			for surface_index in range(facade_mesh.mesh.get_surface_count()):
				var facade_surface := facade_mesh.get_surface_override_material(surface_index)
				if facade_surface == null:
					facade_surface = facade_mesh.mesh.surface_get_material(surface_index)
				if facade_surface != null:
					facade_candidates.append(facade_surface)
		for material_candidate in facade_candidates:
			if material_candidate is ShaderMaterial:
				var facade_shader_material := material_candidate as ShaderMaterial
				if facade_shader_material.shader != null and facade_shader_material.shader.resource_path.ends_with("architecture_facade.gdshader"):
					wet_facade_found = is_equal_approx(float(facade_shader_material.get_shader_parameter("rain_wetness")), 1.0)
			elif material_candidate is StandardMaterial3D and material_candidate.has_meta("dv_rain_wetness"):
				wet_facade_found = is_equal_approx(float(material_candidate.get_meta("dv_rain_wetness")), 1.0)
			if wet_facade_found:
				break
		if wet_facade_found:
			break
	_check(wet_facade_found, "rain must darken and wet at least one detailed building facade material")
	game.set("rain_enabled", saved_rain_enabled)
	game.set("time_of_day", saved_time_of_day)
	game.call("_update_day_night_visuals")
	game.call("_apply_road_weather_visuals")

	# The two unselected protagonists must keep autonomous daily-life actors,
	# and switching control must transfer the old player position into their AI.
	life_director = game.get("protagonist_life_director") as Node
	_check(is_instance_valid(life_director), "protagonist daily-life director must be attached to the open world")
	if is_instance_valid(life_director):
		var starting_character := int(game.get("character_index"))
		_check(int(life_director.call("get_actor_count")) == 2, "exactly two non-selected protagonists must be simulated independently")
		_check(int(life_director.call("get_actor_model_count")) == 2, "both autonomous protagonists must have their own instantiated 3D models")
		_check(int(life_director.call("get_active_index")) == starting_character, "life director must know which protagonist is player-controlled")
		for autonomous_index in range(3):
			if autonomous_index != starting_character:
				var activity_name := String(life_director.call("get_actor_activity", autonomous_index))
				_check(["morning_exercise", "commute", "work_and_errands", "social_time", "evening_leisure", "rest_at_home", "evading_player"].has(activity_name), "each autonomous protagonist must expose a valid time-of-day life activity")
		for switch_step in range(3):
			game.call("_cycle_character")
			_check(int(life_director.call("get_actor_count")) == 2, "character switching must preserve two autonomous protagonists")
			_check(int(life_director.call("get_active_index")) == int(game.get("character_index")), "life director active character must follow player switching")
		_check(int(game.get("character_index")) == starting_character, "three-character switching cycle must return to its original protagonist")
		var life_positions: Array = life_director.call("get_character_positions")
		_check(life_positions.size() == 3, "daily-life simulation must retain a world position for all three protagonists")

	# Release rendered portrait viewports and the instantiated world before test shutdown.
	if is_instance_valid(game):
		var portrait_viewport_refs: Array = game.get("mission_portrait_viewports")
		for portrait_viewport in portrait_viewport_refs:
			if is_instance_valid(portrait_viewport):
				var portrait_container := portrait_viewport.get_parent() as SubViewportContainer
				if is_instance_valid(portrait_container):
					portrait_container.stretch = false
				portrait_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
				portrait_viewport.size = Vector2i.ONE
				if is_instance_valid(portrait_container):
					portrait_container.remove_child(portrait_viewport)
				portrait_viewport.queue_free()
		portrait_viewport_refs.clear()
		root.remove_child(game)
		game.queue_free()
	await process_frame
	await process_frame
	await process_frame
	await process_frame

	if failed:
		push_error("Dhaka Velocity gameplay regression smoke checks failed.")
		call_deferred("_finish_smoke_checks", 1)
	else:
		print("Dhaka Velocity gameplay regression smoke checks passed.")
		call_deferred("_finish_smoke_checks", 0)


func _finish_smoke_checks(exit_code: int) -> void:
	quit(exit_code)