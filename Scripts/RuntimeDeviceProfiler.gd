extends Node
## Lightweight on-device runtime telemetry. It records frame pacing and scene
## complexity without forcing a graphics preset or exporting an APK.
const SAMPLE_CAPACITY := 180
var frame_samples: Array[float] = []
var sample_clock := 0.0
var last_audit: Dictionary = {}


func _process(delta: float) -> void:
	frame_samples.append(maxf(0.0, delta) * 1000.0)
	if frame_samples.size() > SAMPLE_CAPACITY:
		frame_samples.pop_front()
	sample_clock += delta
	if sample_clock >= 2.0:
		sample_clock = 0.0
		last_audit = get_audit()


func get_audit() -> Dictionary:
	var samples := frame_samples.duplicate()
	samples.sort()
	var p95 := 0.0
	if not samples.is_empty():
		p95 = float(samples[mini(samples.size() - 1, int(ceil(float(samples.size()) * 0.95)) - 1)])
	var root := get_tree().current_scene if get_tree() != null else null
	var node_count := 0
	var mesh_count := 0
	var physics_body_count := 0
	var audio_player_count := 0
	if is_instance_valid(root):
		node_count = _count_nodes(root)
		mesh_count = root.find_children("*", "GeometryInstance3D", true, false).size()
		physics_body_count = root.find_children("*", "PhysicsBody3D", true, false).size()
		audio_player_count = root.find_children("*", "AudioStreamPlayer", true, false).size() + root.find_children("*", "AudioStreamPlayer3D", true, false).size()
	return {
		"platform": OS.get_name(),
		"fps": Engine.get_frames_per_second(),
		"frame_ms_average": _average(samples),
		"frame_ms_p95": p95,
		"memory_static_mb": float(Performance.get_monitor(Performance.MEMORY_STATIC)) / 1048576.0,
		"object_count": int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		"node_count": node_count,
		"render_geometry_nodes": mesh_count,
		"physics_bodies": physics_body_count,
		"audio_players": audio_player_count,
		"sample_count": samples.size()
	}


func _count_nodes(root: Node) -> int:
	var count := 1
	for child in root.get_children():
		count += _count_nodes(child)
	return count


func _average(values: Array) -> float:
	if values.is_empty():
		return 0.0
	var total := 0.0
	for value in values:
		total += float(value)
	return total / float(values.size())


func get_last_audit() -> Dictionary:
	return last_audit.duplicate(true)
