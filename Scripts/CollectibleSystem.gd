extends RefCounted
const TOKEN_LOCATIONS: Array[Vector3] = [
	Vector3(-90.0,0.0,-90.0),Vector3(90.0,0.0,-90.0),Vector3(90.0,0.0,90.0),Vector3(-90.0,0.0,90.0),
	Vector3(-145.0,0.0,178.0),Vector3(180.0,0.0,175.0),Vector3(180.0,0.0,-175.0),Vector3(-130.0,0.0,-178.0),
	Vector3(350.0,0.0,90.0),Vector3(-25.0,0.0,205.0),Vector3(255.0,0.0,155.0),Vector3(-255.0,0.0,155.0)
]
const TOKEN_REWARD := 75
var collected: Array[bool] = []
func _init() -> void:
	collected.resize(TOKEN_LOCATIONS.size())
	collected.fill(false)
func get_count() -> int:
	return TOKEN_LOCATIONS.size()
func get_location(index: int) -> Vector3:
	if index < 0 or index >= TOKEN_LOCATIONS.size(): return Vector3.ZERO
	return TOKEN_LOCATIONS[index]
func is_collected(index: int) -> bool:
	return index < 0 or index >= collected.size() or collected[index]
func get_collected_count() -> int:
	var total := 0
	for value in collected:
		if value: total += 1
	return total
func collect(index: int) -> Dictionary:
	if index < 0 or index >= collected.size(): return {"success":false,"reason":"invalid_token"}
	if collected[index]: return {"success":false,"reason":"already_collected"}
	collected[index] = true
	var count := get_collected_count()
	return {"success":true,"reward":TOKEN_REWARD,"collected_count":count,"total":collected.size(),"all_collected":count == collected.size()}
func get_save_data() -> Dictionary:
	return {"collected":collected.duplicate()}
func load_save_data(data: Variant) -> void:
	if not data is Dictionary: return
	var saved: Array = data.get("collected",[])
	for index in range(mini(saved.size(),collected.size())):
		collected[index] = bool(saved[index])
