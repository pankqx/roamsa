extends Node
## Read-only content. Everything here comes from game/data/*.json, so it can be changed without touching code.

var items := {}
var citizens: Array = []
var places := {}
var nodes: Array = []
var links: Array = []
var city := {}
var shift_rules: Array = []
var rally := {}

var _balance := {}


func _ready() -> void:
	reload()


func reload() -> void:
	items.clear()
	for entry: Dictionary in read_json("res://data/catalog.json").get("items", []):
		items[String(entry["id"])] = entry
	citizens = read_json("res://data/citizens.json").get("citizens", [])
	var walk := read_json("res://data/places.json")
	places = walk.get("places", {})
	nodes = walk.get("nodes", [])
	links = walk.get("links", [])
	city = read_json("res://data/central_city.json")
	shift_rules = read_json("res://data/shifts.json").get("rules", [])
	rally = read_json("res://data/rally.json")
	_balance = read_json("res://data/balance.json")


func item(id: String) -> Dictionary:
	return items.get(id, {})


func items_in_slot(slot: String) -> Array:
	return items.values().filter(func(entry: Dictionary) -> bool: return entry["slot"] == slot)


## Balance values by path, for example balance("player/run_speed").
func balance(path: String, fallback: Variant = 0.0) -> Variant:
	var value: Variant = _balance
	for key in path.split("/"):
		if not (value is Dictionary) or not (value as Dictionary).has(key):
			push_warning("Missing balance value: " + path)
			return fallback
		value = value[key]
	return value


static func read_json(path: String) -> Dictionary:
	var text := FileAccess.get_file_as_string(path)
	if text.is_empty():
		push_error("Missing or empty data file: " + path)
		return {}
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		return parsed
	push_error("Not valid JSON: " + path)
	return {}
