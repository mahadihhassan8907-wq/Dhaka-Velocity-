extends RefCounted
const HOTEL_CHECK_IN_COST := 120
const DRIVING_LESSON_COSTS: Array[int] = [600,1200,2000]
func hotel_check_in(cash: int, current_stamina: float) -> Dictionary:
	var safe_cash := maxi(0,cash)
	if current_stamina >= 99.5: return {"success":false,"cash_after":safe_cash,"stamina_after":clampf(current_stamina,0.0,100.0),"reason":"already_rested"}
	if safe_cash < HOTEL_CHECK_IN_COST: return {"success":false,"cash_after":safe_cash,"stamina_after":clampf(current_stamina,0.0,100.0),"reason":"insufficient_funds","shortfall":HOTEL_CHECK_IN_COST-safe_cash}
	return {"success":true,"cash_after":safe_cash-HOTEL_CHECK_IN_COST,"stamina_after":100.0,"reason":"checked_in"}
func train_driving(cash: int, current_level: int) -> Dictionary:
	var safe_cash := maxi(0,cash)
	var level := clampi(current_level,0,DRIVING_LESSON_COSTS.size())
	if level >= DRIVING_LESSON_COSTS.size(): return {"success":false,"cash_after":safe_cash,"level":level,"reason":"max_level"}
	var cost := DRIVING_LESSON_COSTS[level]
	if safe_cash < cost: return {"success":false,"cash_after":safe_cash,"level":level,"reason":"insufficient_funds","shortfall":cost-safe_cash}
	return {"success":true,"cash_after":safe_cash-cost,"level":level+1,"reason":"trained"}
