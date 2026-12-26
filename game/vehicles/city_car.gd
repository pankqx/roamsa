class_name CityCar
extends Vehicle
## A shared car. They stand around the city, anyone may take one and leave it anywhere. Hold jump for the handbrake.

var model := "car_sky"

var _body: Node3D
var _wheels: Array[MeshInstance3D] = []
var _front: Array[Node3D] = []
var _roll := 0.0
var _dive := 0.0
var _last_pace := 0.0


static func make(parent: Node, model_name: String, at: Vector3, yaw: float) -> CityCar:
	var car := CityCar.new()
	car.model = model_name
	car.position = at
	car.rotation.y = yaw
	parent.add_child(car)
	return car


func _init() -> void:
	kind = "car"
	title = "city car"
	shows_rider = false


func _ready() -> void:
	super()
	fuel = tank * randf_range(0.5, 0.95)
	collision_layer = 8 | 16  # The camera steers clear of parked cars.


func enter(player: Player) -> void:
	collision_layer = 8
	super(player)


func leave() -> void:
	super()
	if rider == null:
		collision_layer = 8 | 16


func _build() -> void:
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.80
	capsule.height = 4.0
	shape.shape = capsule
	shape.rotation.x = PI / 2
	shape.position = Vector3(0, 0.80, 0)
	add_child(shape)
	_body = Node3D.new()
	add_child(_body)
	_body.add_child(City.scene(model))
	_body.add_child(seat)
	var mesh := City.mesh("wheel_car")
	for at: Array in Traffic.KINDS["car"][4]:
		var hub := Node3D.new()
		hub.position = Vector3(at[0], at[1], at[2])
		add_child(hub)
		var wheel := MeshInstance3D.new()
		wheel.mesh = mesh
		hub.add_child(wheel)
		_wheels.append(wheel)
		if at[2] < 0.0:
			_front.append(hub)


func _animate(delta: float) -> void:
	if rider == null and absf(pace) < 0.01 and absf(_roll) < 0.001:
		return
	var push := (pace - _last_pace) / maxf(delta, 0.001)
	_last_pace = pace
	_roll = lerpf(_roll, clampf(-_steer * pace * 0.0065 - _slip * 0.008, -0.13, 0.13), 1.0 - exp(-7.0 * delta))
	_dive = lerpf(_dive, clampf(push * 0.004, -0.07, 0.05), 1.0 - exp(-7.0 * delta))
	_body.rotation = Vector3(_dive, 0, _roll)
	for hub in _front:
		hub.rotation.y = _steer * 0.5
	for wheel in _wheels:
		wheel.rotate_object_local(Vector3.RIGHT, -pace * delta / 0.34)
