class_name Scooter
extends Vehicle
## The player's own scooter. Forgiving, and it leans into turns.

const FRONT := Vector3(0, 0.225, -0.80)
const REAR := Vector3(0, 0.225, 0.72)

var _tilt: Node3D
var _bars: Node3D
var _wheels: Array[Node3D] = []
var _lean := 0.0


func _init() -> void:
	kind = "scooter"
	title = "scooter"


func _ready() -> void:
	super()
	SaveSystem.register("scooter", self)


func _exit_tree() -> void:
	SaveSystem.unregister("scooter")
	Sfx.loop("engine", 0.0, "Effects")


func _verb() -> String:
	return "Ride"


func _reach() -> float:
	return 1.9


func _exits() -> Array[Vector3]:
	return [-global_basis.x * 0.85, global_basis.x * 0.85, global_basis.z * 1.5, -global_basis.z * 1.5]


func _build() -> void:
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.34
	capsule.height = 1.9
	shape.shape = capsule
	shape.rotation.x = PI / 2
	shape.position = Vector3(0, 0.34, 0)
	add_child(shape)
	_tilt = Node3D.new()
	add_child(_tilt)
	_tilt.add_child(City.scene("scooter"))
	_bars = City.scene("scooter_bars")
	_bars.position = Vector3(0, 0, -0.66)
	_tilt.add_child(_bars)
	for at: Vector3 in [FRONT, REAR]:
		var wheel := City.scene("scooter_wheel")
		wheel.position = at
		_wheels.append(wheel)
	_bars.add_child(_wheels[0])
	_wheels[0].position = FRONT - _bars.position
	_tilt.add_child(_wheels[1])
	seat.position = Vector3(0, 0.045, 0.18)
	_tilt.add_child(seat)


func _animate(delta: float) -> void:
	_lean = lerpf(_lean, _steer * clampf(pace / _top, 0.0, 1.0) * 0.52, 1.0 - exp(-8.0 * delta))
	_tilt.rotation.z = _lean if rider else 0.14
	_bars.rotation.y = _steer * lerpf(0.55, 0.12, clampf(absf(pace) / _top, 0.0, 1.0))
	for wheel in _wheels:
		wheel.rotate_object_local(Vector3.RIGHT, -pace * delta / 0.225)
	if rider:
		rider.avatar.pose.lean = -_lean * 0.35
		rider.avatar.pose.look_yaw = _steer * 0.35
		rider.avatar.pose.hair_push = Vector3(clampf(pace * 0.045, 0.0, 0.8), 0, -_steer * 0.2)


func to_save() -> Dictionary:
	return {"position": [global_position.x, global_position.y, global_position.z], "heading": rotation.y, "fuel": fuel}


func from_save(data: Dictionary) -> void:
	var at := SaveSystem.vector(data.get("position"), global_position)
	if absf(at.x) < 190.0 and absf(at.z) < 240.0 and at.y > -1.0 and at.y < 40.0:
		global_position = at + Vector3(0, 0.1, 0)
	rotation.y = SaveSystem.number(data, "heading", rotation.y)
	fuel = clampf(SaveSystem.number(data, "fuel", fuel), 0.0, tank)
	reset_physics_interpolation()
