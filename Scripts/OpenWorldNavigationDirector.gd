extends Node
class_name OpenWorldNavigationDirector

var actor: Node3D
var vehicle: Node3D
var world_root: Node3D
var waypoint: Vector3 = Vector3.ZERO
var has_waypoint := false
var map_layer: CanvasLayer
var map_panel: Control
var info_label: Label
var route_marker: MeshInstance3D
var route_line: MeshInstance3D
var map_open := false
var last_route_actor_position := Vector3(INF,INF,INF)
const MAP_HALF_EXTENT := 520.0

class WorldMapCanvas extends Control:
	var director: OpenWorldNavigationDirector
	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			director.set_waypoint_from_map(event.position, size)
			accept_event()
		elif event is InputEventScreenTouch and event.pressed:
			director.set_waypoint_from_map(event.position, size)
			accept_event()
	func _draw() -> void:
		if director == null: return
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, Color(0.018, 0.045, 0.060, 0.98), true)
		var center := size * 0.5
		for x in range(-4, 5):
			var px := center.x + float(x) * size.x / 10.0
			draw_line(Vector2(px, 20), Vector2(px, size.y - 20), Color(0.13, 0.25, 0.28, 0.28), 1.0)
		for y in range(-4, 5):
			var py := center.y + float(y) * size.y / 10.0
			draw_line(Vector2(20, py), Vector2(size.x - 20, py), Color(0.13, 0.25, 0.28, 0.28), 1.0)
		# Stylised district/road network; the route is drawn as a connected road-following grid path.
		var roads := [Vector2(-0.46,0),Vector2(-0.30,0),Vector2(-0.12,0),Vector2(0.05,0),Vector2(0.23,0),Vector2(0.43,0),
			Vector2(0,-0.44),Vector2(0,-0.25),Vector2(0,-0.08),Vector2(0,0.12),Vector2(0,0.30),Vector2(0,0.46),
			Vector2(-0.30,-0.25),Vector2(-0.12,-0.25),Vector2(0.23,0.30),Vector2(0.43,0.30)]
		for p in roads:
			var q := center + Vector2(p.x * size.x, p.y * size.y)
			draw_circle(q, 4.0, Color(0.34,0.48,0.48,0.8))
		if is_instance_valid(director.actor):
			var start := director.world_to_map(director.current_actor_position(), size)
			draw_circle(start, 7.0, Color(0.22,0.88,1.0))
			draw_arc(start, 11.0, 0.0, TAU, 32, Color(0.22,0.88,1.0), 2.0)
			if director.has_waypoint:
				var finish := director.world_to_map(director.waypoint, size)
				var points := director.route_points(start, finish, size)
				for i in range(points.size()-1):
					draw_line(points[i], points[i+1], Color(0.98,0.72,0.20), 5.0, true)
				draw_circle(finish, 8.0, Color(1.0,0.35,0.22))
				draw_arc(finish, 15.0, 0.0, TAU, 32, Color(1.0,0.72,0.28), 2.0)
		draw_string(ThemeDB.fallback_font, Vector2(24,34), "DHAKA VELOCITY  /  CITY NAVIGATION", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.72,0.91,0.94))
		draw_string(ThemeDB.fallback_font, Vector2(24,size.y-24), "TAP ANYWHERE TO SET WAYPOINT  •  ESC / CLOSE TO RETURN", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.58,0.75,0.79))

func setup(world: Node3D, player_node: Node3D, car_node: Node3D) -> void:
	world_root = world
	actor = player_node
	vehicle = car_node
	_build_ui(world)

