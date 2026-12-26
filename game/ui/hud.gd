class_name Hud
extends Control
## What you see while playing. It only listens. It never changes anything.

const AREAS := [  # name, x range, z range
	["Sunwheel Plaza", -27, 27, -27, 27], ["Lantern Market", 11, 78, 11, 78], ["Zenith", 11, 78, -78, -11], ["Marigold", -78, -11, -78, -11],
	["Lotus Park", -78, -11, 11, 78], ["The Promenade", -96, 96, 95, 109], ["The Pier", -16, 16, 110, 166], ["Sun Gate", -30, 30, -122, -96], ["The Spire", -22, 22, -190, -146], ["Sunset Beach", -118, 118, 109.5, 135],
]

var player: Player
var goal := Callable()  ## Returns [text, world position] while something is being tracked, or an empty array.

var _time: Label
var _weather: Icon
var _sols: Label
var _shown_sols := 0.0
var _prompt: PanelContainer
var _prompt_text: Label
var _toasts: VBoxContainer
var _talk: PanelContainer
var _talk_name: Label
var _talk_job: Label
var _talk_line: Label
var _talk_left := 0.0
var _ride: PanelContainer
var _speed: Label
var _fuel: ProgressBar
var _place: Label
var _area := ""
var _marker: PanelContainer
var _marker_text: Label
var _debug: Label
var _map: Minimap
var _station: Label


