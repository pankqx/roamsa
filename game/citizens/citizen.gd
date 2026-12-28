class_name Citizen
extends Node3D
## One inhabitant. Goes where their day says, does something there, and notices the player.

enum Doing { WALKING, RESTING }

const FAR := 62.0
const GONE := 150.0

var info := {}
var avatar: Avatar
var crowd: Crowd
## Read by Traffic: true while on or next to a road.
var crossing := false

var _path: PackedVector3Array = []
var _step := 0
var _doing := Doing.RESTING
var _rest := 0.0
var _pace := 1.4
var _heading := 0.0
var _side := 0.0
var _place := ""
var _speed := 0.0
var _dodge := Vector3.ZERO
var _smiled := 0.0
var _line := 0
var _talk := 0.0
var _use: Interactable


func setup(data: Dictionary, owner_crowd: Crowd) -> void:
	info = data
	crowd = owner_crowd
	avatar = Avatar.new()
	add_child(avatar)
	avatar.dress(outfit(data["look"]))
	_pace = randf_range(1.25, 1.85)
	_side = randf_range(-1.15, 1.15)
	add_to_group("citizen")
	if data.has("lines"):
		_use = Interactable.make(self, Vector3.ZERO, "Talk to " + String(data["name"]), _talk_to, 2.0)


## Turn item ids into data for Avatar.dress().
static func outfit(ids: Dictionary) -> Dictionary:
	var result := {"skin": ids["skin"], "eyes": ids.get("eyes", "#3b2415"), "hair_color": ids["hair_color"], "face": ids.get("face", "soft")}
	for slot in Wardrobe.SLOTS:
		var item := Catalog.item(String(ids.get(slot, "")))
		if not item.is_empty():
			result[slot] = {"mesh": item["mesh"], "colors": item["colors"], "print": item.get("print", "")}
	return result


func planned_place(hour: float) -> String:
	var day: Array = info["day"]
	var place := String(day[-1][1])
	for entry: Array in day:
		if hour >= float(entry[0]):
			place = String(entry[1])
	return place


## Appear wherever they should be at this hour.
func settle() -> void:
	_place = planned_place(GameClock.hour)
	var node := crowd.node_in(_place)
	global_position = crowd.position_of(node) + _scatter()
	_heading = randf() * TAU
	_doing = Doing.RESTING
	_rest = randf_range(0.0, 14.0)
	avatar.rotation.y = _heading
	_choose_activity()
	reset_physics_interpolation()


func named() -> bool:
	return not String(info["name"]).is_empty()


## Step into the street at `from`, already on the way to `to`.
func appear(from: Vector3, to: Vector3) -> void:
	global_position = from + _scatter()
	_path = crowd.route(from, crowd.nearest(to))
	_step = mini(1, _path.size() - 1)
	if _path.size() < 2:
		_doing = Doing.RESTING
		_rest = randf_range(4.0, 12.0)
		_choose_activity()
	else:
		var way := _path[1] - _path[0]
		global_position = _path[0].lerp(_path[1], randf_range(0.0, 0.7)) + _scatter()
		_heading = atan2(-way.x, -way.z)
		_speed = _pace
		_doing = Doing.WALKING
		avatar.set_state("ground")
	avatar.rotation.y = _heading
	reset_physics_interpolation()


func _scatter() -> Vector3:
	return Vector3(randf_range(-1.1, 1.1), 0, randf_range(-1.1, 1.1))


func _go_to(place: String) -> void:
	_place = place
	_path = crowd.route(global_position, crowd.node_in(place))
	_step = 0
	if _path.is_empty():
		_rest = 5.0
		return
	_doing = Doing.WALKING
	avatar.set_state("ground")


func _physics_process(delta: float) -> void:
	var player := crowd.player
	var distance := global_position.distance_to(player.global_position) if player else 0.0
	visible = distance < GONE
	var near := distance < (FAR if Settings.quality != "low" else FAR * 0.65)
	if avatar.tree.active != near:
		avatar.tree.active = near
		avatar.set_process(near)
	if _talk > 0.0:
		_talk -= delta
		_face(player.global_position - global_position, delta, 9.0)
		_speed = move_toward(_speed, 0.0, delta * 8.0)
		if _talk <= 0.0:
			_choose_activity() if _doing == Doing.RESTING else avatar.set_state("ground")
	elif _doing == Doing.WALKING:
		_walk(delta)
	else:
		_speed = move_toward(_speed, 0.0, delta * 6.0)
		_rest -= delta
		if _rest <= 0.0:
			_go_to(planned_place(GameClock.hour))
	avatar.set_shadow(distance < (20.0 if Settings.quality == "low" else 60.0))
	if near:
		avatar.rotation.y = _heading
		avatar.set_speed(_speed, delta)
		_notice(player, distance, delta)


