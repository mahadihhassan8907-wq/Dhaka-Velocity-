extends Node
## Road-graph route planner for authored traffic lanes. Nodes are authored with
## metadata "road_graph_node" (String); optional "road_graph_neighbors" lists
## adjacent node IDs. Vehicles may set "traffic_route_destination" to request a route.
var graph: Dictionary = {}
var positions: Dictionary = {}
var route_assignments := 0
var route_failures := 0
var scan_clock := 0.0
var scan_interval := 1.0


func _ready() -> void:
	_discover_authored_graph()


func _process(delta: float) -> void:
	scan_clock += delta
	if scan_clock < scan_interval:
		return
	scan_clock = 0.0
	_discover_authored_graph()
	_assign_vehicle_routes()


func register_node(node_id: String, world_position: Vector3) -> void:
	if node_id.strip_edges().is_empty():
		return
	positions[node_id] = world_position
	if not graph.has(node_id):
		graph[node_id] = []


func connect_nodes(from_id: String, to_id: String, bidirectional: bool = true) -> void:
	if not positions.has(from_id) or not positions.has(to_id) or from_id == to_id:
		return
	var outgoing: Array = graph.get(from_id, [])
	if not outgoing.has(to_id):
		outgoing.append(to_id)
	graph[from_id] = outgoing
	if bidirectional:
		var incoming: Array = graph.get(to_id, [])
		if not incoming.has(from_id):
			incoming.append(from_id)
		graph[to_id] = incoming


func find_route(start_id: String, destination_id: String) -> Array:
	if not graph.has(start_id) or not graph.has(destination_id):
		return []
	var distances: Dictionary = {start_id: 0.0}
	var previous: Dictionary = {}
	var unvisited: Array[String] = []
	for key in graph.keys():
		unvisited.append(String(key))
	while not unvisited.is_empty():
		var best_id := ""
		var best_distance := INF
		for candidate in unvisited:
			var distance := float(distances.get(candidate, INF))
			if distance < best_distance:
				best_distance = distance
				best_id = candidate
		if best_id.is_empty() or best_distance == INF:
			break
		unvisited.erase(best_id)
		if best_id == destination_id:
			break
		for neighbor_variant in graph.get(best_id, []):
			var neighbor := String(neighbor_variant)
			if not unvisited.has(neighbor):
				continue
			var edge_cost: float = positions[best_id].distance_to(positions[neighbor])
			var candidate_distance := best_distance + maxf(edge_cost, 0.01)
			if candidate_distance < float(distances.get(neighbor, INF)):
				distances[neighbor] = candidate_distance
				previous[neighbor] = best_id
	if not distances.has(destination_id):
		return []
	var path: Array[String] = [destination_id]
	var cursor := destination_id
	while cursor != start_id:
		if not previous.has(cursor):
			return []
		cursor = String(previous[cursor])
		path.push_front(cursor)
	return path


func _discover_authored_graph() -> void:
	var root := get_parent()
	if root == null:
		return
	for candidate in root.find_children("*", "Node3D", true, false):
		if not candidate.has_meta("road_graph_node"):
			continue
		var node_id := String(candidate.get_meta("road_graph_node"))
		register_node(node_id, candidate.global_position)
		var neighbors: Array = candidate.get_meta("road_graph_neighbors", [])
		for neighbor in neighbors:
			if positions.has(String(neighbor)):
				connect_nodes(node_id, String(neighbor), false)
	# Resolve links in a second pass so authored node order does not matter.
	for candidate in root.find_children("*", "Node3D", true, false):
		if not candidate.has_meta("road_graph_node"):
			continue
		var node_id := String(candidate.get_meta("road_graph_node"))
		for neighbor in candidate.get_meta("road_graph_neighbors", []):
			if positions.has(String(neighbor)):
				connect_nodes(node_id, String(neighbor), false)


func _assign_vehicle_routes() -> void:
	var root := get_parent()
	if root == null or positions.is_empty():
		return
	for candidate in root.find_children("*", "Node3D", true, false):
		if not candidate.has_meta("traffic_route_destination"):
			continue
		if not candidate.has_meta("traffic_vehicle") and not candidate.name.to_lower().contains("traffic"):
			continue
		var destination := String(candidate.get_meta("traffic_route_destination"))
		var start := _nearest_node(candidate.global_position)
		var route := find_route(start, destination)
		if route.is_empty():
			route_failures += 1
			candidate.set_meta("traffic_route_status", "unreachable")
			continue
		candidate.set_meta("traffic_route_nodes", route)
		candidate.set_meta("traffic_route_target", positions[route[1]] if route.size() > 1 else positions[route[0]])
		candidate.set_meta("traffic_route_status", "planned")
		route_assignments += 1


func _nearest_node(world_position: Vector3) -> String:
	var nearest := ""
	var nearest_distance := INF
	for node_id_variant in positions.keys():
		var node_id := String(node_id_variant)
		var distance := world_position.distance_squared_to(positions[node_id])
		if distance < nearest_distance:
			nearest_distance = distance
			nearest = node_id
	return nearest


func get_audit() -> Dictionary:
	var edge_count := 0
	for links in graph.values():
		edge_count += links.size()
	return {"road_nodes": positions.size(), "directed_edges": edge_count, "route_assignments": route_assignments, "route_failures": route_failures, "planner": "distance_weighted_dijkstra"}
