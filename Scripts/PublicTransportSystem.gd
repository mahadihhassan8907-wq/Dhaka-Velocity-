extends RefCounted
const BUS_ROUTES: Array[Dictionary] = [
	{"name":"METRO LOOP","speed":8.5,"points":[
		{"position":Vector3(-89.5,0.0,-89.5),"stop":false},{"position":Vector3(0.0,0.0,-89.5),"stop":true},{"position":Vector3(89.5,0.0,-89.5),"stop":false},{"position":Vector3(89.5,0.0,0.0),"stop":true},{"position":Vector3(89.5,0.0,89.5),"stop":false},{"position":Vector3(0.0,0.0,89.5),"stop":true},{"position":Vector3(-89.5,0.0,89.5),"stop":false},{"position":Vector3(-89.5,0.0,0.0),"stop":true}
	]},
	{"name":"AIRPORT FEEDER","speed":10.0,"points":[
		{"position":Vector3(300.0,0.0,-89.5),"stop":false},{"position":Vector3(300.0,0.0,0.0),"stop":true},{"position":Vector3(300.0,0.0,89.5),"stop":false},{"position":Vector3(150.0,0.0,89.5),"stop":true},{"position":Vector3(0.0,0.0,89.5),"stop":false},{"position":Vector3(0.0,0.0,0.0),"stop":true},{"position":Vector3(0.0,0.0,-89.5),"stop":false},{"position":Vector3(150.0,0.0,-89.5),"stop":true}
	]},
	{"name":"NORTH CAMPUS SHUTTLE","speed":8.0,"points":[
		{"position":Vector3(0.0,0.0,-340.0),"stop":false},{"position":Vector3(0.0,0.0,-405.0),"stop":true},{"position":Vector3(0.0,0.0,-470.0),"stop":true},{"position":Vector3(0.0,0.0,-520.0),"stop":true},{"position":Vector3(0.0,0.0,-570.0),"stop":true},{"position":Vector3(0.0,0.0,-520.0),"stop":false},{"position":Vector3(0.0,0.0,-470.0),"stop":true},{"position":Vector3(0.0,0.0,-405.0),"stop":true}
	]}
]
var route_indices: Array[int] = [1,1,1]
var dwell_remaining: Array[float] = [0.0,0.0,0.0]
func get_bus_count() -> int:
	return BUS_ROUTES.size()
func get_bus_info(index: int) -> Dictionary:
	if index < 0 or index >= BUS_ROUTES.size(): return {}
	return {"route_name":String(BUS_ROUTES[index]["name"]),"initial_position":BUS_ROUTES[index]["points"][0]["position"]}
func advance(index: int, current_position: Vector3, delta: float) -> Dictionary:
	if index < 0 or index >= BUS_ROUTES.size() or delta <= 0.0: return {}
	if dwell_remaining[index] > 0.0:
		var dwell_used := minf(delta,dwell_remaining[index])
		dwell_remaining[index] = maxf(0.0,dwell_remaining[index]-dwell_used)
		delta -= dwell_used
		if delta <= 0.0:
			return {"position":current_position,"direction":Vector3.ZERO,"stopped":true,"route_name":String(BUS_ROUTES[index]["name"])}
	var points: Array = BUS_ROUTES[index]["points"]
	var target_info: Dictionary = points[route_indices[index]]
	var target: Vector3 = target_info["position"]
	var direction := (target-current_position).normalized()
	var next_position := current_position.move_toward(target,float(BUS_ROUTES[index]["speed"])*delta)
	if current_position.distance_to(target) <= float(BUS_ROUTES[index]["speed"])*delta+0.05:
		next_position = target
		if bool(target_info["stop"]): dwell_remaining[index] = 3.5
		route_indices[index] = (route_indices[index]+1)%points.size()
	return {"position":next_position,"direction":direction,"stopped":dwell_remaining[index]>0.0,"route_name":String(BUS_ROUTES[index]["name"])}
