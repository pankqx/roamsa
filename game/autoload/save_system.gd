extends Node
## One JSON file. Written to a temporary file first, then swapped in, and the previous save is kept as a backup.

const VERSION := 1

## Tests point this somewhere else.
var path := "user://save.json"

## Anything in the world that is not a service: name -> object with to_save() and from_save().
var _world_parts := {}
var _loaded_world := {}


func register(part_name: String, part: Object) -> void:
	_world_parts[part_name] = part
	if _loaded_world.get(part_name) is Dictionary:
		part.call("from_save", _loaded_world[part_name])


func unregister(part_name: String) -> void:
	_world_parts.erase(part_name)


func has_save() -> bool:
	return not _read(path).is_empty() or not _read(path + ".bak").is_empty()


func save_game() -> bool:
	var data := {
		"version": VERSION,
		"clock": GameClock.to_save(),
		"ledger": Ledger.to_save(),
		"wardrobe": Wardrobe.to_save(),
		"world": {},
	}
	for part_name: String in _world_parts:
		var part: Object = _world_parts[part_name]
		if is_instance_valid(part):
			data["world"][part_name] = part.call("to_save")
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if file == null:
		push_error("Could not write the save file: %s" % error_string(FileAccess.get_open_error()))
		return false
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	if _read(path + ".tmp").is_empty():
		return false
	if FileAccess.file_exists(path) and not _read(path).is_empty():
		DirAccess.copy_absolute(path, path + ".bak")
	if DirAccess.rename_absolute(path + ".tmp", path) != OK:
		return false
	Events.game_saved.emit()
	return true


## Restores the services now, and world parts as they register. False if there is nothing usable.
func load_game() -> bool:
	var data := _read(path)
	if data.is_empty():
		data = _read(path + ".bak")
		if data.is_empty():
			return false
		push_warning("The save was damaged, so the backup was used.")
	GameClock.from_save(_section(data, "clock"))
	Ledger.from_save(_section(data, "ledger"))
	Wardrobe.from_save(_section(data, "wardrobe"))
	_loaded_world = _section(data, "world")
	for part_name: String in _world_parts:
		if _loaded_world.get(part_name) is Dictionary and is_instance_valid(_world_parts[part_name]):
			(_world_parts[part_name] as Object).call("from_save", _loaded_world[part_name])
	return true


func forget_loaded_world() -> void:
	_loaded_world = {}


func _section(data: Dictionary, key: String) -> Dictionary:
	return data[key] if data.get(key) is Dictionary else {}


func _read(file_path: String) -> Dictionary:
	if not FileAccess.file_exists(file_path):
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(file_path)) != OK or not json.data is Dictionary:
		return {}
	var data: Dictionary = json.data
	return data if int(number(data, "version", 0)) in range(1, VERSION + 1) else {}


## Numbers from a file nobody can trust.
static func number(data: Dictionary, key: String, fallback: float) -> float:
	var value: Variant = data.get(key, fallback)
	if value is float or value is int:
		return float(value) if is_finite(float(value)) else fallback
	return fallback


static func vector(value: Variant, fallback: Vector3) -> Vector3:
	if value is Array and (value as Array).size() == 3:
		var v := Vector3(number({"n": value[0]}, "n", NAN), number({"n": value[1]}, "n", NAN), number({"n": value[2]}, "n", NAN))
		if v.is_finite():
			return v
	return fallback
