extends Node
## Layered environmental audio beds. Generated loops are placeholder synthesis;
## replace with licensed/recorded field assets when production recordings exist.
var beds: Dictionary = {}
var weather_state := "clear"
var time_of_day := 0.5


func _ready() -> void:
	_add_bed("city", 82.0, -22.0, 0.38)
	_add_bed("river", 128.0, -25.0, 0.18)
	_add_bed("wind", 54.0, -27.0, 0.12)
	_add_bed("night_insects", 310.0, -30.0, 0.08)


func _process(_delta: float) -> void:
	var parent := get_parent()
	if parent != null:
		if parent.get("time_of_day") != null:
			time_of_day = float(parent.get("time_of_day"))
		var weather_node := parent.get_node_or_null("Weather_Controller")
		if weather_node != null and weather_node.has_method("get_weather_audit"):
			var weather_audit: Dictionary = weather_node.call("get_weather_audit")
			weather_state = "rain" if bool(weather_audit.get("rain_enabled", false)) else "clear"
	var night := clampf((absf(time_of_day - 0.5) - 0.20) * 5.0, 0.0, 1.0)
	if beds.has("night_insects"):
		(beds["night_insects"] as AudioStreamPlayer).volume_db = lerpf(-38.0, -23.0, night)
	if beds.has("wind"):
		(beds["wind"] as AudioStreamPlayer).volume_db = -27.0 + (2.0 if weather_state.contains("rain") or weather_state.contains("storm") else 0.0)


func _add_bed(key: String, base_frequency: float, volume: float, amplitude: float) -> void:
	var player := AudioStreamPlayer.new()
	player.name = "World_Audio_" + key
	player.volume_db = volume
	player.stream = _build_noise_loop(base_frequency, amplitude, key.hash())
	add_child(player)
	player.play()
	beds[key] = player


func _build_noise_loop(base_frequency: float, amplitude: float, seed_value: int) -> AudioStreamWAV:
	var sample_rate := 22050
	var sample_count := sample_rate * 4
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var bytes := PackedByteArray()
	bytes.resize(sample_count * 2)
	for i in range(sample_count):
		var t := float(i) / sample_rate
		var envelope := 0.65 + 0.2 * sin(TAU * t / 4.0)
		var harmonic := sin(TAU * base_frequency * t) * 0.34 + sin(TAU * base_frequency * 1.51 * t + 0.7) * 0.22 + sin(TAU * base_frequency * 2.13 * t + 1.1) * 0.12
		var noise := rng.randf_range(-1.0, 1.0) * 0.12
		var sample := int(clampf((harmonic + noise) * envelope * amplitude * 32767.0, -32767.0, 32767.0))
		bytes.encode_s16(i * 2, sample)
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.stereo = false
	stream.data = bytes
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = sample_count
	return stream


func get_audit() -> Dictionary:
	return {"beds": beds.size(), "keys": beds.keys(), "weather_state": weather_state, "time_of_day": time_of_day}
