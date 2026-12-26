extends RefCounted
## Data-driven road graph for the 5x5 Metro Core plus connected mainland arterials.
## Includes shortest-route planning and lane-offset waypoints for ambient traffic,
## emergency response and police navigation.

const ROAD_COORDINATES: Array[float] = [-96.0, -48.0, 0.0, 48.0, 96.0]
const NODE_SPACING := 48.0

var nodes: Dictionary = {}
var adjacency: Dictionary = {}


func _init() -> void:
	build_grid()


func build_grid() -> void:
	nodes.clear()
	adjacency.clear()
	for x_index in range(ROAD_COORDINATES.size()):
		for z_index in range(ROAD_COORDINATES.size()):
			var node_id := _node_id(x_index, z_index)
			nodes[node_id] = Vector3(ROAD_COORDINATES[x_index], 0.0, ROAD_COORDINATES[z_index])
			adjacency[node_id] = []
			if x_index > 0:
				adjacency[node_id].append(_node_id(x_index - 1, z_index))
			if x_index < ROAD_COORDINATES.size() - 1:
				adjacency[node_id].append(_node_id(x_index + 1, z_index))
			if z_index > 0:
				adjacency[node_id].append(_node_id(x_index, z_index - 1))
			if z_index < ROAD_COORDINATES.size() - 1:
				adjacency[node_id].append(_node_id(x_index, z_index + 1))

	# Major arterial connectors physically present in the current mainland scene.
	# These named nodes connect Metro Core to the airport, defence, river and northern districts.
	_add_node("airport:west", Vector3(130.0, 0.0, 0.0))
	_add_node("airport:east", Vector3(195.0, 0.0, 0.0))
	_add_node("airport:terminal", Vector3(300.0, 0.0, 0.0))
	_connect("4:2", "airport:west")
	_connect("airport:west", "airport:east")
	_connect("airport:east", "airport:terminal")
	_add_node("airport:lakeside_south", Vector3(300.0, 0.0, 75.0))
	_add_node("airport:lakeside_north", Vector3(300.0, 0.0, 205.0))
	_add_node("lakeside:park", Vector3(300.0, 0.0, 250.0))
	_connect("airport:terminal", "airport:lakeside_south")
	_connect("airport:lakeside_south", "airport:lakeside_north")
	_connect("airport:lakeside_north", "lakeside:park")
	_add_node("defence:east", Vector3(-130.0, 0.0, 0.0))
	_add_node("defence:west", Vector3(-225.0, 0.0, 0.0))
	_add_node("defence:district", Vector3(-260.0, 0.0, 0.0))
	_connect("0:2", "defence:east")
	_connect("defence:east", "defence:west")
	_connect("defence:west", "defence:district")
	_add_node("river:north", Vector3(0.0, 0.0, 100.0))
	_add_node("river:south", Vector3(0.0, 0.0, 250.0))
	_add_node("river:port", Vector3(0.0, 0.0, 300.0))
	_connect("2:4", "river:north")
	_connect("river:north", "river:south")
	_connect("river:south", "river:port")
	_add_node("industrial:south", Vector3(0.0, 0.0, -100.0))
	_add_node("industrial:north", Vector3(0.0, 0.0, -250.0))
	_add_node("industrial:estate", Vector3(0.0, 0.0, -300.0))
	_add_node("university:south", Vector3(0.0, 0.0, -330.0))
	_add_node("university:north", Vector3(0.0, 0.0, -480.0))
	_add_node("university:campus", Vector3(0.0, 0.0, -520.0))
	_connect("2:0", "industrial:south")
	_connect("industrial:south", "industrial:north")
	_connect("industrial:north", "industrial:estate")
	_connect("industrial:estate", "university:south")
	_connect("university:south", "university:north")
	_connect("university:north", "university:campus")


func _add_node(node_id: String, position: Vector3) -> void:
	nodes[node_id] = position
	if not adjacency.has(node_id):
		adjacency[node_id] = []


