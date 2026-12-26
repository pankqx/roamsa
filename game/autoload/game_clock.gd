extends Node
## Time and weather. The world runs on this clock whatever the player does.

const WEATHER := ["clear", "cloudy", "rain"]

var hour := 8.5
var day := 1
var running := false
var weather := "clear"
## 0 dry to 1 raining hard. Follows the weather slowly.
var rain := 0.0
## 0 dry to 1 soaked. Streets stay wet for a while after rain.
var wetness := 0.0
var cloud_cover := 0.35

var _weather_left := 5.0


func _process(delta: float) -> void:
	if running:
		var minutes: float = Catalog.balance("world/real_minutes_per_day", 24.0)
		var before := int(hour)
		hour += delta * 24.0 / (minutes * 60.0)
		if hour >= 24.0:
			hour -= 24.0
			day += 1
		if int(hour) != before:
			Events.hour_passed.emit(int(hour))
		_weather_left -= delta * 24.0 / (minutes * 60.0)
		if _weather_left <= 0.0:
			_next_weather()
	var goal_rain := 1.0 if weather == "rain" else 0.0
	var goal_cloud: float = {"clear": 0.30, "cloudy": 0.72, "rain": 1.0}[weather]
	rain = move_toward(rain, goal_rain, delta * 0.12)
	cloud_cover = move_toward(cloud_cover, goal_cloud, delta * 0.06)
	wetness = move_toward(wetness, 1.0 if rain > 0.3 else 0.0, delta * (0.08 if rain > 0.3 else 0.015))
	RenderingServer.global_shader_parameter_set("wetness", wetness)
	RenderingServer.global_shader_parameter_set("wind", lerpf(0.8, 1.9, rain))


func is_night() -> bool:
	return hour < 6.0 or hour > 18.6


func time_text() -> String:
	return "%02d:%02d" % [int(hour), int(fposmod(hour, 1.0) * 60.0)]


func set_weather(state: String, instantly := false) -> void:
	if state not in WEATHER:
		return
	weather = state
	_weather_left = randf_range(3.0, 7.0)
	if instantly:
		rain = 1.0 if state == "rain" else 0.0
		wetness = rain
		cloud_cover = {"clear": 0.30, "cloudy": 0.72, "rain": 1.0}[state]
	Events.weather_changed.emit(state)


func _next_weather() -> void:
	var roll := randf()
	if weather == "clear":
		set_weather("cloudy" if roll < 0.55 else "clear")
	elif weather == "cloudy":
		set_weather("rain" if roll < 0.45 else "clear")
	else:
		set_weather("cloudy" if roll < 0.6 else "clear")


func to_save() -> Dictionary:
	return {"hour": hour, "day": day, "weather": weather, "wetness": wetness}


func from_save(data: Dictionary) -> void:
	hour = clampf(SaveSystem.number(data, "hour", 8.5), 0.0, 23.999)
	day = maxi(1, int(SaveSystem.number(data, "day", 1)))
	var saved := str(data.get("weather", "clear"))
	set_weather(saved if saved in WEATHER else "clear", true)
	wetness = clampf(SaveSystem.number(data, "wetness", 0.0), 0.0, 1.0)
