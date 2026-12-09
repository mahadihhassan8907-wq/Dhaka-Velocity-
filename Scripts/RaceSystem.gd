extends RefCounted
const RACE_CATALOG: Array[Dictionary] = [
	{"id":"metro_sprint","name":"METRO SPRINT","start":Vector3(0.0,0.0,-96.0),"checkpoints":[Vector3(0.0,0.0,-96.0),Vector3(96.0,0.0,-96.0),Vector3(96.0,0.0,0.0),Vector3(96.0,0.0,96.0),Vector3(0.0,0.0,96.0),Vector3(-96.0,0.0,96.0),Vector3(-96.0,0.0,0.0),Vector3(-96.0,0.0,-96.0),Vector3(0.0,0.0,-96.0)],"reward":800},
	{"id":"airport_run","name":"AIRPORT RUN","start":Vector3(300.0,0.0,-60.0),"checkpoints":[Vector3(300.0,0.0,-60.0),Vector3(360.0,0.0,-60.0),Vector3(360.0,0.0,60.0),Vector3(300.0,0.0,60.0),Vector3(300.0,0.0,-60.0)],"reward":1200},
	{"id":"riverport_loop","name":"RIVERPORT LOOP","start":Vector3(0.0,0.0,175.0),"checkpoints":[Vector3(0.0,0.0,175.0),Vector3(95.0,0.0,175.0),Vector3(95.0,0.0,245.0),Vector3(0.0,0.0,245.0),Vector3(-95.0,0.0,245.0),Vector3(-95.0,0.0,175.0),Vector3(0.0,0.0,175.0)],"reward":1000}
]
var active_race := -1
var checkpoint_index := 0
var elapsed_time := 0.0
var best_times: Array[float] = [0.0,0.0,0.0]
var completed_counts: Array[int] = [0,0,0]
func get_race_count() -> int:
	return RACE_CATALOG.size()
func get_race_info(index: int) -> Dictionary:
	if index < 0 or index >= RACE_CATALOG.size(): return {}
	var info: Dictionary = RACE_CATALOG[index].duplicate(true)
	info["best_time"] = best_times[index]
	info["completed"] = completed_counts[index]
	info["checkpoint_count"] = info["checkpoints"].size() - 1
	return info
func start(index: int) -> bool:
	if active_race >= 0 or index < 0 or index >= RACE_CATALOG.size(): return false
	active_race = index
	checkpoint_index = 1
	elapsed_time = 0.0
	return true
func advance_time(delta: float) -> void:
	if active_race >= 0 and delta > 0.0: elapsed_time += delta
func get_current_checkpoint() -> Vector3:
	if active_race < 0: return Vector3.ZERO
	var route: Array = RACE_CATALOG[active_race]["checkpoints"]
	if checkpoint_index < 0 or checkpoint_index >= route.size(): return Vector3.ZERO
	return route[checkpoint_index]
func advance_checkpoint() -> Dictionary:
	if active_race < 0: return {}
	var race_index := active_race
	checkpoint_index += 1
	var route: Array = RACE_CATALOG[race_index]["checkpoints"]
	if checkpoint_index < route.size(): return {"completed":false,"checkpoint_index":checkpoint_index,"checkpoint_count":route.size()-1}
	var elapsed := elapsed_time
	var record := best_times[race_index] <= 0.0 or elapsed < best_times[race_index]
	if record: best_times[race_index] = elapsed
	completed_counts[race_index] += 1
	var result := {"completed":true,"name":String(RACE_CATALOG[race_index]["name"]),"reward":int(RACE_CATALOG[race_index]["reward"]),"time":elapsed,"best_time":best_times[race_index],"new_record":record}
	active_race = -1
	checkpoint_index = 0
	elapsed_time = 0.0
	return result
func cancel() -> void:
	active_race = -1
	checkpoint_index = 0
	elapsed_time = 0.0
func get_save_data() -> Dictionary:
	return {"best_times":best_times.duplicate(),"completed_counts":completed_counts.duplicate()}
func load_save_data(data: Variant) -> void:
	if not data is Dictionary: return
	var saved_times: Array = data.get("best_times",[])
	var saved_counts: Array = data.get("completed_counts",[])
	for index in range(RACE_CATALOG.size()):
		if index < saved_times.size(): best_times[index] = maxf(0.0,float(saved_times[index]))
		if index < saved_counts.size(): completed_counts[index] = maxi(0,int(saved_counts[index]))