func _connect(a: String, b: String) -> void:
	if not nodes.has(a) or not nodes.has(b):
		return
	if not (adjacency[a] as Array).has(b):
		adjacency[a].append(b)
	if not (adjacency[b] as Array).has(a):
		adjacency[b].append(a)


func _node_id(x_index: int, z_index: int) -> String:
	return "%d:%d" % [x_index, z_index]


func get_lane_waypoint(route: Array[String], route_index: int, lane_width: float = 2.1) -> Vector3:
	if route.is_empty():
		return Vector3.ZERO
	var safe_index := clampi(route_index, 0, route.size() - 1)
	var node_id := route[safe_index]
	var point: Vector3 = nodes.get(node_id, Vector3.ZERO)
	if safe_index == 0:
		return point
	var segment_direction := Vector3.ZERO
	if safe_index < route.size() - 1:
		segment_direction = (nodes[route[safe_index + 1]] - point).normalized()
	elif safe_index > 0:
		segment_direction = (point - nodes[route[safe_index - 1]]).normalized()
	if absf(segment_direction.x) > absf(segment_direction.z):
		point.z += signf(segment_direction.x) * lane_width
	else:
		point.x -= signf(segment_direction.z) * lane_width
	return point


func nearest_node_id(position: Vector3) -> String:
	var nearest := ""
	var best_distance := INF
	for node_id in nodes.keys():
		var point: Vector3 = nodes[node_id]
		var distance := Vector2(position.x, position.z).distance_squared_to(Vector2(point.x, point.z))
		if distance < best_distance:
			best_distance = distance
			nearest = String(node_id)
	return nearest


func find_route(start_id: String, destination_id: String) -> Array[String]:
	if not nodes.has(start_id) or not nodes.has(destination_id):
		return []
	if start_id == destination_id:
		return [start_id]
	var frontier: Array[String] = [start_id]
	var came_from: Dictionary = {start_id: ""}
	while not frontier.is_empty():
		var current: String = frontier.pop_front()
		if current == destination_id:
			break
		for neighbour_value in adjacency.get(current, []):
			var neighbour := String(neighbour_value)
			if came_from.has(neighbour):
				continue
			came_from[neighbour] = current
			frontier.append(neighbour)
	if not came_from.has(destination_id):
		return []
	var route: Array[String] = []
	var cursor := destination_id
	while not cursor.is_empty():
		route.push_front(cursor)
		cursor = String(came_from.get(cursor, ""))
	return route


func route_distance(route: Array[String]) -> float:
	var total := 0.0
	for index in range(1, route.size()):
		var a: Vector3 = nodes[route[index - 1]]
		var b: Vector3 = nodes[route[index]]
		total += a.distance_to(b)
	return total


func get_route_waypoints(route: Array[String]) -> Array[Vector3]:
	var result: Array[Vector3] = []
	for node_id in route:
		if nodes.has(node_id):
			result.append(nodes[node_id])
	return result


func get_intersection_count() -> int:
	return nodes.size()


func get_reachable_count(start_id: String = "2:2") -> int:
	if not nodes.has(start_id):
		return 0
	var visited: Dictionary = {start_id: true}
	var frontier: Array[String] = [start_id]
	while not frontier.is_empty():
		var current: String = frontier.pop_front()
		for neighbour_value in adjacency.get(current, []):
			var neighbour := String(neighbour_value)
			if visited.has(neighbour):
				continue
			visited[neighbour] = true
			frontier.append(neighbour)
	return visited.size()


func validate_graph() -> bool:
	if nodes.size() < 25 or adjacency.size() != nodes.size():
		return false
	for node_id in nodes.keys():
		if (adjacency[node_id] as Array).is_empty():
			return false
		for neighbour in adjacency[node_id]:
			if not adjacency.has(neighbour):
				return false
	return get_reachable_count() == nodes.size()
