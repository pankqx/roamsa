class_name Vehicle
extends CharacterBody3D
## Anything the player can drive. Handling numbers come from data/balance.json, under the vehicle's kind.
## Subclasses build the model and animate it.

var kind := "scooter"
var title := "scooter"
var pace := 0.0                 ## Speed along the heading, metres per second.
var fuel := 4.0
var tank := 6.0
var rider: Player
var seat: Node3D
var shows_rider := true

var _steer := 0.0
var _slip := 0.0                ## Sideways speed. Cars slide, scooters hardly.
var _warned := false
var _use: Interactable
var _top := 15.0
var _reverse := 3.5
var _accel := 7.5
var _brake := 15.0
var _thirst := 1.6
var _empty_speed := 2.6
var _grip := 12.0
var _agility := [2.7, 1.05]
var _home := Vector3.ZERO


func _ready() -> void:
	collision_layer = 8
	collision_mask = 1 | 8
	floor_max_angle = deg_to_rad(52)
	floor_snap_length = 0.4
	add_to_group("vehicle")
	var stat := func(key: String) -> float: return float(Catalog.balance(kind + "/" + key))
	tank = stat.call("tank_litres")
	_top = stat.call("top_speed")
	_reverse = stat.call("reverse_speed")
	_accel = stat.call("acceleration")
	_brake = stat.call("brake")
	_thirst = stat.call("litres_per_km")
	_empty_speed = stat.call("empty_speed")
	_grip = stat.call("grip")
	_agility = [stat.call("turn_slow"), stat.call("turn_fast")]
	seat = Node3D.new()
	_build()
	_use = Interactable.make(self, Vector3.ZERO, _verb(), enter, _reach())
	_home = global_position


func _build() -> void:
	pass


func _animate(_delta: float) -> void:
	pass


func _verb() -> String:
	return "Drive"


func _reach() -> float:
	return 2.6


func _exits() -> Array[Vector3]:
	return [-global_basis.x * 1.5, global_basis.x * 1.5, global_basis.z * 3.0, -global_basis.z * 3.0]


func enter(player: Player) -> void:
	rider = player
	_use.prompt = ""
	player.start_riding(self)
	Sfx.play("engine_start", -6.0, 1.0 if kind == "car" else 1.5)
	Events.vehicle_entered.emit(self)


## Step out on the first side with room.
func leave() -> void:
	if rider == null or absf(pace) > 4.0:
		return
	var player := rider
	var spot := global_position + Vector3(0, 1.6, 0)
	for offset in _exits():
		if _has_room(global_position + offset):
			spot = global_position + offset
			break
	rider = null
	pace = 0.0
	_slip = 0.0
	_use.prompt = _verb()
	player.stop_riding(spot + Vector3(0, 0.05, 0), rotation.y)
	Events.vehicle_left.emit(self)


func _has_room(at: Vector3) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.26
	capsule.height = 1.4
	query.shape = capsule
	query.transform = Transform3D(Basis.IDENTITY, at + Vector3(0, 0.95, 0))
	query.collision_mask = 1 | 8
	query.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func refuel(litres: float) -> void:
	fuel = clampf(fuel + litres, 0.0, tank)
	_warned = false


func _physics_process(delta: float) -> void:
	var driving := rider != null and rider.controllable
	if rider == null and absf(pace) < 0.01 and is_on_floor():
		_animate(delta)
		return
	var throttle := Input.get_axis("move_back", "move_forward") if driving else 0.0
	var steer := Input.get_axis("move_right", "move_left") if driving else 0.0
	var handbrake := driving and Input.is_action_pressed("jump")
	_steer = lerpf(_steer, steer, 1.0 - exp(-7.0 * delta))
	var limit := _top if fuel > 0.0 else _empty_speed
	if driving and Input.is_action_pressed("sprint") and fuel > 0.0:
		limit *= 1.15
	if throttle > 0.05:
		if pace < 0.0:
			pace = move_toward(pace, 0.0, _brake * delta)
		elif pace <= limit:
			# Strong off the line, softer near the top.
			pace = minf(limit, pace + _accel * throttle * (1.15 - 0.85 * pace / limit) * delta)
		else:
			pace = move_toward(pace, limit, 4.0 * delta)
	elif throttle < -0.05:
		pace = move_toward(pace, 0.0, _brake * delta) if pace > 0.2 else move_toward(pace, -_reverse, 4.0 * delta)
	else:
		pace = move_toward(pace, 0.0, (2.2 if rider else 12.0) * delta)
	if handbrake:
		pace = move_toward(pace, 0.0, _brake * 0.55 * delta)

	# Turning. What the tyres cannot hold turns into a slide.
	var quick := clampf(absf(pace) / _top, 0.0, 1.0)
	var turn := _steer * lerpf(_agility[0], _agility[1], quick) * clampf(absf(pace) / 2.0, 0.0, 1.0) * signf(pace) * (1.45 if handbrake else 1.0) * delta
	rotation.y += turn
	_slip = lerpf(_slip + pace * sin(turn), 0.0, 1.0 - exp(-_grip * (0.22 if handbrake else 1.0) * delta))
	var forward := -global_basis.z
	var side := global_basis.x
	var drop := velocity.y - 24.0 * delta if not is_on_floor() else -0.5
	velocity = forward * pace + side * _slip + Vector3(0, drop, 0)
	var before := pace
	move_and_slide()
	var real := Vector3(velocity.x, 0, velocity.z).dot(forward)
	if absf(real) < absf(before) - 0.5:
		pace = real * 0.6
		if absf(before) > 5.0:
			Sfx.play("bonk", -4.0, 1.0, 0.1)
			if rider and rider.camera:
				rider.camera.bump(0.15)
	if fuel > 0.0 and rider:
		fuel = maxf(0.0, fuel - absf(pace) * delta * 0.001 * _thirst)
		if fuel < tank * 0.15 and not _warned:
			_warned = true
			Events.toast_requested.emit("Fuel is low. Full Tank is in the south-west.", "warn")
		if fuel <= 0.0:
			Events.toast_requested.emit("Out of fuel. It will still coast slowly.", "warn")
	_animate(delta)
	if rider:
		Sfx.loop("engine", 0.20 + 0.30 * quick if fuel > 0.0 else 0.0, "Effects", (0.55 if kind == "car" else 0.85) + 0.95 * quick)
		Sfx.loop("skid", clampf((absf(_slip) - 2.2) / 5.0, 0.0, 0.6) if kind == "car" else 0.0, "Effects")
	if global_position.y < -1.3:
		_recover()


## Drove into the sea.
func _recover() -> void:
	pace = 0.0
	if rider:
		leave()
	global_position = _home
	velocity = Vector3.ZERO
	reset_physics_interpolation()
	Events.toast_requested.emit("The harbour crew towed your %s back." % title, "info")
