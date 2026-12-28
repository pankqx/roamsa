extends Node
## Time and weather. The world runs on this clock whatever the player does.
##
## There are no evenings here. At four in the afternoon, still in full daylight, the clock goes straight to nine at night.
## With nights switched off in the settings it goes straight to the next morning instead.

const WEATHER := ["clear", "cloudy", "rain"]

const EVENING := 16.0  ## The first hour that does not exist.
const NIGHT := 21.0  ## The first hour after it.
const MORNING := 6.0
const NIGHTFALL_SECONDS := 7.0

var hour := 8.5:
	set(value):
		var jumped := absf(value - hour) > 0.3 and not _ticking
		hour = value
		if hour >= EVENING and hour < NIGHT:
			hour = EVENING - 0.01 if hour < 18.5 else NIGHT
		if not running or jumped:
			darkness = 1.0 if is_night() else 0.0
## 0 in daylight, 1 at night. Night falls in a few seconds, without a sunset.
var darkness := 0.0
var day := 1
var running := false
var weather := "clear"
## 0 dry to 1 raining hard. Follows the weather slowly.
var rain := 0.0
## 0 dry to 1 soaked. Streets stay wet for a while after rain.
var wetness := 0.0
var cloud_cover := 0.35

var _weather_left := 5.0
var _ticking := false


func _process(delta: float) -> void:
	if running:
		var minutes: float = Catalog.balance("world/real_minutes_per_day", 24.0)
		var step := delta * 24.0 / (minutes * 60.0)
		_ticking = true
		pass_hours(step * (Catalog.balance("world/night_speed", 2.0) if is_night() else 1.0))
		_ticking = false
		_weather_left -= step
		if _weather_left <= 0.0:
			_next_weather()
	darkness = move_toward(darkness, 1.0 if is_night() else 0.0, delta / NIGHTFALL_SECONDS)
	var goal_rain := 1.0 if weather == "rain" else 0.0
	var goal_cloud: float = {"clear": 0.30, "cloudy": 0.72, "rain": 1.0}[weather]
	rain = move_toward(rain, goal_rain, delta * 0.12)
	cloud_cover = move_toward(cloud_cover, goal_cloud, delta * 0.06)
	wetness = move_toward(wetness, 1.0 if rain > 0.3 else 0.0, delta * (0.08 if rain > 0.3 else 0.015))
	RenderingServer.global_shader_parameter_set("wetness", wetness)
	RenderingServer.global_shader_parameter_set("wind", lerpf(0.8, 1.9, rain))


## Move time forward, jumping over the evening.
func pass_hours(amount: float) -> void:
	var before := int(hour)
	var next := hour + amount
	if hour < EVENING and next >= EVENING:
		next = NIGHT + next - EVENING if Settings.nights else 24.0 + MORNING
	if next >= 24.0:
		next -= 24.0
		day += 1
	if not Settings.nights and next < MORNING:
		next = MORNING
	hour = next
	if int(hour) != before:
		Events.hour_passed.emit(int(hour))


## Called when nights are switched off, so that daylight comes back at once.
func skip_night() -> void:
	if is_night():
		if hour >= NIGHT:
			day += 1
		hour = MORNING


func is_night() -> bool:
	return hour < MORNING or hour >= NIGHT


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
