extends RefCounted
const BUSINESS_CATALOG: Array[Dictionary] = [
	{"id":"riverport_courier","name":"RIVERPORT COURIER DEPOT","kind":"LOGISTICS COMPANY","price":30000,"income":450},
	{"id":"velocity_workshop","name":"VELOCITY PERFORMANCE WORKSHOP","kind":"AUTOMOTIVE BUSINESS","price":45000,"income":600},
	{"id":"metro_market","name":"METRO CORNER MARKET","kind":"RETAIL BUSINESS","price":22000,"income":320}
]
const INCOME_INTERVAL_SECONDS := 300.0
var owned: Array[bool] = [false,false,false]
var pending_income: Array[int] = [0,0,0]
var income_timers: Array[float] = [0.0,0.0,0.0]
var upgrade_levels: Array[int] = [0,0,0]
func get_business_count() -> int:
	return BUSINESS_CATALOG.size()
func get_business_info(index: int) -> Dictionary:
	if index < 0 or index >= BUSINESS_CATALOG.size(): return {}
	var info: Dictionary = BUSINESS_CATALOG[index].duplicate(true)
	info["owned"] = owned[index]
	info["pending"] = pending_income[index]
	info["upgrade_level"] = upgrade_levels[index]
	info["upgrade_cost"] = get_upgrade_cost(index)
	info["income_per_cycle"] = int(round(float(BUSINESS_CATALOG[index]["income"]) * (1.0 + float(upgrade_levels[index]) * 0.30)))
	return info
func purchase(index: int, cash: int) -> Dictionary:
	if index < 0 or index >= BUSINESS_CATALOG.size(): return {"success":false,"cash_after":maxi(0,cash),"shortfall":0,"reason":"invalid_business"}
	var safe_cash := maxi(0,cash)
	var price := int(BUSINESS_CATALOG[index]["price"])
	if owned[index]: return {"success":false,"cash_after":safe_cash,"shortfall":0,"reason":"already_owned"}
	if safe_cash < price: return {"success":false,"cash_after":safe_cash,"shortfall":price-safe_cash,"reason":"insufficient_funds"}
	owned[index] = true
	pending_income[index] = 0
	income_timers[index] = 0.0
	return {"success":true,"cash_after":safe_cash-price,"shortfall":0,"reason":"purchased"}
func get_upgrade_cost(index: int) -> int:
	if index < 0 or index >= BUSINESS_CATALOG.size() or upgrade_levels[index] >= 3: return 0
	return int(ceil(float(BUSINESS_CATALOG[index]["price"]) * (0.20 + float(upgrade_levels[index]) * 0.12)))
func upgrade(index: int, cash: int) -> Dictionary:
	if index < 0 or index >= BUSINESS_CATALOG.size(): return {"success":false,"cash_after":maxi(0,cash),"reason":"invalid_business"}
	var safe_cash := maxi(0,cash)
	if not owned[index]: return {"success":false,"cash_after":safe_cash,"reason":"not_owned"}
	if upgrade_levels[index] >= 3: return {"success":false,"cash_after":safe_cash,"reason":"max_level"}
	var cost := get_upgrade_cost(index)
	if safe_cash < cost: return {"success":false,"cash_after":safe_cash,"reason":"insufficient_funds","shortfall":cost-safe_cash}
	upgrade_levels[index] += 1
	return {"success":true,"cash_after":safe_cash-cost,"level":upgrade_levels[index],"reason":"upgraded"}
func advance(delta: float) -> void:
	if delta <= 0.0: return
	for index in range(BUSINESS_CATALOG.size()):
		if not owned[index]: continue
		income_timers[index] += delta
		while income_timers[index] >= INCOME_INTERVAL_SECONDS:
			income_timers[index] -= INCOME_INTERVAL_SECONDS
			pending_income[index] += int(round(float(BUSINESS_CATALOG[index]["income"]) * (1.0 + float(upgrade_levels[index]) * 0.30)))
func collect_income(index: int) -> int:
	if index < 0 or index >= BUSINESS_CATALOG.size() or not owned[index]: return 0
	var amount := pending_income[index]
	pending_income[index] = 0
	return amount
func get_save_data() -> Dictionary:
	return {"owned":owned.duplicate(),"pending_income":pending_income.duplicate(),"income_timers":income_timers.duplicate(),"upgrade_levels":upgrade_levels.duplicate()}
func load_save_data(data: Variant) -> void:
	if not data is Dictionary: return
	var saved_owned: Array = data.get("owned",[])
	var saved_pending: Array = data.get("pending_income",[])
	var saved_timers: Array = data.get("income_timers",[])
	var saved_upgrades: Array = data.get("upgrade_levels",[])
	for index in range(BUSINESS_CATALOG.size()):
		if index < saved_owned.size(): owned[index] = bool(saved_owned[index])
		if index < saved_pending.size(): pending_income[index] = maxi(0,int(saved_pending[index]))
		if index < saved_timers.size(): income_timers[index] = clampf(float(saved_timers[index]),0.0,INCOME_INTERVAL_SECONDS)
		if index < saved_upgrades.size(): upgrade_levels[index] = clampi(int(saved_upgrades[index]),0,3)
