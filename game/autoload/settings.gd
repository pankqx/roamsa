extends Node
## Player options. Kept apart from the save so they survive a new game.

var path := "user://settings.cfg"
const PROFILES: Array[String] = ["low", "medium", "high", "ultra"]

var quality := "medium"
var look_sensitivity := 1.0
var invert_y := false
var camera_effects := true
var fullscreen := false
var nights := true
var volume := {"Master": 0.9, "Music": 0.55, "Ambience": 0.8, "Effects": 0.9}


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
	view.scaling_3d_scale = {"low": 0.75, "medium": 1.0, "high": 1.0, "ultra": 1.0}[quality]
	view.mesh_lod_threshold = {"low": 5.0, "medium": 2.0, "high": 1.0, "ultra": 0.6}[quality]
	if DisplayServer.get_name() != "headless" and not OS.has_feature("web"):
		var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
		if fullscreen != (DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN):
			DisplayServer.window_set_mode(mode)
	Events.quality_changed.emit(quality)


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
