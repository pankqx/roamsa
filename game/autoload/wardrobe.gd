extends Node
## What the player owns and what they are wearing.

const SLOTS: Array[String] = ["hair", "beard", "top", "bottom", "shoes", "accessory"]
## Slots that may stay empty.
const OPTIONAL: Array[String] = ["beard", "accessory"]
const FACES: Array[String] = ["soft", "even", "strong"]
const SKINS: Array[String] = ["#f6d0ae", "#f0c19a", "#dca273", "#c98a5e", "#b9794a", "#a8693f", "#8a5533", "#6b3f26", "#4c2c1c"]
const EYES: Array[String] = ["#3b2415", "#5b3a1e", "#8a5a2b", "#4a6b3a", "#2f6f8f", "#5a6a86"]
const HAIR_COLORS: Array[String] = ["#1c1016", "#2b1a14", "#4a2c1d", "#7a4526", "#d0672f", "#e8b04a", "#c9c5cf", "#e4408a", "#3fa7d6", "#6a5acd", "#2f9e68"]
const START := {"hair": "hair_quiff", "beard": "", "top": "hoodie_ember", "bottom": "joggers_midnight", "shoes": "hightop_sun", "accessory": ""}

var _owned := {}
var _worn := START.duplicate()
var _body := {"skin": SKINS[3], "eyes": EYES[1], "hair_color": HAIR_COLORS[1], "face": FACES[1]}


func start_new() -> void:
	_owned.clear()
	for item: Dictionary in Catalog.items.values():
		if item.get("starter", false):
			_owned[item["id"]] = true
	_worn = START.duplicate()
	_body = {"skin": SKINS[3], "eyes": EYES[1], "hair_color": HAIR_COLORS[1], "face": FACES[1]}
	Events.outfit_changed.emit(look())


func owns(item_id: String) -> bool:
	return _owned.has(item_id)


func owned_in_slot(slot: String) -> Array:
	return Catalog.items_in_slot(slot).filter(func(item: Dictionary) -> bool: return owns(item["id"]))


## Called by Ledger after a sale. Screens must not call this.
func grant(item_id: String) -> void:
	if not Catalog.item(item_id).is_empty():
		_owned[item_id] = true


func worn(slot: String) -> String:
	return String(_worn.get(slot, ""))


func body(part: String) -> String:
	return String(_body.get(part, ""))


## Wear something you own. An empty id empties a slot that may be empty.
func equip(slot: String, item_id: String) -> bool:
	if item_id.is_empty():
		if slot not in OPTIONAL:
			return false
	elif not owns(item_id) or Catalog.item(item_id).get("slot") != slot:
		return false
	_worn[slot] = item_id
	Events.outfit_changed.emit(look())
	return true


func set_body(part: String, value: String) -> bool:
	var allowed: Array = {"skin": SKINS, "eyes": EYES, "hair_color": HAIR_COLORS, "face": FACES}.get(part, [])
	if value not in allowed:
		return false
	_body[part] = value
	Events.outfit_changed.emit(look())
	return true


## The current look as data for Avatar.dress(). Pass overrides to preview without owning.
func look(overrides := {}) -> Dictionary:
	var result := _body.duplicate()
	for slot in SLOTS:
		var id := String(overrides.get(slot, _worn.get(slot, "")))
		var item := Catalog.item(id)
		if not item.is_empty():
			result[slot] = {"mesh": item["mesh"], "colors": item.get("colors", []), "print": item.get("print", "")}
	return result


func to_save() -> Dictionary:
	return {"owned": _owned.keys(), "worn": _worn, "body": _body}


func from_save(data: Dictionary) -> void:
	start_new()
	if data.get("owned") is Array:
		for id: Variant in data["owned"]:
			if id is String:
				grant(id)
	if data.get("body") is Dictionary:
		for part: String in ["skin", "eyes", "hair_color", "face"]:
			set_body(part, str(data["body"].get(part, "")))
	if data.get("worn") is Dictionary:
		for slot in SLOTS:
			equip(slot, str(data["worn"].get(slot, "")))
	Events.outfit_changed.emit(look())
