extends Node
## Player options. Kept apart from the save so they survive a new game.

var path := "user://settings.cfg"
const PROFILES: Array[String] = ["low", "medium", "high", "ultra"]
## How sharp the 3D picture is, compared to the screen. In a browser this follows the speed of the computer.
const SHARPNESS: Array[float] = [1.0, 0.87, 0.75, 0.65, 0.55, 0.47]

var quality := "medium"
var look_sensitivity := 1.0
var invert_y := false
var camera_effects := true
var fullscreen := false
var nights := true
var volume := {"Master": 0.9, "Music": 0.55, "Ambience": 0.8, "Effects": 0.9}


var _adapts := OS.has_feature("web") or OS.has_feature("mobile")
var _step := 2
var _frames := 0
var _spent := 0.0
var _last := 0
var _tried := 0.0   # what a picture cost before the last step down
var _calm := 0      # good measurements in a row
var _patience := 3  # how many of those it takes before a sharper picture is tried
var _hold := 0      # measurements to sit out


func _ready() -> void:
	if OS.has_feature("web") or OS.has_feature("mobile"):
		quality = "low"
	for bus: String in ["Music", "Ambience", "Effects"]:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	var file := ConfigFile.new()
	if file.load(path) == OK:
		var saved := String(file.get_value("video", "quality", quality))
		quality = saved if saved in PROFILES else quality
		fullscreen = bool(file.get_value("video", "fullscreen", fullscreen))
		nights = bool(file.get_value("world", "nights", nights))
		look_sensitivity = clampf(float(file.get_value("controls", "sensitivity", 1.0)), 0.2, 3.0)
		invert_y = bool(file.get_value("controls", "invert_y", false))
		camera_effects = bool(file.get_value("controls", "camera_effects", true))
		for bus: String in volume:
			volume[bus] = clampf(float(file.get_value("audio", bus, volume[bus])), 0.0, 1.0)
	apply()


func apply() -> void:
	for bus: String in volume:
		var index := AudioServer.get_bus_index(bus)
		AudioServer.set_bus_volume_db(index, linear_to_db(maxf(volume[bus], 0.0001)))
		AudioServer.set_bus_mute(index, volume[bus] <= 0.001)
	var view := get_viewport()
	view.msaa_3d = {"low": Viewport.MSAA_DISABLED, "medium": Viewport.MSAA_2X, "high": Viewport.MSAA_4X, "ultra": Viewport.MSAA_4X}[quality]
	_step = 2 if quality == "low" else 0
	view.scaling_3d_scale = SHARPNESS[_step]
	view.mesh_lod_threshold = {"low": 5.0, "medium": 2.0, "high": 1.0, "ultra": 0.6}[quality]
	if DisplayServer.get_name() != "headless" and not OS.has_feature("web"):
		var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
		if fullscreen != (DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN):
			DisplayServer.window_set_mode(mode)
	Events.quality_changed.emit(quality)


func _process(_delta: float) -> void:
	if not _adapts:
		return
	var now := Time.get_ticks_usec()
	var took := (now - _last) / 1000.0
	_last = now
	# A long pause is loading, or a tab in the background. It says nothing about drawing.
	if took > 400.0:
		_frames = 0
		_spent = 0.0
		return
	_frames += 1
	_spent += took
	if _spent > 1600.0:
		_judge(_spent / _frames)
		_frames = 0
		_spent = 0.0


## Under 48 pictures a second: fewer pixels. Steady for a while: try more, and wait longer each time that fails.
func _judge(cost: float) -> void:
	if _hold > 0:
		_hold -= 1
		return
	if cost > 20.8:
		_calm = 0
		if _tried > 0.0 and cost > _tried * 0.94:
			# The last step down did not help, so pixels are not the problem. Give them back and leave it for a minute.
			_tried = 0.0
			_hold = 36
			_sharpen(-1)
		elif _step < SHARPNESS.size() - 1:
			_tried = cost
			_patience = mini(_patience * 2, 40)
			_sharpen(1)
		return
	_tried = 0.0
	_calm += 1
	if _calm >= _patience and _step > 0 and cost < 17.6:
		_calm = 0
		_sharpen(-1)


## Another screen draws other things, so what was learned about speed starts again.
func new_view() -> void:
	_tried = 0.0
	_hold = 0
	_calm = 0
	_frames = 0
	_spent = 0.0


func _sharpen(steps: int) -> void:
	_step = clampi(_step + steps, 0, SHARPNESS.size() - 1)
	get_viewport().scaling_3d_scale = SHARPNESS[_step]


func store() -> void:
	var file := ConfigFile.new()
	file.set_value("video", "quality", quality)
	file.set_value("video", "fullscreen", fullscreen)
	file.set_value("controls", "sensitivity", look_sensitivity)
	file.set_value("controls", "invert_y", invert_y)
	file.set_value("controls", "camera_effects", camera_effects)
	file.set_value("world", "nights", nights)
	for bus: String in volume:
		file.set_value("audio", bus, volume[bus])
	file.save(path)
