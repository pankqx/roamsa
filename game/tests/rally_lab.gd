class_name RallyLab
extends Node3D
## Runs many cars at once on copies of the same rally level, without pictures. The tests and the solver use it.
## A drive is a list of [pedal, seconds]. The last pedal is held until the end.

const LANE := 9.0

var _cars: Array[RallyCar] = []
var _tracks: Array[RallyTrack] = []
var _old_ticks := 60


func _enter_tree() -> void:
	_old_ticks = Engine.physics_ticks_per_second
	Engine.physics_ticks_per_second = Rally.TICKS


func _exit_tree() -> void:
	Engine.physics_ticks_per_second = _old_ticks
	PhysicsServer3D.area_set_param(get_viewport().find_world_3d().space, PhysicsServer3D.AREA_PARAM_GRAVITY, 9.8)


func _gravity(much: float) -> void:
	PhysicsServer3D.area_set_param(get_world_3d().space, PhysicsServer3D.AREA_PARAM_GRAVITY, Rally.GRAVITY * much)


## Returns one dictionary per drive: done, time, best (furthest x), at (when it got there), why.
func run(level: Dictionary, drives: Array, seconds := 45.0, trace := false) -> Array:
	_gravity(float(level.get("gravity", 1.0)))
	var results: Array = []
	for i in drives.size():
		var track := RallyTrack.create(level, false)
		track.position = Vector3(0, 0, 6000.0 + i * LANE)
		add_child(track)
		var car := RallyCar.create(Rally.vehicle(level), track.start(), false)
		car.position.z = track.position.z
		add_child(car)
		_tracks.append(track)
		_cars.append(car)
		var result := {"done": false, "time": 0.0, "best": -99.0, "at": 0.0, "why": "", "over": false, "path": []}
		car.broke.connect(func(why: String) -> void:
			result["over"] = true
			result["why"] = why)
		results.append(result)
	var goal: Array = level["finish"]
	var step := 1.0 / Rally.TICKS
	var now := 0.0
	var low := _tracks[0].floor_height() - 9.0
	while now < seconds:
		var busy := false
		for i in drives.size():
			var result: Dictionary = results[i]
			if result["over"]:
				continue
			busy = true
			_cars[i].throttle = pedal_at(drives[i], now)
			var at := _cars[i].place_now()
			if trace and int(now * Rally.TICKS) % 12 == 0:
				result["path"].append([snappedf(now, 0.1), snappedf(at.x, 0.1), snappedf(at.y, 0.1), snappedf(_cars[i].speed(), 0.1), roundi(rad_to_deg(_cars[i].pitch()))])
			if at.x > result["best"] + 0.05:
				result["best"] = at.x
				result["at"] = now
			if at.x > float(goal[0]) and at.y > float(goal[1]) - 1.0:
				result["over"] = true
				result["done"] = true
				result["time"] = now
			elif at.y < low:
				result["over"] = true
				result["why"] = "fell"
			elif now - float(result["at"]) > 9.0:
				result["over"] = true
				result["why"] = "stuck"
		if not busy:
			break
		await get_tree().physics_frame
		now += step
	for node: Node3D in _cars + _tracks:
		node.queue_free()
	_cars.clear()
	_tracks.clear()
	await get_tree().physics_frame
	return results


static func pedal_at(drive: Array, now: float) -> float:
	var left := now
	for part: Array in drive:
		left -= float(part[1])
		if left < 0.0:
			return float(part[0])
	return float(drive[drive.size() - 1][0])


## The same drive by a slightly clumsier foot.
static func shaky(drive: Array, much := 0.04) -> Array:
	return drive.map(func(part: Array) -> Array: return [part[0], maxf(0.02, float(part[1]) + randf_range(-much, much))])
