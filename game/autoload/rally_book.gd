extends Node
## What the player has finished in Jugaad Rally. Kept apart from the life save, because the rally can be played on its own.
## Prize money waits here until a life is loaded, then goes through the Ledger like all money.

var path := "user://rally.json"

var _best := {}      ## level id -> best seconds
var _skipped := {}   ## level id -> true
var _unpaid := 0


func _ready() -> void:
	load_book()


func load_book() -> void:
	_best = {}
	_skipped = {}
	_unpaid = 0
	if not FileAccess.file_exists(path):
		return
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
		return
	var data: Dictionary = json.data
	var known := Rally.levels().map(func(level: Dictionary) -> String: return level["id"])
	if data.get("best") is Dictionary:
		for id: Variant in data["best"]:
			var seconds := SaveSystem.number(data["best"], str(id), 0.0)
			if str(id) in known and seconds > 0.0:
				_best[str(id)] = seconds
	if data.get("skipped") is Dictionary:
		for id: Variant in data["skipped"]:
			if str(id) in known:
				_skipped[str(id)] = true
	_unpaid = clampi(int(SaveSystem.number(data, "unpaid", 0.0)), 0, _prize() * known.size())


func _store() -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify({"best": _best, "skipped": _skipped, "unpaid": _unpaid}, "\t"))


func _prize() -> int:
	return int(Catalog.balance("economy/rally_prize", 40))


## Record a finish. Returns the prize, which is only paid the first time.
func finished(id: String, seconds: float) -> int:
	var prize := 0 if _best.has(id) else _prize()
	_unpaid += prize
	_best[id] = minf(_best.get(id, seconds), seconds)
	_store()
	return prize


func skip(id: String) -> void:
	_skipped[id] = true
	_store()


func best(id: String) -> float:
	return _best.get(id, 0.0)


func done(id: String) -> bool:
	return _best.has(id)


## Levels open one after another. A skipped level opens the next one too.
func is_open(index: int) -> bool:
	if index <= 0:
		return true
	var before: String = Rally.levels()[index - 1]["id"]
	return done(before) or _skipped.has(before) or done(Rally.levels()[index]["id"])


func next_level() -> int:
	for i in Rally.levels().size():
		if is_open(i) and not done(Rally.levels()[i]["id"]) and not _skipped.has(Rally.levels()[i]["id"]):
			return i
	return 0


func count() -> int:
	return _best.size()


## Pay out into the life that is being played.
func collect() -> int:
	var sum := _unpaid
	if sum <= 0 or Ledger.earn(sum, "Rally prizes") != Ledger.OK:
		return 0
	_unpaid = 0
	_store()
	return sum
