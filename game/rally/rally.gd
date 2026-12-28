class_name Rally
extends Node3D
## Jugaad Rally: short physics tracks, two pedals, instant restarts.
## Main opens it over the hidden city and closes it again. Levels are data, in data/rally.json.

signal left

enum Phase { READY, DRIVING, FAILED, WON }

const FAR_FROM_TOWN := Vector3(0, 0, 4000)  ## The city's solid parts stay where they are.
const TICKS := 120
const GRAVITY := 13.0  ## A bit heavier than life, so that cars land instead of floating.
const RETRY_AFTER := 1.15
const SUN := Vector3(-0.42, 0.78, 0.62)
const SKIP_AFTER := 8

var level := 0
var phase := Phase.READY
var car: RallyCar
var track: RallyTrack
var camera: Camera3D
var time := 0.0
var tries := 0
## Tests and the pedals on the screen steer through this. 0 means: read the keys.
var pedal := 0.0

var _hud: RallyHud
var _backdrop: RallyBackdrop
var _focus := Vector3.ZERO
var _since := 0.0
var _reach := 1.0
var _old_ticks := 60


static func levels() -> Array:
	return Catalog.rally["levels"]


static func vehicle(level_data: Dictionary) -> Dictionary:
	return Catalog.rally["vehicles"][level_data["car"]]


func _ready() -> void:
	position = FAR_FROM_TOWN
	_old_ticks = Engine.physics_ticks_per_second
	Engine.physics_ticks_per_second = TICKS
	camera = Camera3D.new()
	camera.fov = 30.0
	camera.near = 1.0
	camera.far = 3000.0
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(camera)
	Ink.on(camera)
	camera.current = true
	_backdrop = RallyBackdrop.new()
	add_child(_backdrop)
	_hud = RallyHud.new()
	_hud.rally = self
	add_child(_hud)
	_hud.show_levels()
	load_level(clampi(RallyBook.next_level(), 0, levels().size() - 1))


func _exit_tree() -> void:
	Engine.physics_ticks_per_second = _old_ticks
	PhysicsServer3D.area_set_param(get_viewport().find_world_3d().space, PhysicsServer3D.AREA_PARAM_GRAVITY, 9.8)
	Sfx.loop("engine", 0.0)


## Open a level fresh, with zero tries.
func load_level(index: int) -> void:
	level = index
	tries = 0
	_backdrop.arrange(level)
	restart()
	_focus = _aim()
	_reach = 1.0


func restart() -> void:
	if car:
		car.queue_free()
		track.queue_free()
	var data: Dictionary = levels()[level]
	PhysicsServer3D.area_set_param(get_viewport().find_world_3d().space, PhysicsServer3D.AREA_PARAM_GRAVITY, GRAVITY * float(data.get("gravity", 1.0)))
	track = RallyTrack.create(data)
	add_child(track)
	var spec := vehicle(data).duplicate()
	if spec.has("colors"):
		spec["model"] = spec["colors"][level % (spec["colors"] as Array).size()]
	car = RallyCar.create(spec, track.start())
	car.broke.connect(_on_broke)
	add_child(car)
	phase = Phase.READY
	time = 0.0
	_since = 0.0
	tries += 1
	_hud.level_started()


func _input_pedal() -> float:
	if pedal != 0.0:
		return pedal
	var keys := Input.get_axis("move_left", "move_right") + Input.get_axis("move_back", "move_forward")
	return clampf(keys, -1.0, 1.0)


func _physics_process(delta: float) -> void:
	if car == null:
		return
	var push := 0.0 if _hud.menu_open() else _input_pedal()
	_since += delta
	match phase:
		Phase.READY:
			if push != 0.0:
				phase = Phase.DRIVING
				_hud.drive()
		Phase.DRIVING:
			time += delta
	if phase in [Phase.READY, Phase.DRIVING]:
		car.throttle = push
		var at := car.place_now() - global_position
		var goal: Array = levels()[level]["finish"]
		if at.y < track.floor_height() - 9.0:
			car.fall_apart("fell")
		elif at.x > float(goal[0]) and at.y > float(goal[1]) - 1.0:
			_win()
	elif phase == Phase.FAILED and _since > RETRY_AFTER:
		restart()
	elif phase == Phase.WON:
		car.throttle = 0.0