func _build_ui(world: Node3D) -> void:
	map_layer = CanvasLayer.new()
	map_layer.name = "Open_World_Map_UI"
	map_layer.layer = 70
	world.add_child(map_layer)
	var toggle := Button.new()
	toggle.text = "MAP  /  GPS"
	toggle.position = Vector2(18, 18)
	toggle.size = Vector2(132, 46)
	toggle.z_index = 4
	toggle.pressed.connect(toggle_map)
	map_layer.add_child(toggle)
	map_panel = Panel.new()
	map_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	map_panel.visible = false
	map_panel.z_index = 10
	map_layer.add_child(map_panel)
	var canvas := WorldMapCanvas.new()
	canvas.director = self
	canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.offset_left = 12
	canvas.offset_top = 12
	canvas.offset_right = -12
	canvas.offset_bottom = -12
	map_panel.add_child(canvas)
	var close := Button.new()
	close.text = "CLOSE MAP"
	close.anchor_left = 1.0
	close.anchor_right = 1.0
	close.offset_left = -142
	close.offset_right = -18
	close.offset_top = 48
	close.offset_bottom = 92
	close.z_index = 12
	close.pressed.connect(toggle_map)
	map_panel.add_child(close)
	info_label = Label.new()
	info_label.position = Vector2(24, 58)
	info_label.add_theme_color_override("font_color", Color(0.9,0.95,0.92))
	info_label.z_index = 12
	map_panel.add_child(info_label)

func toggle_map() -> void:
	map_open = not map_open
	map_panel.visible = map_open
	if map_open: _refresh_map()

func current_actor_position() -> Vector3:
	if is_instance_valid(world_root) and bool(world_root.get("driving")) and is_instance_valid(vehicle):
		return vehicle.global_position
	if is_instance_valid(actor):
		return actor.global_position
	return Vector3.ZERO

func world_to_map(p: Vector3, canvas_size: Vector2) -> Vector2:
	return Vector2(canvas_size.x * 0.5 + p.x / (MAP_HALF_EXTENT * 2.0) * canvas_size.x,
		canvas_size.y * 0.5 + p.z / (MAP_HALF_EXTENT * 2.0) * canvas_size.y)

func map_to_world(p: Vector2, canvas_size: Vector2) -> Vector3:
	return Vector3((p.x / maxf(canvas_size.x,1.0)-0.5)*MAP_HALF_EXTENT*2.0, 0.25,
		(p.y / maxf(canvas_size.y,1.0)-0.5)*MAP_HALF_EXTENT*2.0)

func set_waypoint_from_map(p: Vector2, canvas_size: Vector2) -> void:
	waypoint = map_to_world(p, canvas_size)
	has_waypoint = true
	_update_world_marker()
	_update_world_route_line()
	_refresh_map()
	map_panel.queue_redraw()

func _update_world_marker() -> void:
	if not is_instance_valid(route_marker):
		route_marker = MeshInstance3D.new()
		route_marker.name = "GPS_Waypoint_Beacon"
		var mesh := CylinderMesh.new()
		mesh.top_radius = 0.45
		mesh.bottom_radius = 0.45
		mesh.height = 5.0
		route_marker.mesh = mesh
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(1.0,0.42,0.08)
		mat.emission_enabled = true
		mat.emission = Color(1.0,0.24,0.04)
		mat.emission_energy_multiplier = 2.0
		route_marker.material_override = mat
		world_root.add_child(route_marker)
	route_marker.global_position = waypoint + Vector3.UP * 2.5
	route_marker.visible = has_waypoint

func route_points(start: Vector2, finish: Vector2, canvas_size: Vector2) -> PackedVector2Array:
	# A* road-grid routing: no diagonal shortcuts, so the GPS line follows connected
	# city-street corridors rather than cutting straight across blocks.
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(0, 0, 25, 25)
	grid.cell_size = Vector2.ONE
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	grid.update()
	for y in range(25):
		for x in range(25):
			grid.set_point_solid(Vector2i(x,y), true)
	# A connected multi-district street grid: primary avenues and cross streets.
	# Routing is constrained to these corridors instead of drawing a free-space shortcut.
	for road_x in [2,6,10,14,18,22]:
		for y in range(25):
			grid.set_point_solid(Vector2i(road_x,y), false)
	for road_y in [2,6,10,14,18,22]:
		for x in range(25):
			grid.set_point_solid(Vector2i(x,road_y), false)
	var start_raw := Vector2i(clampi(int(round(start.x / maxf(canvas_size.x,1.0) * 24.0)),0,24),
		clampi(int(round(start.y / maxf(canvas_size.y,1.0) * 24.0)),0,24))
	var finish_raw := Vector2i(clampi(int(round(finish.x / maxf(canvas_size.x,1.0) * 24.0)),0,24),
		clampi(int(round(finish.y / maxf(canvas_size.y,1.0) * 24.0)),0,24))
	var start_id := _nearest_road_cell(start_raw)
	var finish_id := _nearest_road_cell(finish_raw)
	var cells := grid.get_id_path(start_id, finish_id)
	var out := PackedVector2Array([start])
	for cell in cells:
		var point := Vector2(float(cell.x) / 24.0 * canvas_size.x, float(cell.y) / 24.0 * canvas_size.y)
		out = _append_orthogonal_point(out, point)
	out = _append_orthogonal_point(out, finish)
	return out


