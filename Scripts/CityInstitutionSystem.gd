extends RefCounted
const HOSPITAL_TREATMENT_COST := 80
const BAIL_PER_WANTED_LEVEL := 250
func treat(cash: int, current_stamina: float) -> Dictionary:
	var safe_cash := maxi(0,cash)
	if current_stamina >= 99.5: return {"success":false,"cash_after":safe_cash,"stamina_after":clampf(current_stamina,0.0,100.0),"reason":"already_recovered"}
	if safe_cash < HOSPITAL_TREATMENT_COST: return {"success":false,"cash_after":safe_cash,"stamina_after":clampf(current_stamina,0.0,100.0),"reason":"insufficient_funds","shortfall":HOSPITAL_TREATMENT_COST-safe_cash}
	return {"success":true,"cash_after":safe_cash-HOSPITAL_TREATMENT_COST,"stamina_after":100.0,"reason":"treated"}
func pay_bail(cash: int, wanted_level: int) -> Dictionary:
	var safe_cash := maxi(0,cash)
	var safe_wanted := clampi(wanted_level,0,5)
	if safe_wanted <= 0: return {"success":false,"cash_after":safe_cash,"fine":0,"reason":"no_wanted_level"}
	var fine := safe_wanted * BAIL_PER_WANTED_LEVEL
	if safe_cash < fine: return {"success":false,"cash_after":safe_cash,"fine":fine,"reason":"insufficient_funds","shortfall":fine-safe_cash}
	return {"success":true,"cash_after":safe_cash-fine,"fine":fine,"reason":"bail_paid"}
