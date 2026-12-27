class_name Player
extends CharacterBody3D
## The person you play. Movement values live in data/balance.json.

enum Mode { FOOT, RIDING, SEATED }

const DEEP_WATER := -1.85
const STEP := 0.36

var avatar: Avatar
var mode := Mode.FOOT
## Screens and cutscenes switch this off.
var controllable := false
var camera: CameraRig
var target: Interactable
var vehicle: Vehicle

var _heading := 0.0
var _coyote := 0.0
var _buffer := 0.0
var _jumping := false
var _air_time := 0.0
var _fall_speed := 0.0
var _step := 0.0
var _scan := 0.0
var _squash := 0.0
var _dry_spot := Vector3.ZERO
var _seat := Callable()
var _seat_exit := Vector3.ZERO
var _dust: CPUParticles3D
var _shape: CollisionShape3D
var _last_velocity := Vector3.ZERO
var _dancing := false

@onready var _walk: float = Catalog.balance("player/walk_speed", 1.9)
@onready var _run: float = Catalog.balance("player/run_speed", 4.6)
@onready var _sprint: float = Catalog.balance("player/sprint_speed", 7.4)
@onready var _accel: float = Catalog.balance("player/acceleration", 26.0)
@onready var _decel: float = Catalog.balance("player/deceleration", 30.0)
@onready var _air: float = Catalog.balance("player/air_control", 0.35)
@onready var _jump: float = Catalog.balance("player/jump_velocity", 6.0)
@onready var _gravity_up: float = Catalog.balance("player/gravity_up", 14.5)
@onready var _gravity_down: float = Catalog.balance("player/gravity_down", 24.0)
@onready var _coyote_time: float = Catalog.balance("player/coyote_time", 0.12)
@onready var _buffer_time: float = Catalog.balance("player/jump_buffer", 0.14)
@onready var _turn: float = Catalog.balance("player/turn_speed", 13.0)


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1 | 8
	floor_max_angle = deg_to_rad(52)
	floor_snap_length = 0.35
	_shape = CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.27
	capsule.height = 1.70
	_shape.shape = capsule
	_shape.position.y = 0.86
	add_child(_shape)
	avatar = Avatar.new()
	add_child(avatar)
	avatar.dress(Wardrobe.look())
	Events.outfit_changed.connect(avatar.dress)
	_dust = _make_dust()
	add_child(_dust)
	_dry_spot = global_position
	SaveSystem.register("player", self)


func _exit_tree() -> void:
	SaveSystem.unregister("player")


func place(at: Vector3, yaw: float) -> void:
	global_position = at
	_heading = yaw
	avatar.rotation.y = yaw
	velocity = Vector3.ZERO
	_dry_spot = at
	reset_physics_interpolation()


func heading() -> float:
	return _heading


func speed() -> float:
	if vehicle:
		return absf(vehicle.pace)
	return Vector2(velocity.x, velocity.z).length()


# ---- frame ---------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	match mode:
		Mode.FOOT:
			_foot(delta)
		Mode.SEATED:
			_seated()
		Mode.RIDING:
			global_position = vehicle.global_position
	_look_for_targets(delta)


func _unhandled_input(event: InputEvent) -> void:
	if not controllable:
		return
	if event.is_action_pressed("interact"):
		_use()
	elif event.is_action_pressed("horn") and mode == Mode.RIDING:
		Sfx.play("horn", -8.0, 0.95 if vehicle.kind == "car" else 1.35)
		get_tree().call_group("citizen", "greeted_by", self)
	elif event.is_action_pressed("wave") and mode != Mode.RIDING:
		avatar.wave()
		get_tree().call_group("citizen", "greeted_by", self)
	elif event.is_action_pressed("dance") and mode == Mode.FOOT and is_on_floor():
		_dancing = not _dancing


func _use() -> void:
	if mode == Mode.RIDING:
		if target:
			target.use(self)
		else:
			vehicle.leave()
	elif mode == Mode.SEATED:
		stand_up()
	elif target:
		target.use(self)