func _ready() -> void:
	theme = Ui.theme()
	Ui.full(self)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var top := Ui.row(12)
	add_child(top)
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 28
	top.offset_right = -28
	top.offset_top = 24
	_weather = Icon.make("clear", 34)
	_time = Ui.label("", 28, Ui.CREAM, true)
	top.add_child(_chip([_weather, _time]))
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(gap)
	_sols = Ui.label("", 28, Ui.CREAM, true)
	top.add_child(_chip([Icon.make("coin", 34), _sols]))

	_place = Ui.outlined(Ui.label("", 58, Ui.CREAM, true), 18)
	add_child(_place)
	_place.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_place.offset_top = 96
	_place.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place.modulate.a = 0.0

	_toasts = Ui.column(10)
	add_child(_toasts)
	_toasts.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_toasts.offset_left = -460
	_toasts.offset_right = -28
	_toasts.offset_top = 96
	_toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE

	_prompt = PanelContainer.new()
	_prompt.add_theme_stylebox_override("panel", Ui.box(Ui.INK, 20, 10, 5, Color("#0f0c2c")))
	var line := Ui.row(12)
	_prompt.add_child(line)
	var key := PanelContainer.new()
	key.add_theme_stylebox_override("panel", Ui.box(Ui.CREAM, 10, 4, 4, Ui.SAND.darkened(0.2)))
	var key_text := Ui.label(Ui.key_name("interact"), 24, Ui.INK, true)
	key_text.custom_minimum_size = Vector2(30, 0)
	key_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	key.add_child(key_text)
	line.add_child(key)
	_prompt_text = Ui.label("", 26, Ui.CREAM, true)
	line.add_child(_prompt_text)
	add_child(_prompt)
	_prompt.visible = false

	_talk = PanelContainer.new()
	var words := Ui.column(2)
	_talk.add_child(words)
	var who := Ui.row(12)
	words.add_child(who)
	_talk_name = Ui.label("", 30, Ui.CORAL.darkened(0.12), true)
	_talk_job = Ui.label("", 21, Ui.MUTED)
	_talk_job.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	who.add_child(_talk_name)
	who.add_child(_talk_job)
	_talk_line = Ui.label("", 26)
	_talk_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_talk_line.custom_minimum_size = Vector2(700, 0)
	words.add_child(_talk_line)
	add_child(_talk)
	_talk.visible = false

	_ride = PanelContainer.new()
	_ride.add_theme_stylebox_override("panel", Ui.box(Ui.INK, 24, 16, 6, Color("#0f0c2c")))
	var dash := Ui.column(6)
	_ride.add_child(dash)
	_speed = Ui.label("0 km/h", 40, Ui.CREAM, true)
	dash.add_child(_speed)
	var tank := Ui.row(10)
	dash.add_child(tank)
	tank.add_child(Icon.make("fuel", 28))
	_fuel = ProgressBar.new()
	_fuel.show_percentage = false
	_fuel.custom_minimum_size = Vector2(190, 18)
	_fuel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_fuel.add_theme_stylebox_override("background", Ui.box(Ui.DEEP, 9, 0))
	_fuel.add_theme_stylebox_override("fill", Ui.box(Ui.GOLD, 9, 0))
	tank.add_child(_fuel)
	add_child(_ride)
	_ride.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_ride.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_ride.offset_left = 348
	_ride.offset_bottom = -28
	_ride.visible = false

	_marker = PanelContainer.new()
	_marker.add_theme_stylebox_override("panel", Ui.box(Ui.CREAM, 16, 8, 4, Ui.ROSE))
	var pin := Ui.row(8)
	_marker.add_child(pin)
	pin.add_child(Icon.make("pin", 28))
	_marker_text = Ui.label("", 21, Ui.INK, true)
	pin.add_child(_marker_text)
	add_child(_marker)
	_marker.visible = false

	var frame := PanelContainer.new()
	var edge := Ui.box(Ui.INK, 22, 7, 5, Color("#0f0c2c"))
	frame.add_theme_stylebox_override("panel", edge)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map = Minimap.new()
	_map.player = player
	_map.goal = goal
	_map.places = [[Vector3(48, 0, 14), Ui.ROSE.darkened(0.15), "L"], [Vector3(-50, 0, -12), Ui.TEAL.darkened(0.15), "H"], [Vector3(-61.5, 0, 64), Color("#c9541b"), "F"], [Vector3(0, 0, 146), Color("#5a49c4"), "W"]]
	frame.add_child(_map)
	add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	frame.grow_vertical = Control.GROW_DIRECTION_BEGIN
	frame.offset_left = 28
	frame.offset_bottom = -28

	_station = Ui.outlined(Ui.label("", 30, Ui.CREAM, true), 12)
	add_child(_station)
	_station.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_station.offset_top = 30
	_station.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_station.modulate.a = 0.0
	Events.station_changed.connect(_on_station)

	_debug = Ui.outlined(Ui.label("", 18, Ui.CREAM), 6)
	_debug.position = Vector2(30, 90)
	_debug.visible = false
	add_child(_debug)

	Events.prompt_changed.connect(_on_prompt)
	Events.toast_requested.connect(toast)
	Events.dialogue_requested.connect(_on_talk)
	Events.vehicle_entered.connect(func(_v: Node3D) -> void: _talk_left = 0.0)
	_shown_sols = Ledger.balance()


func _chip(parts: Array) -> PanelContainer:
	var panel := PanelContainer.new()
	var style := Ui.box(Ui.INK, 22, 10, 5, Color("#0f0c2c"))
	style.content_margin_left = 16
	style.content_margin_right = 20
	panel.add_theme_stylebox_override("panel", style)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var line := Ui.row(10)
	panel.add_child(line)
	for part: Control in parts:
		line.add_child(part)
	return panel


func _on_prompt(text: String) -> void:
	_prompt.visible = not text.is_empty()
	_prompt_text.text = text
	_prompt.reset_size.call_deferred()


func _on_station(station: String, line: String) -> void:
	_station.text = station if line.is_empty() else "%s   %s" % [station, line]
	var tween := create_tween()
	tween.tween_property(_station, "modulate:a", 1.0, 0.2)
	tween.tween_interval(2.4)
	tween.tween_property(_station, "modulate:a", 0.0, 0.6)


