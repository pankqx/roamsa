class_name Traffic
extends Node3D
## Cars on fixed lanes. Every lane keeps its own block on the left, so lanes never cross and nobody needs right of way.
## Cars stop for people, for the player and for the car in front.

## model: [length, width, top speed, wheel model, wheel positions as [x, y, z], ...]
const KINDS := {
	"car": [3.9, 1.8, 9.0, "wheel_car", [[0.72, 0.34, -1.18], [-0.72, 0.34, -1.18], [0.72, 0.34, 1.18], [-0.72, 0.34, 1.18]]],
	"rickshaw": [2.6, 1.3, 7.2, "wheel_small", [[0.0, 0.25, -0.94], [0.55, 0.25, 0.78], [-0.55, 0.25, 0.78]]],
	"van": [4.2, 1.9, 8.2, "wheel_car", [[0.78, 0.34, -1.25], [-0.78, 0.34, -1.25], [0.78, 0.34, 1.25], [-0.78, 0.34, 1.25]]],
	"bus": [9.4, 2.5, 7.4, "wheel_bus", [[1.10, 0.48, -2.9], [-1.10, 0.48, -2.9], [1.10, 0.48, 2.7], [-1.10, 0.48, 2.7]]],
}

var player: Player

var _lanes: Array = []
var _wheel_meshes := {}


class Car:
	var body: AnimatableBody3D
	var wheels: Array[MeshInstance3D] = []
	var length := 4.0
	var width := 1.8
	var top := 9.0
	var at := 0.0
	var pace := 0.0
	var blocked := 0.0
	var wheel_radius := 0.34


class Lane:
	var points: PackedVector3Array = []
	var starts: PackedFloat32Array = []
	var length := 0.0
	var cars: Array[Car] = []

	func sample(distance: float) -> Vector3:
		var d := fposmod(distance, length)
		var i := clampi(starts.bsearch(d) - 1, 0, points.size() - 1)
		if starts[i] > d and i > 0:
			i -= 1
		var a := points[i]
		var b := points[(i + 1) % points.size()]
		return a.move_toward(b, d - starts[i])


func _ready() -> void:
	for entry: Dictionary in Catalog.city["lanes"]:
		_add_lane(entry)


func _add_lane(entry: Dictionary) -> void:
	var lane := Lane.new()
	for p: Array in entry["points"]:
		var v := Vector3(p[0], 0, p[1])
		if lane.points.is_empty() or lane.points[-1].distance_to(v) > 0.05:
			lane.points.append(v)
	for i in lane.points.size():
		lane.starts.append(lane.length)
		lane.length += lane.points[i].distance_to(lane.points[(i + 1) % lane.points.size()])
	var names: Array = entry["cars"]
	for i in names.size():
		var car := _make_car(names[i])
		car.at = lane.length * i / names.size()
		lane.cars.append(car)
	_lanes.append(lane)


func _make_car(model: String) -> Car:
	var car := Car.new()
	var kind: Array = KINDS[model.get_slice("_", 0)]
	car.length = kind[0]
	car.width = kind[1]
	car.top = kind[2] * randf_range(0.9, 1.08)
	var body := AnimatableBody3D.new()
	body.sync_to_physics = false
	body.collision_layer = 8
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(car.width, 1.5, car.length)
	shape.shape = box
	shape.position.y = 0.85
	body.add_child(shape)
	body.add_child(City.scene(model))
	if not _wheel_meshes.has(kind[3]):
		_wheel_meshes[kind[3]] = City.mesh(kind[3])
	for at: Array in kind[4]:
		var wheel := MeshInstance3D.new()
		wheel.mesh = _wheel_meshes[kind[3]]
		wheel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # it would fall inside the car's own shadow
		wheel.visibility_range_end = 90.0
		wheel.position = Vector3(at[0], at[1], at[2])
		body.add_child(wheel)
		car.wheels.append(wheel)
		car.wheel_radius = at[1]
	add_child(body)
	car.body = body
	return car


func set_bend_margin(margin: float) -> void:
	for item: GeometryInstance3D in find_children("*", "GeometryInstance3D", true, false):
		item.extra_cull_margin = margin
	hide_far_side(Vector3.INF)


## Leave out the cars on the far side of the tiny planet. Vector3.INF shows them all.
func hide_far_side(camera: Vector3) -> void:
	for lane: Lane in _lanes:
		for car in lane.cars:
			car.body.visible = camera == Vector3.INF or not Planet.hides(car.body.global_position, 3.0, 3.0, camera)


func _physics_process(delta: float) -> void:
	var people: PackedVector3Array = []
	if player:
		people.append(player.global_position)
	for vehicle: Vehicle in get_tree().get_nodes_in_group("vehicle"):
		people.append(vehicle.global_position)
	for citizen: Node3D in get_tree().get_nodes_in_group("citizen"):
		# Only those near a road matter.
		if citizen.get("crossing"):
			people.append(citizen.global_position)
	for lane: Lane in _lanes:
		for i in lane.cars.size():
			_drive(lane, i, people, delta)


func _drive(lane: Lane, index: int, people: PackedVector3Array, delta: float) -> void:
	var car := lane.cars[index]
	var limit := car.top
	var front := lane.sample(car.at + car.length * 0.36)
	var rear := lane.sample(car.at - car.length * 0.36)
	var forward := (front - rear).normalized()
	# Ease off before a bend.
	var ahead := (lane.sample(car.at + car.length * 0.5 + 7.0) - lane.sample(car.at + car.length * 0.5 + 5.0)).normalized()
	limit *= lerpf(0.48, 1.0, clampf(forward.dot(ahead), 0.0, 1.0))
	# Keep a gap to the next car.
	if lane.cars.size() > 1:
		var next := lane.cars[(index + 1) % lane.cars.size()]
		var gap := fposmod(next.at - car.at, lane.length) - (next.length + car.length) * 0.5
		limit = minf(limit, maxf(0.0, (gap - 2.2) * 1.1))
	# Stop for people.
	var middle := (front + rear) * 0.5
	var halted_by_person := false
	for person in people:
		var offset := person - middle
		if offset.length_squared() > 220.0 or absf(offset.y) > 2.5:
			continue
		var along := offset.dot(forward) - car.length * 0.5
		var across := absf(offset.dot(Vector3(-forward.z, 0, forward.x)))
		if along > -car.length * 0.6 and along < 9.0 and across < car.width * 0.5 + 0.75:
			limit = minf(limit, maxf(0.0, (along - 1.7) * 1.1))
			halted_by_person = true
	car.pace = move_toward(car.pace, limit, (13.0 if limit < car.pace else 3.4) * delta)
	car.at = fposmod(car.at + car.pace * delta, lane.length)
	car.blocked = car.blocked + delta if halted_by_person and car.pace < 0.2 else 0.0
	if car.blocked > 3.5:
		car.blocked = -4.0
		if player and player.global_position.distance_to(middle) < 14.0:
			Sfx.play("horn", -12.0, 1.25 if car.length < 3.0 else (0.75 if car.length > 6.0 else 1.0), 0.05)
	car.body.global_transform = Transform3D(Basis.looking_at(forward, Vector3.UP), middle)
	for wheel in car.wheels:
		wheel.rotate_object_local(Vector3.RIGHT, -car.pace * delta / car.wheel_radius)