func _foot(delta: float) -> void:
	var stick := Input.get_vector("move_left", "move_right", "move_forward", "move_back") if controllable else Vector2.ZERO
	var view := camera.yaw if camera else 0.0
	var wish := Vector3(stick.x, 0, stick.y).rotated(Vector3.UP, view)
	var top := _run
	if controllable and Input.is_action_pressed("sprint"):
		top = _sprint
	elif controllable and Input.is_action_pressed("walk"):
		top = _walk
	var goal := wish * top
	var flat := Vector3(velocity.x, 0, velocity.z)
	var grounded := is_on_floor()
	var rate := _accel if goal.length() > flat.length() * 0.6 and wish.length() > 0.1 else _decel
	flat = flat.move_toward(goal, rate * (1.0 if grounded else _air) * delta)

	# Jumping forgives a late press (coyote time) and an early one (buffer).
	_coyote = _coyote_time if grounded else _coyote - delta
	_buffer = _buffer_time if controllable and Input.is_action_just_pressed("jump") else _buffer - delta
	var rise := velocity.y
	if _buffer > 0.0 and _coyote > 0.0:
		rise = _jump
		_buffer = 0.0
		_coyote = 0.0
		_jumping = true
		avatar.set_state("jump")
		Sfx.play("jump", -8.0, 1.0, 0.06)
	elif not grounded:
		if _jumping and rise > 2.2 and not Input.is_action_pressed("jump"):
			rise = 2.2
		rise -= (_gravity_up if rise > 0.0 else _gravity_down) * delta
		rise = maxf(rise, -32.0)
	else:
		rise = 0.0
	velocity = Vector3(flat.x, rise, flat.z)
	_fall_speed = minf(_fall_speed, rise)
	if grounded and rise <= 0.0:
		_climb_step(flat)
	move_and_slide()

	grounded = is_on_floor()
	if grounded:
		if _air_time > 0.12:
			_landed()
		_air_time = 0.0
		_fall_speed = 0.0
		_jumping = false
		if global_position.y > -0.6:
			_dry_spot = global_position
	else:
		_air_time += delta

	if wish.length() > 0.1:
		_dancing = false
		var want := atan2(-wish.x, -wish.z)
		_heading = lerp_angle(_heading, want, 1.0 - exp(-_turn * delta))
	_animate(delta, grounded)
	if global_position.y < DEEP_WATER:
		_leave_the_sea()


## Walk up doorsteps and low stairs instead of bumping into them.
func _climb_step(flat: Vector3) -> void:
	if flat.length() < 0.2:
		return
	var ahead := flat.normalized() * 0.16
	if not test_move(global_transform, ahead):
		return
	var lift := Vector3.UP * STEP
	var above := global_transform.translated(lift)
	if test_move(global_transform, lift) or test_move(above, ahead):
		return
	var landing := KinematicCollision3D.new()
	if not test_move(above.translated(ahead), -lift, landing) or landing.get_normal().y < 0.7:
		return
	var height := STEP - landing.get_travel().length()
	if height > 0.02:
		global_position += Vector3.UP * (height + 0.01) + ahead * 0.4
		# The body jumps up at once, the picture catches up smoothly.
		avatar.position.y -= height


func _animate(delta: float, grounded: bool) -> void:
	avatar.position.y = move_toward(avatar.position.y, 0.0, delta * 2.4)
	var now := speed()
	var turning := angle_difference(avatar.rotation.y, _heading) / maxf(delta, 0.001)
	avatar.rotation.y = _heading
	avatar.set_speed(now, delta)
	if grounded:
		avatar.set_state("dance" if _dancing else "ground")
	elif velocity.y < 0.5 and _air_time > 0.10:
		avatar.set_state("fall")
	avatar.pose.lean = clampf(-turning * 0.05 * now / _sprint, -0.30, 0.30)
	var push := (velocity - _last_velocity) / maxf(delta, 0.001)
	_last_velocity = velocity
	var local := push.rotated(Vector3.UP, -_heading)
	avatar.pose.pitch = clampf(-local.z * 0.008, -0.12, 0.16)
	avatar.pose.hair_push = Vector3(clampf(now * 0.035 - local.z * 0.004, -0.2, 0.55), 0, clampf(-local.x * 0.006, -0.3, 0.3))
	_squash = move_toward(_squash, 0.0, delta * 5.0)
	var dip := sin(_squash * PI) * 0.09
	avatar.scale = Vector3(1.0 + dip * 0.6, 1.0 - dip, 1.0 + dip * 0.6)
	if grounded and now > 0.6:
		_step += now * delta
		var stride := lerpf(0.65, 1.55, clampf(inverse_lerp(_walk, _sprint, now), 0.0, 1.0))
		if _step > stride:
			_step = 0.0
			Sfx.play("step", lerpf(-24.0, -13.0, now / _sprint), 1.0, 0.12)
			if now > _run + 0.6:
				_puff(2)


func _landed() -> void:
	avatar.land()
	_squash = clampf(-_fall_speed / 14.0, 0.25, 1.0)
	Sfx.play("land", lerpf(-16.0, -4.0, _squash), 1.0, 0.08)
	_puff(5 + int(_squash * 8))
	if camera:
		camera.bump(_squash * 0.12)


func _leave_the_sea() -> void:
	place(_dry_spot, _heading)
	Events.toast_requested.emit("Too deep! Boats are coming one day.", "info")


# ---- finding things to use --------------------------------------------------------

