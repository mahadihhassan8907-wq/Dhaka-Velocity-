extends RefCounted
func deposit(cash: int, balance: int, amount: int) -> Dictionary:
	var safe_cash := maxi(0,cash)
	var safe_balance := maxi(0,balance)
	var transfer := clampi(amount,0,safe_cash)
	if transfer <= 0: return {"success":false,"cash_after":safe_cash,"balance_after":safe_balance,"amount":0,"reason":"no_cash_to_deposit"}
	return {"success":true,"cash_after":safe_cash-transfer,"balance_after":safe_balance+transfer,"amount":transfer,"reason":"deposited"}
func withdraw(cash: int, balance: int, amount: int) -> Dictionary:
	var safe_cash := maxi(0,cash)
	var safe_balance := maxi(0,balance)
	var transfer := maxi(0,amount)
	if transfer <= 0: return {"success":false,"cash_after":safe_cash,"balance_after":safe_balance,"amount":0,"reason":"invalid_amount"}
	if transfer > safe_balance: return {"success":false,"cash_after":safe_cash,"balance_after":safe_balance,"amount":0,"reason":"insufficient_balance","shortfall":transfer-safe_balance}
	return {"success":true,"cash_after":safe_cash+transfer,"balance_after":safe_balance-transfer,"amount":transfer,"reason":"withdrawn"}
