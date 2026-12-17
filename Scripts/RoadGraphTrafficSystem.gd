extends RefCounted
## Data-driven road graph for the current 5x5 Dhaka mainland street grid.
## Provides deterministic route planning and lane-aware waypoint data for traffic,
## emergency response and police navigation. Runtime vehicle steering integration
## is intentionally separate so existing traffic remains stable during migration.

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


func _node_id(x_index: int, z_index: int) -> String:
	return "%d:%d" % [x_index, z_index]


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


func validate_graph() -> bool:
	if nodes.size() != 25 or adjacency.size() != nodes.size():
		return false
	for node_id in nodes.keys():
		if (adjacency[node_id] as Array).is_empty():
			return false
		for neighbour in adjacency[node_id]:
			if not adjacency.has(neighbour):
				return false
	return true