func toast(text: String, kind := "info") -> void:
	var color: Color = {"info": Ui.CREAM, "good": Color("#d6f5e3"), "warn": Color("#ffe1b0")}.get(kind, Ui.CREAM)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Ui.box(color, 18, 14, 5, color.darkened(0.2)))
	var words := Ui.label(text, 22)
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.custom_minimum_size = Vector2(380, 0)
	panel.add_child(words)
	_toasts.add_child(panel)
	while _toasts.get_child_count() > 4:
		var oldest := _toasts.get_child(0)
		_toasts.remove_child(oldest)
		oldest.queue_free()
	panel.modulate.a = 0.0
	var tween := panel.create_tween()
	tween.tween_property(panel, "modulate:a", 1.0, 0.15)
	tween.tween_interval(3.2 + text.length() * 0.03)
	tween.tween_property(panel, "modulate:a", 0.0, 0.4)
	tween.tween_callback(panel.queue_free)


func _on_talk(speaker: String, job: String, line: String) -> void:
	_talk_name.text = speaker
	_talk_job.text = job
	_talk_line.text = line
	_talk.visible = true
	_talk.reset_size()
	_talk_left = clampf(line.length() * 0.075, 2.8, 7.0)


func _process(delta: float) -> void:
	var screen := size
	_time.text = "%s   Day %d" % [GameClock.time_text(), GameClock.day]
	_weather.kind = "night" if GameClock.is_night() and GameClock.weather == "clear" else GameClock.weather
	_shown_sols = lerpf(_shown_sols, Ledger.balance(), 1.0 - exp(-8.0 * delta))
	_sols.text = str(roundi(_shown_sols))
	_talk_left -= delta
	_talk.visible = _talk_left > 0.0
	_talk.position = Vector2((screen.x - _talk.size.x) * 0.5, screen.y - _talk.size.y - 104)
	_prompt.position = Vector2((screen.x - _prompt.size.x) * 0.5, screen.y - _prompt.size.y - 32)
	if player == null:
		return
	var riding := player.mode == Player.Mode.RIDING
	_ride.visible = riding
	if riding:
		_speed.text = "%d km/h" % roundi(absf(player.vehicle.pace) * 3.6)
		_fuel.max_value = player.vehicle.tank
		_fuel.value = player.vehicle.fuel
	_watch_area()
	_update_marker()
	if _debug.visible:
		_debug.text = "%d fps  %.1f ms\n%d draw calls\n%.2f M triangles\n%s quality" % [Engine.get_frames_per_second(), 1000.0 / maxf(Engine.get_frames_per_second(), 1.0), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1e6, Settings.quality.capitalize()]


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("performance"):
		_debug.visible = not _debug.visible


func _watch_area() -> void:
	var at := player.global_position
	for area: Array in AREAS:
		if at.x > area[1] and at.x < area[2] and at.z > area[3] and at.z < area[4]:
			if area[0] != _area:
				_area = area[0]
				_announce(_area)
			return


func _announce(text: String) -> void:
	_place.text = text
	Events.place_entered.emit(text)
	var tween := create_tween()
	tween.tween_property(_place, "modulate:a", 1.0, 0.4)
	tween.tween_interval(1.8)
	tween.tween_property(_place, "modulate:a", 0.0, 0.8)


## Pin the goal to the edge of the screen when it is out of view.
func _update_marker() -> void:
	var info: Array = goal.call() if goal.is_valid() else []
	_marker.visible = not info.is_empty()
	if info.is_empty():
		return
	var camera := get_viewport().get_camera_3d()
	var world: Vector3 = info[1]
	_marker_text.text = "%s  %d m" % [info[0], roundi(world.distance_to(player.global_position))]
	var drawn := Planet.wrap(world + Vector3(0, 2.6, 0))
	var spot := camera.unproject_position(drawn)
	var half := _marker.size * 0.5
	if camera.is_position_behind(drawn):
		spot = Vector2(screen_edge(spot).x, size.y)
	_marker.position = Vector2(clampf(spot.x, half.x + 28, size.x - half.x - 28), clampf(spot.y, 130.0, size.y - 170.0)) - half


func screen_edge(spot: Vector2) -> Vector2:
	return Vector2(size.x if spot.x < size.x * 0.5 else 0.0, spot.y)
