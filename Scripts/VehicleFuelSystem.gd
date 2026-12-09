extends RefCounted

const GRADE_NAMES: Array[String] = ["REGULAR", "PREMIUM", "RACING"]
const PRICE_PER_PERCENT: Array[int] = [2, 3, 4]
const CONSUMPTION_MULTIPLIERS: Array[float] = [1.0, 0.96, 1.08]
const POWER_MULTIPLIERS: Array[float] = [1.0, 1.04, 1.09]


func get_grade_count() -> int:
	return GRADE_NAMES.size()


func get_grade_name(index: int) -> String:
	return GRADE_NAMES[clampi(index, 0, GRADE_NAMES.size() - 1)]


func get_consumption_multiplier(index: int) -> float:
	return CONSUMPTION_MULTIPLIERS[clampi(index, 0, CONSUMPTION_MULTIPLIERS.size() - 1)]


func get_power_multiplier(index: int) -> float:
	return POWER_MULTIPLIERS[clampi(index, 0, POWER_MULTIPLIERS.size() - 1)]


func get_refuel_quote(current_fuel: float, grade_index: int, discount_rate: float = 0.0) -> int:
	var missing_percent := maxf(0.0, 100.0 - clampf(current_fuel, 0.0, 100.0))
	var unit_price := PRICE_PER_PERCENT[clampi(grade_index, 0, PRICE_PER_PERCENT.size() - 1)]
	return int(ceil(missing_percent * float(unit_price) * (1.0 - clampf(discount_rate, 0.0, 0.5))))


func purchase_refuel(current_fuel: float, cash: int, grade_index: int, discount_rate: float = 0.0) -> Dictionary:
	var safe_fuel := clampf(current_fuel, 0.0, 100.0)
	var safe_cash := maxi(0, cash)
	var unit_price := float(PRICE_PER_PERCENT[clampi(grade_index, 0, PRICE_PER_PERCENT.size() - 1)]) * (1.0 - clampf(discount_rate, 0.0, 0.5))
	if safe_fuel >= 99.99 or safe_cash <= 0 or unit_price <= 0.0:
		return {"added": 0, "cost": 0, "fuel_after": safe_fuel, "cash_after": safe_cash}
	var affordable_percent := floori(float(safe_cash) / unit_price)
	var added := mini(int(ceil(100.0 - safe_fuel)), affordable_percent)
	if added <= 0:
		return {"added": 0, "cost": 0, "fuel_after": safe_fuel, "cash_after": safe_cash}
	var cost := mini(safe_cash, int(ceil(float(added) * unit_price)))
	return {"added": added, "cost": cost, "fuel_after": minf(100.0, safe_fuel + float(added)), "cash_after": safe_cash - cost}
