extends SceneTree
## Extended live-world regression: repeated weather/day-night changes, ambient
## directors, and node-lifetime checks over 1,800 rendered frames.
var failed := false
var game: Node


func _initialize() -> void:
	call_deferred("_run_stress")


func _check(condition: bool, message: String) -> void:
	if not condition:
		failed = true
		push_error("WORLD STRESS CHECK FAILED: " + message)


func _count_nodes(node: Node) -> int:
	var total := 1
	for child in node.get_children():
		total += _count_nodes(child)
	return total


func _find_weather(node: Node) -> Node:
	if node.has_method("set_rain") and node.has_method("get_weather_audit"):
		return node
	for child in node.get_children():
		var found := _find_weather(child)
		if found != null:
			return found
	return null


func _run_stress() -> void:
	var packed := load("res://Main.tscn") as PackedScene
	_check(packed != null, "main world scene must load for extended stress")
	if packed == null:
		quit(1)
		return
	game = packed.instantiate()
	root.add_child(game)
	paused = false
	var weather := _find_weather(game)
	var baseline_nodes := _count_nodes(game)
	var initial_audio := game.get_node_or_null("World_Audio_Director")
	_check(initial_audio != null, "world ambience director must exist during stress")
	for frame in range(1800):
		if frame % 120 == 0:
			var hour := fposmod(float(frame) / 1800.0 * 24.0, 24.0)
			game.set("time_of_day", hour / 24.0)
			if game.has_method("_update_day_night_visuals"):
				game.call("_update_day_night_visuals")
			if weather != null:
				weather.call("set_rain", (frame / 120) % 2 == 1)
		await process_frame
	var final_nodes := _count_nodes(game)
	_check(final_nodes <= baseline_nodes + 80, "long-running world must not continuously leak scene nodes")
	if weather != null:
		weather.call("set_rain", false)
		var weather_audit: Dictionary = weather.call("get_weather_audit")
		_check(not bool(weather_audit.get("rain_audio", true)), "rain audio must shut down after stress toggles")
	var audio_audit: Dictionary = initial_audio.call("get_audit") if initial_audio != null else {}
	_check(int(audio_audit.get("beds", 0)) == 4, "environmental audio layers must remain stable during stress")
	var performance := game.get_node_or_null("Character_Performance_Director")
	_check(performance != null and performance.call("get_audit").has("facial_rigs"), "facial rig scan must remain available after long-running scene updates")
	if is_instance_valid(game):
		root.remove_child(game)
		game.free()
	await process_frame
	await process_frame
	if failed:
		quit(1)
	else:
		print("Dhaka Velocity extended world stress checks passed: 1800 frames, node stability, weather/audio cycling.")
		quit(0)
