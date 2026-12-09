extends RefCounted

const INACTIVE := 0
const WAITING_FOR_PICKUP := 1
const PASSENGER_ONBOARD := 2
const COMPLETED := 3
const CANCELLED := 4
var state := INACTIVE

func start() -> void:
	state = WAITING_FOR_PICKUP

func pickup(is_driving: bool) -> bool:
	if state != WAITING_FOR_PICKUP or not is_driving:
		return false
	state = PASSENGER_ONBOARD
	return true

func deliver(is_driving: bool) -> bool:
	if state != PASSENGER_ONBOARD or not is_driving:
		return false
	state = COMPLETED
	return true

func cancel() -> void:
	if state == WAITING_FOR_PICKUP or state == PASSENGER_ONBOARD:
		state = CANCELLED

func reset() -> void:
	state = INACTIVE

func is_passenger_onboard() -> bool:
	return state == PASSENGER_ONBOARD
