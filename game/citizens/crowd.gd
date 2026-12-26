class_name Crowd
extends Node3D
## Everyone who lives here: the people in data/citizens.json, plus passers-by to fill the streets.

var player: Player
var people: Array[Citizen] = []

var _roads := AStar3D.new()
var _nodes: Array[Vector3] = []


func _ready() -> void:
	for i in Catalog.nodes.size():
		var p: Array = Catalog.nodes[i]
		_nodes.append(Vector3(p[0], p[1], p[2]))
		_roads.add_point(i, _nodes[i])
	for link: Array in Catalog.links:
		_roads.connect_points(int(link[0]), int(link[1]))


## Fill the city up to `count` people. Named citizens always come first.
func populate(count: int) -> void:
	while people.size() > count and people.size() > Catalog.citizens.size():
		people.pop_back().queue_free()
	for data: Dictionary in Catalog.citizens:
		if people.size() < Catalog.citizens.size():
			_add(Catalog.citizens[people.size()])
	while people.size() < count:
		_add(_stranger(people.size()))


func _add(data: Dictionary) -> void:
	var person := Citizen.new()
	person.name = String(data["id"]).to_pascal_case()
	add_child(person)
	person.setup(data, self)
	person.settle()
	people.append(person)


func settle_all() -> void:
	for person in people:
		person.settle()


func _stranger(index: int) -> Dictionary:
	var look := {
		"skin": Wardrobe.SKINS.pick_random(), "eyes": Wardrobe.EYES.pick_random(),
		"hair_color": Wardrobe.HAIR_COLORS[randi() % (6 if randf() < 0.88 else Wardrobe.HAIR_COLORS.size())],
	}
	for slot in Wardrobe.SLOTS:
		if slot != "accessory" or randf() < 0.35:
			look[slot] = Catalog.items_in_slot(slot).pick_random()["id"]
	var homes := ["home_west", "home_east", "home_north"]
	var days := ["office", "shops", "market", "park", "garden", "court", "beach", "chai"]
	var evenings := ["plaza", "market", "cinema", "pier", "beach", "gate"]
	var home: String = homes.pick_random()
	return {
		"id": "stranger_%d" % index, "name": "", "job": "", "look": look,
		"day": [[randf_range(5.5, 8.5), days.pick_random()], [randf_range(11.0, 13.5), days.pick_random()], [randf_range(15.0, 17.0), days.pick_random()], [randf_range(18.0, 19.5), evenings.pick_random()], [randf_range(22.0, 23.9), home if randf() < 0.7 else "plaza"]],
	}


func node_in(place: String) -> int:
	var options: Array = Catalog.places.get(place, Catalog.places["plaza"])
	return int(options.pick_random())


func position_of(node: int) -> Vector3:
	return _nodes[node]


func route(from: Vector3, to: int) -> PackedVector3Array:
	return _roads.get_point_path(_roads.get_closest_point(from), to)


func ground_height(at: Vector3, fallback: float) -> float:
	return 0.0 if on_road(at) else fallback


## The road layout is simple enough to test with arithmetic.
func on_road(at: Vector3) -> bool:
	var x := absf(at.x)
	var z := absf(at.z)
	var r := Vector2(at.x, at.z).length()
	if r > 26.0 and r < 37.0:
		return true
	if r <= 26.0:
		return false
	if x > 90.0 or z > 90.0:
		return false
	return x < 6.0 or z < 6.0 or x > 78.0 or z > 78.0