func _walk(delta: float) -> void:
	var goal := _path[_step]
	if _step + 1 < _path.size():
		var ahead := (_path[_step + 1] - goal).normalized()
		goal += Vector3(-ahead.z, 0, ahead.x) * _side
	else:
		goal += Vector3(_side, 0, -_side) * 0.8
	var offset := goal - global_position
	var flat := Vector3(offset.x, 0, offset.z)
	if flat.length() < 0.7:
		_step += 1
		if _step >= _path.size():
			_arrive()
			return
	_face(flat, delta, 5.0)
	_speed = move_toward(_speed, _pace, delta * 3.0)
	var forward := Vector3(-sin(_heading), 0, -cos(_heading))
	_dodge = _dodge.move_toward(Vector3.ZERO, delta * 2.5)
	global_position += (forward * _speed + _dodge) * delta
	global_position.y = lerpf(global_position.y, crowd.ground_height(global_position, goal.y), 1.0 - exp(-12.0 * delta))
	crossing = crowd.on_road(global_position)


func _arrive() -> void:
	_doing = Doing.RESTING
	crossing = false
	_rest = randf_range(9.0, 30.0)
	_choose_activity()


func _choose_activity() -> void:
	var roll := randf()
	if _place in ["plaza", "market"] and (GameClock.hour > 13.0 or GameClock.is_night()) and roll < 0.30:
		avatar.set_state("dance")
	elif _place in ["market", "chai", "shops", "cinema", "plaza"] and roll < 0.55:
		avatar.set_state("talk")
	else:
		avatar.set_state("ground")


func _face(direction: Vector3, delta: float, rate: float) -> void:
	if direction.length_squared() > 0.001:
		_heading = lerp_angle(_heading, atan2(-direction.x, -direction.z), 1.0 - exp(-rate * delta))


## Turn the head towards the player, smile sometimes, and step aside for runners.
func _notice(player: Player, distance: float, delta: float) -> void:
	_smiled -= delta
	if player == null or distance > 5.0:
		avatar.pose.look_yaw = 0.0
		avatar.pose.look_pitch = 0.0
		return
	var offset := player.global_position - global_position
	avatar.pose.look_yaw = angle_difference(_heading, atan2(-offset.x, -offset.z))
	if _smiled < 0.0 and distance < 3.2 and absf(avatar.pose.look_yaw) < 1.2:
		_smiled = randf_range(8.0, 20.0)
		avatar.smile(1.8)
	if player.mode == Player.Mode.RIDING and player.speed() > 3.0 and distance < 4.6:
		# Jump out of the way, sideways to where the vehicle is heading.
		var ahead := -player.vehicle.global_basis.z
		var side := Vector3(-ahead.z, 0, ahead.x)
		var clear := -offset
		if clear.dot(ahead) > -1.0 and absf(clear.dot(side)) < 2.2:
			var way := side * (1.0 if clear.dot(side) >= 0.0 else -1.0)
			_dodge = way * 5.5
			if _doing == Doing.RESTING or _talk > 0.0:
				global_position += _dodge * delta
			avatar.set_mood("ooh", 1.0)
			get_tree().create_timer(1.0).timeout.connect(func() -> void: avatar.set_mood(""))
	elif distance < 1.1 and _talk <= 0.0:
		var away := -Vector3(offset.x, 0, offset.z).normalized()
		_dodge = away * (2.4 if player.speed() > 5.0 else 1.1)
		if _doing == Doing.RESTING:
			global_position += _dodge * delta
		if player.speed() > 5.0:
			avatar.set_mood("ooh", 0.8)
			get_tree().create_timer(0.7).timeout.connect(func() -> void: avatar.set_mood(""))


func greeted_by(player: Player) -> void:
	if global_position.distance_to(player.global_position) < 7.0:
		get_tree().create_timer(randf_range(0.3, 0.8)).timeout.connect(avatar.wave)


func _talk_to(_player: Player) -> void:
	var lines: Array = info["lines"]
	var line := String(lines[_line % lines.size()])
	_line += 1
	_talk = clampf(line.length() * 0.07, 2.4, 6.0)
	avatar.set_state("talk")
	avatar.talk_for(_talk - 0.6)
	avatar.smile(_talk)
	Sfx.play("talk", -10.0, 1.0 + (hash(info["id"]) % 7 - 3) * 0.07, 0.03)
	Events.dialogue_requested.emit(String(info["name"]), String(info["job"]), line)
