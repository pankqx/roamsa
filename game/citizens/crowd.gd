class_name Crowd
extends Node3D
## Everyone who lives here: the people in data/citizens.json, plus passers-by to fill the streets.
## Named people keep their own day. Passers-by are moved, out of sight, to wherever there is someone to see them.

const TOO_FAR := 88.0
const CHECK_EVERY := 0.6

var player: Player
var people: Array[Citizen] = []

var _roads := AStar3D.new()
var _nodes: Array[Vector3] = []
var _check := 0.0
var _turn := 0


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


func _physics_process(delta: float) -> void:
	_check -= delta
	if _check > 0.0 or player == null or not player.controllable or people.is_empty():
		return
	_check = CHECK_EVERY
	# One person each time: whoever has drifted too far away comes back into the neighbourhood.
	for i in people.size():
		_turn = (_turn + 1) % people.size()
		var person := people[_turn]
		if person.named() or person.global_position.distance_to(player.global_position) < TOO_FAR:
			continue
		if randf() < _bustle():
			_bring(person, player.global_position, 34.0, 78.0, true)
		return


## How busy the streets are at this hour, 0 to 1.
func _bustle() -> float:
	var hour := GameClock.hour
	return clampf(lerpf(0.18, 1.0, smoothstep(5.5, 9.0, hour)) * lerpf(1.0, 0.3, smoothstep(21.5, 24.0, hour)) * lerpf(1.0, 0.45, GameClock.rain), 0.0, 1.0)


## Fill a view for the opening film: passers-by walk about in front of the camera.
func gather(at: Vector3, towards: Vector3) -> void:
	var ahead := Vector3(towards.x - at.x, 0, towards.z - at.z).normalized()
	for person in people:
		if not person.named() and randf() < _bustle():
			_bring(person, at + ahead * 24.0, 0.0, 22.0, false)


func _bring(person: Citizen, centre: Vector3, nearest: float, furthest: float, hidden: bool) -> void:
	var camera := get_viewport().get_camera_3d()
	var found: Array[int] = []
	var others: Array[int] = []
	for i in _nodes.size():
		var away := _nodes[i].distance_to(centre)
		if absf(_nodes[i].y - centre.y) > 6.0 or away > furthest:
			continue
		others.append(i)
		if away < nearest:
			continue
		# Appear behind the player, or far enough up the street that nobody notices.
		if hidden and camera and away < 58.0 and not camera.is_position_behind(_nodes[i]):
			continue
		found.append(i)
	if found.is_empty():
		return
	# Of a few possible corners, take the one with the most room.
	var best := _nodes[found[0]]
	var room := -1.0
	for attempt in 7:
		var spot := _nodes[found.pick_random()]
		var free := 99.0
		for other in people:
			if other != person:
				free = minf(free, other.global_position.distance_to(spot))
		if free > room:
			room = free
			best = spot
	person.appear(best, _nodes[others.pick_random()])


## Someone nobody has met yet.
static func random_look() -> Dictionary:
	var look := {
		"skin": Wardrobe.SKINS.pick_random(), "eyes": Wardrobe.EYES.pick_random(),
		"hair_color": Wardrobe.HAIR_COLORS[randi() % (6 if randf() < 0.88 else Wardrobe.HAIR_COLORS.size())],
	}
	look["face"] = Wardrobe.FACES.pick_random()
	for slot in Wardrobe.SLOTS:
		var chance: float = {"accessory": 0.35, "beard": {"soft": 0.0, "even": 0.15, "strong": 0.65}[look["face"]]}.get(slot, 1.0)
		if randf() < chance:
			look[slot] = Catalog.items_in_slot(slot).pick_random()["id"]
	return look


func _stranger(index: int) -> Dictionary:
	var homes := ["home_west", "home_east", "home_north"]
	var days := ["office", "shops", "market", "park", "garden", "court", "beach", "chai"]
	var evenings := ["plaza", "market", "cinema", "pier", "beach", "gate"]
	var home: String = homes.pick_random()
	return {
		"id": "stranger_%d" % index, "name": "", "job": "", "look": random_look(),
		"day": [[randf_range(5.5, 8.5), days.pick_random()], [randf_range(11.0, 13.5), days.pick_random()], [randf_range(15.0, 17.0), days.pick_random()], [randf_range(18.0, 19.5), evenings.pick_random()], [randf_range(22.0, 23.9), home if randf() < 0.7 else "plaza"]],
	}


func node_in(place: String) -> int:
	var options: Array = Catalog.places.get(place, Catalog.places["plaza"])
	return int(options.pick_random())


func nearest(to: Vector3) -> int:
	return _roads.get_closest_point(to)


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