func _on_broke(why: String) -> void:
	if phase == Phase.WON:
		return
	phase = Phase.FAILED
	_since = 0.0
	Sfx.play("crash" if why != "fell" else "splash", -4.0, 1.0, 0.08)
	_hud.failed(why)


func _win() -> void:
	phase = Phase.WON
	_since = 0.0
	car.settle()
	var prize := RallyBook.finished(String(levels()[level]["id"]), time)
	Sfx.play("win", -3.0)
	_confetti()
	_hud.won(time, prize)


func next() -> void:
	if level + 1 < levels().size():
		load_level(level + 1)
	else:
		_hud.show_levels()


func leave() -> void:
	left.emit()


func _aim() -> Vector3:
	return car.place_now() + Vector3(float(levels()[level].get("lead", 4.2)) + clampf(car.speed() * 0.22, -2.0, 3.5), 1.6, 0)


func _process(delta: float) -> void:
	if car == null:
		return
	var goal := _aim()
	if phase == Phase.FAILED:
		goal = _focus.lerp(goal, 0.25)
	goal.y = maxf(goal.y, global_position.y + track.floor_height() - 2.0)  # Never follow a car under the sea.
	_focus.x = lerpf(_focus.x, goal.x, 1.0 - exp(-delta * 5.0))
	_focus.y = lerpf(_focus.y, goal.y, 1.0 - exp(-delta * 3.0))
	_focus.z = global_position.z
	# Portrait phones see less to the side, so step back.
	var view := get_viewport().get_visible_rect().size
	var wide := clampf(1.55 / maxf(view.x / maxf(view.y, 1.0), 0.4), 1.0, 2.6)
	_reach = lerpf(_reach, float(levels()[level].get("zoom", 1.0)) * wide * (1.0 + clampf(absf(car.speed()) - 8.0, 0.0, 14.0) * 0.012), 1.0 - exp(-delta * 1.5))
	camera.global_position = _focus + Vector3(-3.4, 5.6, 30.0) * _reach
	camera.look_at(_focus + Vector3(0.4, 0, 0))
	Planet.set_origin(_focus)
	Planet.set_radius(2600.0)
	var revs := absf(car.wheels[0].angular_velocity.z) / 30.0
	Sfx.loop("engine", 0.0 if car.broken or _hud.menu_open() else 0.34 + 0.3 * absf(car.throttle), "Effects", 0.75 + revs * 0.8 + 0.12 * absf(car.throttle))


func _unhandled_input(event: InputEvent) -> void:
	if _hud.menu_open():
		return
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		_hud.show_levels()
	elif event.is_action_pressed("radio") or event.is_action_pressed("jump") or event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		if phase == Phase.WON:
			next()
		elif phase == Phase.DRIVING or _since > 0.15:
			restart()


func _confetti() -> void:
	var goal: Array = levels()[level]["finish"]
	for color: Color in [Ui.GOLD, Ui.CORAL, Ui.TEAL, Ui.ROSE]:
		var burst := CPUParticles3D.new()
		var paper := QuadMesh.new()
		paper.size = Vector2(0.22, 0.14)
		var paint := StandardMaterial3D.new()
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		paint.albedo_color = color
		paint.cull_mode = BaseMaterial3D.CULL_DISABLED
		paper.material = paint
		burst.mesh = paper
		burst.amount = 34
		burst.one_shot = true
		burst.explosiveness = 0.95
		burst.lifetime = 2.6
		burst.direction = Vector3.UP
		burst.spread = 40.0
		burst.initial_velocity_min = 7.0
		burst.initial_velocity_max = 13.0
		burst.gravity = Vector3(0, -8, 0)
		burst.damping_min = 1.0
		burst.damping_max = 3.0
		burst.angular_velocity_min = -400.0
		burst.angular_velocity_max = 400.0
		burst.particle_flag_rotate_y = true
		burst.position = Vector3(goal[0], float(goal[1]) + 1.0, 0)
		track.add_child(burst)
		burst.emitting = true
