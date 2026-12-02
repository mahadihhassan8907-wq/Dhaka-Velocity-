extends SceneTree

var failed := false


func _initialize() -> void:
	call_deferred("_run_smoke_checks")


func _check(condition: bool, message: String) -> void:
	if not condition:
		failed = true
		push_error("GAMEPLAY SMOKE CHECK FAILED: " + message)


func _run_smoke_checks() -> void:
	var packed_scene := load("res://Main.tscn") as PackedScene
	_check(packed_scene != null, "Main.tscn must load")
	if packed_scene == null:
		quit(1)
		return

	var game := packed_scene.instantiate()
	root.add_child(game)
	for frame_index in range(4):
		await process_frame

	_check(is_instance_valid(game.get("player")), "player character must be created")
	_check(is_instance_valid(game.get("car")), "player vehicle must be created")
	_check(is_instance_valid(game.get("camera")), "third-person camera must be created")

	var traffic: Array = game.get("traffic_cars")
	_check(traffic.size() >= 4, "at least four ambient traffic vehicles must be created")
	var pedestrians: Array = game.get("pedestrians")
	_check(pedestrians.size() >= 6, "six named pedestrians must be created")
	var homes: Array = game.get("character_home_nodes")
	_check(homes.size() == 3, "all three protagonist homes must be created")

	_check(game.get("city_environment") != null, "world environment must be initialized")
	_check(is_instance_valid(game.get("graphics_quality_button")), "graphics quality control must exist")
	_check(is_instance_valid(game.get("pause_menu_panel")), "pause menu must exist")
	_check(is_instance_valid(game.get("life_menu_panel")), "personal life menu must exist")
	_check(is_instance_valid(game.get("phone_menu_panel")), "phone menu must exist")
	_check(bool(game.get("interactive_shop_created")), "enterable shop must be built")

	var positive_lamps: Array = game.get("traffic_positive_red_lamps")
	var negative_lamps: Array = game.get("traffic_negative_red_lamps")
	_check(not positive_lamps.is_empty() and not negative_lamps.is_empty(), "both traffic signal heads must be built")
	var wheel_pivots: Array = game.get("traffic_wheel_pivots")
	_check(wheel_pivots.size() >= 16, "ambient traffic wheels must be created")

	# Exercise all four traffic phases, not just the initial signal state.
	game.call("_update_traffic_lights", 10.1)
	_check(int(game.get("traffic_light_phase")) == 1, "north/south traffic must enter yellow after green")
	game.call("_update_traffic_lights", 2.1)
	_check(int(game.get("traffic_light_phase")) == 2, "opposing traffic must receive green after yellow")
	game.call("_update_traffic_lights", 10.1)
	_check(int(game.get("traffic_light_phase")) == 3, "opposing traffic must enter yellow after green")
	game.call("_update_traffic_lights", 2.1)
	_check(int(game.get("traffic_light_phase")) == 0, "traffic cycle must return to its first phase")

	# Cycle all saved graphics presets and verify the cycle is stable.
	var starting_quality := int(game.get("graphics_quality"))
	for preset_index in range(3):
		game.call("_cycle_graphics_quality")
	_check(int(game.get("graphics_quality")) == starting_quality, "graphics presets must cycle through all three modes")

	if failed:
		push_error("Dhaka Velocity gameplay regression smoke checks failed.")
		quit(1)
	else:
		print("Dhaka Velocity gameplay regression smoke checks passed.")
		quit(0)
