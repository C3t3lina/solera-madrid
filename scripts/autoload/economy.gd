extends Node
## Caja y libro de movimientos. Las tiendas futuras cuelgan de economy.json sin cambiar esto.

var balance: int = 0
var ledger: Array = []
## Cada movimiento, para quien lleve las cuentas del pueblo.
signal moved(kind: String, amount: int, reason: String)

func _ready() -> void:
	reset()


func reset() -> void:
	balance = int(GameData.num("economy.start_cash", 180))
	ledger.clear()
	EventBus.money_changed.emit(balance)


func credit(amount: int, reason: String) -> void:
	var value := maxi(0, amount)
	balance += value
	_record("credit", value, reason)
	EventBus.money_changed.emit(balance)


func debit(amount: int, reason: String) -> int:
	var value := mini(maxi(0, amount), balance)
	balance -= value
	_record("debit", value, reason)
	EventBus.money_changed.emit(balance)
	return value


func apply_ratio_loss(ratio: float, reason: String) -> int:
	var loss := int(round(float(balance) * clampf(ratio, 0.0, 1.0)))
	return debit(loss, reason)


func loss_on_death() -> int:
	return apply_ratio_loss(GameData.num("economy.death_loss_ratio", 0.5), "muerte")


func loss_on_arrest() -> int:
	return apply_ratio_loss(GameData.num("economy.arrest_loss_ratio", 0.4), "detencion")


func format_money(amount: int = -1) -> String:
	var value := balance if amount < 0 else amount
	var raw := str(value)
	var grouped := ""
	var count := 0
	for i in range(raw.length() - 1, -1, -1):
		if count > 0 and count % 3 == 0:
			grouped = "." + grouped
		grouped = raw[i] + grouped
		count += 1
	return "%s %s" % [str(GameData.economy_def.get("symbol", "S")), grouped]


func export_state() -> Dictionary:
	return {"balance": balance, "ledger": ledger.duplicate(true)}


func import_state(state: Dictionary) -> void:
	balance = maxi(0, int(state.get("balance", balance)))
	ledger = state.get("ledger", []).duplicate(true)
	EventBus.money_changed.emit(balance)


func _record(kind: String, amount: int, reason: String) -> void:
	ledger.append({"kind": kind, "amount": amount, "reason": reason, "balance": balance})
	if ledger.size() > 200:
		ledger.pop_front()
	moved.emit(kind, amount, reason)
