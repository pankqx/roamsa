class_name Radio
extends Node
## Three stations and silence. Plays only while driving.

const STATIONS := [["radio_marigold", "Marigold FM", "Brass, dhol and sunshine"], ["radio_neon", "Neon Tide", "Synths for the loop road"], ["radio_chai", "Chai & Chill", "Slow beats, no hurry"], ["", "Radio off", ""]]

var station := 0

var _driving := false


func _ready() -> void:
	Events.vehicle_entered.connect(func(_v: Node3D) -> void:
		_driving = true
		_tell())
	Events.vehicle_left.connect(func(_v: Node3D) -> void: _driving = false)


func playing() -> bool:
	return _driving and station < STATIONS.size() - 1


func _unhandled_input(event: InputEvent) -> void:
	if _driving and event.is_action_pressed("radio"):
		station = (station + 1) % STATIONS.size()
		Sfx.play("radio_click", -10.0)
		_tell()


func _tell() -> void:
	Events.station_changed.emit(STATIONS[station][1], STATIONS[station][2])


func _process(_delta: float) -> void:
	for i in STATIONS.size() - 1:
		Sfx.loop(STATIONS[i][0], 0.75 if _driving and i == station else 0.0, "Music")
