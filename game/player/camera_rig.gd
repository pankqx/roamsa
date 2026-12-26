class_name CameraRig
extends Node3D
## Third-person camera. Follows smoothly, never clips through walls, and keeps the planet centred on the player.

const LENS := 62.0

var yaw := 0.0
var pitch := -0.16
var distance := 4.4
var target: Node3D
var active := false
var camera: Camera3D

var _pivot := Vector3.ZERO
var _length := 4.4
var _idle_look := 0.0
var _kick := 0.0
var _probe := SphereShape3D.new()


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	camera = Camera3D.new()
	camera.fov = LENS
	camera.near = 0.12
	camera.far = 4000.0
	add_child(camera)
	Ink.on(camera)
	_probe.radius = 0.22


func snap() -> void:
	if target:
		_pivot = _focus()
		_length = distance
	_place(1.0)


## A small dip, for landings.
func bump(amount: float) -> void:
	if Settings.camera_effects:
		_kick = maxf(_kick, amount)


func _unhandled_input(event: InputEvent) -> void:
	if not active:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var move: Vector2 = (event as InputEventMouseMotion).relative * 0.0026 * Settings.look_sensitivity
		_look(move)
	elif event.is_action_pressed("zoom_in"):
		distance = maxf(2.2, distance - 0.5)
	elif event.is_action_pressed("zoom_out"):
		distance = minf(8.0, distance + 0.5)


func _look(move: Vector2) -> void:
	yaw = wrapf(yaw - move.x, -PI, PI)
	pitch = clampf(pitch - move.y * (-1.0 if Settings.invert_y else 1.0), -1.15, 0.62)
	_idle_look = 0.0


func _focus() -> Vector3:
	var at := target.get_global_transform_interpolated().origin
	var player := target as Player
	return at + Vector3(0, 1.42 if player == null or player.mode != Player.Mode.SEATED else 1.15, 0)


func _process(delta: float) -> void:
	if target == null or not active:
		return
	var stick := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	if stick.length() > 0.05:
		_look(stick * stick.length() * 3.0 * delta * Settings.look_sensitivity)
	_idle_look += delta
	var player := target as Player
	var speed := player.speed() if player else 0.0
	var riding := player != null and player.mode == Player.Mode.RIDING
	# Drift back behind the player when they have left the camera alone for a moment.
	if player and speed > 1.0 and _idle_look > (0.6 if riding else 1.6):
		var behind := player.vehicle.rotation.y if riding else player.heading()
		var side := absf(sin(angle_difference(yaw, behind)))
		yaw = lerp_angle(yaw, behind, 1.0 - exp(-(2.6 if riding else 0.9 * side) * delta))
		if riding:
			pitch = lerpf(pitch, -0.17, 1.0 - exp(-1.2 * delta))
	var focus := _focus()
	var ease_flat := 1.0 - exp(-20.0 * delta)
	var ease_up := 1.0 - exp(-11.0 * delta)
	_pivot = Vector3(lerpf(_pivot.x, focus.x, ease_flat), lerpf(_pivot.y, focus.y, ease_up), lerpf(_pivot.z, focus.z, ease_flat))
	_kick = move_toward(_kick, 0.0, delta * 0.7)
	var wide := 0.0
	if Settings.camera_effects:
		wide = smoothstep(5.0, 7.4, speed) * 7.0 if not riding else smoothstep(4.0, 20.0, speed) * 15.0
	camera.fov = lerpf(camera.fov, LENS + wide, 1.0 - exp(-5.0 * delta))
	_place(1.0 - exp(-9.0 * delta), (1.5 if player.vehicle.shows_rider else 3.4) if riding else 0.0)
	Planet.set_origin(target.get_global_transform_interpolated().origin)
	if player:
		player.avatar.set_fade(smoothstep(0.55, 1.25, _length))


func _place(ease: float, extra := 0.0) -> void:
	var turn := Basis.from_euler(Vector3(pitch, yaw, 0))
	var shoulder := _pivot + turn.x * 0.28 + Vector3(0, -_kick, 0)
	var want := distance + extra
	var reach := want
	var space := get_world_3d().direct_space_state if is_inside_tree() else null
	if space:
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = _probe
		query.transform = Transform3D(Basis.IDENTITY, _pivot)
		query.motion = shoulder + turn.z * want - _pivot
		query.collision_mask = 1 | 16
		var hit := space.cast_motion(query)
		if not hit.is_empty():
			reach = want * hit[0]
	# Snap in at once so walls never show their insides, ease back out.
	_length = minf(reach, lerpf(_length, reach, ease))
	camera.global_transform = Transform3D(turn, _pivot.lerp(shoulder, clampf(_length / maxf(want, 0.1), 0.0, 1.0)) + turn.z * _length)
