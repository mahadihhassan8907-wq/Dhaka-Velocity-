extends Node
## Lightweight on-device profiler for Android acceptance runs.
## Records FPS, frame/physics time, memory, renderer memory, object/node counts and
## touch-to-next-physics-tick response. Android thermal readings require the device.

const SAMPLE_INTERVAL := 2.0
var elapsed := 0.0
var total_elapsed := 0.0
var sample_count := 0
var output_path := "user://device_profile.csv"
var output_file: FileAccess
var overlay_label: Label
var input_pending := false
var last_input_usec := 0
var last_control_name := "none"
var last_response_ms := -1.0
var latest_profile_line := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("device_telemetry")
	_build_debug_overlay()
	output_file = FileAccess.open(output_path, FileAccess.WRITE)
	if output_file != null:
		output_file.store_line("elapsed_seconds,fps,frame_ms,physics_ms,static_memory_bytes,video_memory_bytes,object_count,node_count,touch_response_ms,last_control")
		output_file.flush()
	set_process(true)
	set_physics_process(true)


func _build_debug_overlay() -> void:
	var canvas := CanvasLayer.new()
	canvas.name = "Device_Profile_Overlay"
	canvas.layer = 90
	add_child(canvas)
	var panel := PanelContainer.new()
	panel.name = "ProfilePanel"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.position = Vector2(12.0, 112.0)
	panel.custom_minimum_size = Vector2(300.0, 94.0)
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.015, 0.025, 0.035, 0.78)
	panel_style.set_corner_radius_all(7)
	panel_style.content_margin_left = 8.0
	panel_style.content_margin_right = 8.0
	panel_style.content_margin_top = 6.0
	panel_style.content_margin_bottom = 6.0
	panel.add_theme_stylebox_override("panel", panel_style)
	canvas.add_child(panel)
	overlay_label = Label.new()
	overlay_label.name = "LiveProfile"
	overlay_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay_label.add_theme_font_size_override("font_size", 12)
	overlay_label.add_theme_color_override("font_color", Color(0.86, 0.94, 0.98))
	overlay_label.text = "DEVICE PROFILE\nWaiting for first sample..."
	panel.add_child(overlay_label)
	panel.visible = OS.is_debug_build()


func record_control_input(control_name: String) -> void:
	last_input_usec = Time.get_ticks_usec()
	last_control_name = control_name
	input_pending = true


func record_control_response() -> void:
	if not input_pending:
		return
	last_response_ms = float(Time.get_ticks_usec() - last_input_usec) / 1000.0
	input_pending = false


func _physics_process(_delta: float) -> void:
	record_control_response()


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
	var line := "%.1f,%d,%.3f,%.3f,%d,%d,%d,%d,%.3f,%s" % [total_elapsed, fps, frame_ms, physics_ms, memory_bytes, video_memory_bytes, object_count, node_count, last_response_ms, last_control_name]
	latest_profile_line = line
	if output_file != null:
		output_file.store_line(line)
		output_file.flush()
	if is_instance_valid(overlay_label):
		overlay_label.text = "DEVICE PROFILE  •  DEBUG\nFPS %d  |  Frame %.1f ms  |  Physics %.1f ms\nRAM %.0f MB  |  Renderer %.0f MB\nTouch → physics %.2f ms  |  %s" % [fps, frame_ms, physics_ms, float(memory_bytes) / 1048576.0, float(video_memory_bytes) / 1048576.0, last_response_ms, last_control_name]
	sample_count += 1
	if sample_count % 15 == 0:
		print("DEVICE_PROFILE ", line)


func get_profile_path() -> String:
	return output_path


func get_latest_profile_line() -> String:
	return latest_profile_line


func _exit_tree() -> void:
	if output_file != null:
		output_file.flush()
		output_file.close()
