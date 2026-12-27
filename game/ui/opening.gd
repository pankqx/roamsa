class_name Opening
extends Control
## The film at the start of a new game: a day in the city in twenty seconds, then the fall from space.
## Shots are data. Each one moves a camera between two views while the clock runs.

signal finished

## seconds, hour from, hour to, camera from, camera to, look from, look to, lens, title, line
const SHOTS := [
	[4.6, 5.4, 6.9, Vector3(-46, 3.0, 128), Vector3(-26, 7.5, 121), Vector3(6, 9, 152), Vector3(4, 13, 153), 52.0, "", "There is a small planet that never quite goes quiet."],
	[4.2, 7.6, 8.8, Vector3(3.4, 1.1, 70), Vector3(2.4, 2.0, 47), Vector3(0, 7, -10), Vector3(0, 8, -40), 58.0, "", "People here are always on their way to something."],
	[4.2, 11.6, 13.0, Vector3(112, 58, 78), Vector3(70, 46, 112), Vector3(4, 8, -8), Vector3(-6, 6, -14), 50.0, "", "Nobody will tell you what to do."],
	[4.2, 17.3, 18.0, Vector3(-13, 1.7, -72), Vector3(-6, 2.6, -80), Vector3(0, 17, -112), Vector3(-14, 27, -124), 62.0, "", "That is the good part."],
	[5.0, 19.3, 20.2, Vector3(30, 2.0, 31), Vector3(37, 3.2, 36), Vector3(46, 3.4, 50), Vector3(48, 4.0, 60), 60.0, "CENTRAL CITY", "Population: growing"],
]
const BAR := 0.12

var main: Node3D
var camera: Camera3D

var _shot := -1
var _clock := 0.0
var _title: Label
var _line: Label
var _cut: ColorRect
var _leaving := false


func _ready() -> void:
	theme = Ui.theme()
	Ui.full(self)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for top: bool in [true, false]:
		var bar := ColorRect.new()
		bar.color = Color.BLACK
		add_child(bar)
		bar.anchor_right = 1.0
		bar.anchor_top = 0.0 if top else 1.0 - BAR
		bar.anchor_bottom = BAR if top else 1.0
	_title = Ui.outlined(Ui.label("", 120, Ui.CREAM, true), 26)
	add_child(_title)
	_title.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_line = Ui.outlined(Ui.label("", 36, Ui.CREAM), 12)
	add_child(_line)
	_line.anchor_right = 1.0
	_line.anchor_top = 0.765
	_line.anchor_bottom = 0.85
	_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cut = ColorRect.new()
	_cut.color = Color.BLACK
	_cut.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(Ui.full(_cut))
	var skip := Ui.label("%s to skip" % Ui.key_name("interact"), 20, Color(Ui.CREAM, 0.8))
	add_child(skip)
	skip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	skip.offset_left = -170
	skip.offset_top = -52
	camera.current = true
	camera.h_offset = 0.0
	Planet.set_radius(Planet.PLAY_RADIUS)
	main.air.space = 0.0
	main.air.fixed_sun = Vector3.ZERO
	main.air.environment.fog_enabled = true
	main.air.set_quality(Settings.quality)
	main.call("_set_margins", 24.0)
	_next()


func _next() -> void:
	_shot += 1
	_clock = 0.0
	if _shot >= SHOTS.size():
		_leave()
		return
	_title.text = SHOTS[_shot][8]
	_line.text = SHOTS[_shot][9]
	_apply(0.0)
	GameClock.hour = SHOTS[_shot][1]
	get_tree().call_group("citizen", "settle")
	get_tree().call_group("citizen", "set", "_rest", 0.5)
	main.crowd.gather(SHOTS[_shot][3], SHOTS[_shot][5])


func _process(delta: float) -> void:
	if _leaving:
		return
	_clock += delta
	var length: float = SHOTS[_shot][0]
	_apply(clampf(_clock / length, 0.0, 1.0))
	if _clock >= length:
		_next()


func _apply(t: float) -> void:
	var s: Array = SHOTS[_shot]
	var ease := lerpf(t, smoothstep(0.0, 1.0, t), 0.5)
	camera.position = (s[3] as Vector3).lerp(s[4], ease)
	camera.look_at((s[5] as Vector3).lerp(s[6], ease))
	camera.fov = s[7]
	Planet.set_origin(camera.position)
	GameClock.hour = lerpf(s[1], s[2], t)
	var fade := smoothstep(0.0, 0.12, t) * (1.0 - smoothstep(0.92, 1.0, t))
	_cut.color.a = 1.0 - fade
	var words := smoothstep(0.12, 0.28, t) * (1.0 - smoothstep(0.82, 0.92, t))
	_line.modulate.a = words
	_title.modulate.a = words
	_title.scale = Vector2.ONE


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact") or event.is_action_pressed("pause") or event.is_action_pressed("jump"):
		get_viewport().set_input_as_handled()
		_leave()


func _leave() -> void:
	if _leaving:
		return
	_leaving = true
	_cut.color.a = 1.0
	GameClock.hour = 16.4
	finished.emit()
