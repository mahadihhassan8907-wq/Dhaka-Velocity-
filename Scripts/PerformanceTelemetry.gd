extends Node
## Lightweight on-device profiling recorder for Android acceptance runs.
## Records frame rate, frame time, memory and object counts. Android thermal
## readings are not exposed by Godot's portable API and must be collected separately.

const SAMPLE_INTERVAL := 2.0
var elapsed := 0.0
var total_elapsed := 0.0
var sample_count := 0
var output_path := "user://device_profile.csv"
var output_file: FileAccess


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	output_file = FileAccess.open(output_path, FileAccess.WRITE)
	if output_file != null:
		output_file.store_line("elapsed_seconds,fps,frame_ms,physics_ms,static_memory_bytes,video_memory_bytes,object_count,node_count")
		output_file.flush()
	set_process(true)


func _process(delta: float) -> void:
	elapsed += delta
	total_elapsed += delta
	if elapsed < SAMPLE_INTERVAL:
		return
	elapsed = 0.0
	var fps := Engine.get_frames_per_second()
	var frame_ms := 1000.0 / maxf(float(fps), 1.0)
	var physics_ms := float(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)) * 1000.0
	var memory_bytes := int(Performance.get_monitor(Performance.MEMORY_STATIC))
	var video_memory_bytes := int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED))
	var object_count := int(Performance.get_monitor(Performance.OBJECT_COUNT))
	var node_count := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var line := "%.1f,%d,%.3f,%.3f,%d,%d,%d,%d" % [total_elapsed, fps, frame_ms, physics_ms, memory_bytes, video_memory_bytes, object_count, node_count]
	if output_file != null:
		output_file.store_line(line)
		output_file.flush()
	sample_count += 1
	if sample_count % 15 == 0:
		print("DEVICE_PROFILE ", line)


func get_profile_path() -> String:
	return output_path


func _exit_tree() -> void:
	if output_file != null:
		output_file.flush()
		output_file.close()