func _append_orthogonal_point(points: PackedVector2Array, target: Vector2) -> PackedVector2Array:
	var result := points
	if result.is_empty():
		result.append(target)
		return result
	var previous: Vector2 = result[result.size() - 1]
	if absf(target.x - previous.x) > 0.01 and absf(target.y - previous.y) > 0.01:
		# Snap the connector through a right-angle bend so GPS never cuts a block corner.
		result.append(Vector2(target.x, previous.y))
	if result[result.size() - 1].distance_to(target) > 0.01:
		result.append(target)
	return result

func _nearest_road_cell(origin: Vector2i) -> Vector2i:
	var best := Vector2i(2,2)
	var best_distance := 9999
	for road in [2,6,10,14,18,22]:
		var horizontal := Vector2i(clampi(origin.x,0,24),road)
		var vertical := Vector2i(road,clampi(origin.y,0,24))
		var hd := absi(origin.x-horizontal.x)+absi(origin.y-horizontal.y)
		var vd := absi(origin.x-vertical.x)+absi(origin.y-vertical.y)
		if hd < best_distance:
			best_distance = hd
			best = horizontal
		if vd < best_distance:
			best_distance = vd
			best = vertical
	return best

func _update_world_route_line() -> void:
	if not has_waypoint or not is_instance_valid(world_root):
		if is_instance_valid(route_line):
			route_line.visible = false
		return
	if not is_instance_valid(route_line):
		route_line = MeshInstance3D.new()
		route_line.name = "GPS_Route_Line"
		world_root.add_child(route_line)
	var mesh := ImmediateMesh.new()
	var size := Vector2(1000.0,1000.0)
	var start := world_to_map(current_actor_position(),size)
	var finish := world_to_map(waypoint,size)
	var points := route_points(start,finish,size)
	mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	for point in points:
		var world_point := map_to_world(point,size)
		mesh.surface_add_vertex(Vector3(world_point.x,0.85,world_point.z))
	mesh.surface_end()
	route_line.mesh = mesh
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(1.0,0.63,0.12,0.92)
	material.emission_enabled = true
	material.emission = Color(1.0,0.35,0.05)
	material.emission_energy_multiplier = 1.5
	route_line.material_override = material
	route_line.visible = true
	last_route_actor_position = current_actor_position()

func _refresh_map() -> void:
	if not is_instance_valid(map_panel): return
	var canvas := map_panel.get_child(0) as Control
	if is_instance_valid(canvas): canvas.queue_redraw()
	if has_waypoint and is_instance_valid(actor):
		var current := current_actor_position()
		var start_map := world_to_map(current, Vector2(1000.0,1000.0))
		var finish_map := world_to_map(waypoint, Vector2(1000.0,1000.0))
		var path := route_points(start_map, finish_map, Vector2(1000.0,1000.0))
		var route_distance := 0.0
		for point_index in range(1,path.size()):
			route_distance += path[point_index-1].distance_to(path[point_index]) * (MAP_HALF_EXTENT * 2.0 / 1000.0)
		var delta := waypoint - current
		var bearing := fposmod(rad_to_deg(atan2(delta.x, delta.z)),360.0)
		info_label.text = "GPS DESTINATION  •  ROUTE %.0f m  •  BEARING %.0f°" % [route_distance,bearing]
	else:
		info_label.text = "SELECT A DESTINATION ON THE MAP"

func _process(_delta: float) -> void:
	if has_waypoint and current_actor_position().distance_to(last_route_actor_position) >= 2.5:
		_update_world_route_line()
	if map_open: _refresh_map()