func _look_for_targets(delta: float) -> void:
	_scan -= delta
	if _scan > 0.0:
		return
	_scan = 0.08
	if not controllable:
		_set_prompt("")
		return
	if mode == Mode.RIDING:
		target = null
		for node: Interactable in get_tree().get_nodes_in_group("interactable"):
			if node.while_driving and absf(vehicle.pace) < 1.5 and node.global_position.distance_to(global_position) < node.radius and not node.text().is_empty():
				target = node
		var way_out := "Get off" if vehicle.shows_rider else "Get out"
		_set_prompt(target.text() if target else (way_out if absf(vehicle.pace) < 4.0 else ""))
		return
	if mode == Mode.SEATED:
		_set_prompt("Get up")
		return
	var best: Interactable = null
	var best_score := INF
	var facing := Vector3(-sin(_heading), 0, -cos(_heading))
	for node: Interactable in get_tree().get_nodes_in_group("interactable"):
		var offset := node.global_position - global_position
		if absf(offset.y) > 1.6:
			continue
		offset.y = 0.0
		var distance := offset.length()
		if distance > node.radius:
			continue
		var score := distance - (offset.normalized().dot(facing) * 0.8 if distance > 0.05 else 0.0)
		if score < best_score and not node.text().is_empty():
			best = node
			best_score = score
	target = best
	_set_prompt(best.text() if best else "")


var _prompt := ""

func _set_prompt(text: String) -> void:
	if text != _prompt:
		_prompt = text
		Events.prompt_changed.emit(text)


# ---- sitting and riding -------------------------------------------------------------

## Sit somewhere. `seat` returns the Transform3D to follow, so a seat may move.
func sit(seat: Callable, exit: Vector3) -> void:
	mode = Mode.SEATED
	_seat = seat
	_seat_exit = exit
	_shape.disabled = true
	velocity = Vector3.ZERO
	avatar.set_state("sit")
	avatar.pose.lean = 0.0
	avatar.pose.pitch = 0.0
	_dancing = false


func _seated() -> void:
	var at: Transform3D = _seat.call()
	global_position = at.origin
	_heading = at.basis.get_euler().y
	avatar.rotation = at.basis.get_euler()


func stand_up() -> void:
	mode = Mode.FOOT
	_shape.disabled = false
	avatar.set_state("ground")
	place(_seat_exit, _heading)


func start_riding(what: Vehicle) -> void:
	vehicle = what
	mode = Mode.RIDING
	_shape.disabled = true
	velocity = Vector3.ZERO
	remove_child(avatar)
	what.seat.add_child(avatar)
	avatar.visible = what.shows_rider
	avatar.transform = Transform3D.IDENTITY
	avatar.set_state("ride")
	avatar.reset_physics_interpolation()
	_dancing = false


func stop_riding(at: Vector3, yaw: float) -> void:
	vehicle.seat.remove_child(avatar)
	add_child(avatar)
	avatar.visible = true
	avatar.transform = Transform3D.IDENTITY
	avatar.set_state("ground")
	vehicle = null
	mode = Mode.FOOT
	_shape.disabled = false
	place(at, yaw)


# ---- effects ------------------------------------------------------------------------

func _make_dust() -> CPUParticles3D:
	var dust := CPUParticles3D.new()
	var puff := SphereMesh.new()
	puff.radius = 0.09
	puff.height = 0.18
	puff.radial_segments = 8
	puff.rings = 4
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(1.0, 0.95, 0.86, 0.55)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	puff.material = material
	dust.mesh = puff
	dust.amount = 14
	dust.lifetime = 0.45
	dust.one_shot = true
	dust.emitting = false
	dust.explosiveness = 1.0
	dust.direction = Vector3.UP
	dust.spread = 80.0
	dust.initial_velocity_min = 0.6
	dust.initial_velocity_max = 1.7
	dust.gravity = Vector3(0, 0.6, 0)
	dust.damping_min = 2.0
	dust.damping_max = 3.0
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.5))
	curve.add_point(Vector2(0.3, 1.0))
	curve.add_point(Vector2(1, 0.0))
	dust.scale_amount_curve = curve
	dust.local_coords = false
	return dust


func _puff(count: int) -> void:
	_dust.amount = maxi(1, count)
	_dust.restart()


# ---- saving -------------------------------------------------------------------------

func to_save() -> Dictionary:
	var at := _dry_spot
	return {"position": [at.x, at.y, at.z], "heading": _heading}


func from_save(data: Dictionary) -> void:
	var at := SaveSystem.vector(data.get("position"), Vector3(0, 0.2, 30))
	if absf(at.x) > 190.0 or absf(at.z) > 240.0 or at.y < -1.0 or at.y > 60.0:
		at = Vector3(0, 0.2, 30)
	place(at + Vector3(0, 0.1, 0), SaveSystem.number(data, "heading", 0.0))
