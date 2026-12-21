extends RefCounted
## Auditable vehicle coverage for Dhaka Velocity's offline open world.
## "implemented" means a usable runtime class is present; a planned class is never counted as playable.

const IMPLEMENTED_CLASSES: Array[String] = [
	"compact_sedan",
	"suv",
	"motorcycle",
	"microbus",
	"cng_auto_rickshaw",
	"pickup",
	"mpv",
	"city_bus",
	"speedboat",
	"passenger_ferry",
	"fishing_boat",
	"helicopter",
	"passenger_aircraft"
]

const EXPANSION_CLASSES: Array[Dictionary] = [
	{"id":"bicycle", "group":"land", "priority":1, "dhaka_role":"commuter and cycle-race vehicle"},
	{"id":"cargo_truck", "group":"land", "priority":1, "dhaka_role":"freight and industrial traffic"},
	{"id":"delivery_van", "group":"land", "priority":1, "dhaka_role":"parcel and service jobs"},
	{"id":"taxi", "group":"land", "priority":1, "dhaka_role":"hire and passenger jobs"},
	{"id":"ambulance", "group":"emergency", "priority":1, "dhaka_role":"medical response"},
	{"id":"fire_engine", "group":"emergency", "priority":1, "dhaka_role":"fire response"},
	{"id":"police_motorcycle", "group":"emergency", "priority":2, "dhaka_role":"traffic patrol"},
	{"id":"tractor", "group":"land", "priority":3, "dhaka_role":"rural utility"},
	{"id":"speedboat", "group":"water", "priority":2, "dhaka_role":"river and coastal travel"},
	{"id":"passenger_ferry", "group":"water", "priority":2, "dhaka_role":"river transport"},
	{"id":"fishing_boat", "group":"water", "priority":2, "dhaka_role":"fishing activity"},
	{"id":"jet_ski", "group":"water", "priority":3, "dhaka_role":"water recreation"},
	{"id":"helicopter", "group":"air", "priority":3, "dhaka_role":"air travel and emergency missions"},
	{"id":"propeller_plane", "group":"air", "priority":3, "dhaka_role":"flight challenges"},
	{"id":"passenger_aircraft", "group":"air", "priority":4, "dhaka_role":"distant transport / set piece"}
]


static func get_implemented_classes() -> Array[String]:
	return IMPLEMENTED_CLASSES.duplicate()


static func get_expansion_classes() -> Array[Dictionary]:
	return EXPANSION_CLASSES.duplicate(true)


static func get_missing_classes() -> Array[String]:
	var result: Array[String] = []
	for item in EXPANSION_CLASSES:
		var class_id := String(item.get("id", ""))
		if not IMPLEMENTED_CLASSES.has(class_id):
			result.append(class_id)
	return result


static func get_missing_group_counts() -> Dictionary:
	var counts := {"land":0, "emergency":0, "water":0, "air":0}
	for item in EXPANSION_CLASSES:
		var group := String(item.get("group", ""))
		if counts.has(group):
			counts[group] = int(counts[group]) + 1
	return counts


## These classes have player-controlled transport sessions as well as ambient world actors.
static func get_ambient_world_classes() -> Array[String]:
	return ["commuter_train", "regional_aircraft", "utility_helicopter", "speedboat", "passenger_ferry", "fishing_boat"]


## Additional ambient road traffic silhouettes (not player-drivable).
static func get_ambient_road_classes() -> Array[String]:
	return ["delivery_van", "ambulance", "fire_engine", "cargo_truck"]
