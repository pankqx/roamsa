extends Node
## The only place where sols change hands.
## Screens ask, the ledger checks, then money and goods move together or not at all.
## A multiplayer server will take this job later, so nothing may change a balance any other way.

const OK := "ok"
const NOT_ENOUGH := "not_enough_sols"
const ALREADY_OWNED := "already_owned"
const UNKNOWN_ITEM := "unknown_item"
const INVALID_AMOUNT := "invalid_amount"
const MAX_BALANCE := 999_999_999
const LOG_LIMIT := 200

var _balance := 0
var _log: Array = []


func balance() -> int:
	return _balance


func history() -> Array:
	return _log.duplicate(true)


func start_new() -> void:
	_balance = int(Catalog.balance("economy/starting_sols", 1200))
	_log.clear()
	Events.sols_changed.emit(_balance)


func purchase(item_id: String) -> String:
	var item := Catalog.item(item_id)
	if item.is_empty():
		return UNKNOWN_ITEM
	if Wardrobe.owns(item_id):
		return ALREADY_OWNED
	var result := pay(int(item["price"]), "Bought " + String(item["name"]))
	if result != OK:
		return result
	Wardrobe.grant(item_id)
	Events.item_purchased.emit(item_id)
	return OK


func pay(amount: int, reason: String) -> String:
	if amount < 0:
		return INVALID_AMOUNT
	if amount > _balance:
		return NOT_ENOUGH
	_record(-amount, reason)
	return OK


func earn(amount: int, reason: String) -> String:
	if amount <= 0 or _balance + amount > MAX_BALANCE:
		return INVALID_AMOUNT
	_record(amount, reason)
	return OK


func _record(change: int, reason: String) -> void:
	_balance += change
	var entry := {"day": GameClock.day, "hour": snappedf(GameClock.hour, 0.01), "change": change, "balance": _balance, "reason": reason}
	_log.append(entry)
	if _log.size() > LOG_LIMIT:
		_log.pop_front()
	Events.sols_changed.emit(_balance)
	Events.transaction_made.emit(entry)


func to_save() -> Dictionary:
	return {"balance": _balance, "log": _log}


func from_save(data: Dictionary) -> void:
	var fallback := float(Catalog.balance("economy/starting_sols", 1200))
	_balance = clampi(int(SaveSystem.number(data, "balance", fallback)), 0, MAX_BALANCE)
	_log = data["log"] if data.get("log") is Array else []
	Events.sols_changed.emit(_balance)
