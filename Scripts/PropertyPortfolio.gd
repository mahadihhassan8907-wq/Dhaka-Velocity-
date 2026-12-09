extends RefCounted
const PROPERTY_CATALOG: Array[Dictionary] = [
	{"id":"gulshan_sky","name":"GULSHAN SKY RESIDENCE","kind":"LUXURY APARTMENT","price":42000,"rent":420},
	{"id":"riverfront_villa","name":"RIVERFRONT VILLA","kind":"WATERFRONT HOUSE","price":68000,"rent":680},
	{"id":"motijheel_loft","name":"MOTIJHEEL BUSINESS LOFT","kind":"COMMERCIAL SUITE","price":56000,"rent":560}
]
const RENT_INTERVAL_SECONDS := 240.0
var owned: Array[bool] = [false,false,false]
var pending_rent: Array[int] = [0,0,0]
var rent_timers: Array[float] = [0.0,0.0,0.0]
func get_property_count() -> int:
	return PROPERTY_CATALOG.size()
func get_property_info(index: int) -> Dictionary:
	if index < 0 or index >= PROPERTY_CATALOG.size(): return {}
	var info: Dictionary = PROPERTY_CATALOG[index].duplicate(true)
	info["owned"] = owned[index]
	info["pending"] = pending_rent[index]
	return info
func purchase(index: int, cash: int) -> Dictionary:
	if index < 0 or index >= PROPERTY_CATALOG.size(): return {"success":false,"cash_after":maxi(0,cash),"shortfall":0,"reason":"invalid"}
	var safe_cash := maxi(0,cash)
	var price := int(PROPERTY_CATALOG[index]["price"])
	if owned[index]: return {"success":false,"cash_after":safe_cash,"shortfall":0,"reason":"owned"}
	if safe_cash < price: return {"success":false,"cash_after":safe_cash,"shortfall":price-safe_cash,"reason":"insufficient_funds"}
	owned[index] = true
	pending_rent[index] = 0
	rent_timers[index] = 0.0
	return {"success":true,"cash_after":safe_cash-price,"shortfall":0,"reason":"purchased"}
func advance(delta: float) -> void:
	if delta <= 0.0: return
	for index in range(PROPERTY_CATALOG.size()):
		if not owned[index]: continue
		rent_timers[index] += delta
		while rent_timers[index] >= RENT_INTERVAL_SECONDS:
			rent_timers[index] -= RENT_INTERVAL_SECONDS
			pending_rent[index] += int(PROPERTY_CATALOG[index]["rent"])
func collect_rent(index: int) -> int:
	if index < 0 or index >= PROPERTY_CATALOG.size() or not owned[index]: return 0
	var amount := pending_rent[index]
	pending_rent[index] = 0
	return amount
func get_save_data() -> Dictionary:
	return {"owned":owned.duplicate(),"pending_rent":pending_rent.duplicate(),"rent_timers":rent_timers.duplicate()}
func load_save_data(data: Variant) -> void:
	if not data is Dictionary: return
	var saved_owned: Array = data.get("owned",[])
	var saved_pending: Array = data.get("pending_rent",[])
	var saved_timers: Array = data.get("rent_timers",[])
	for index in range(PROPERTY_CATALOG.size()):
		if index < saved_owned.size(): owned[index] = bool(saved_owned[index])
		if index < saved_pending.size(): pending_rent[index] = maxi(0,int(saved_pending[index]))
		if index < saved_timers.size(): rent_timers[index] = clampf(float(saved_timers[index]),0.0,RENT_INTERVAL_SECONDS)
