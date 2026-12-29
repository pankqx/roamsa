class_name Wildlife
extends Node3D
## Everything alive that is not a person: cows that graze in the park and wander the beach, goats in the garden, street dogs that
## trot the pavements (and sometimes follow you), butterflies over the flowers, gulls over the pier, dolphins that leap off it,
## a whale out at sea, eagles over the snowy peak, parrots over the jungle, hot air balloons and aeroplanes.
## Every kind is one MultiMesh, and the world shader moves the legs and wings, so a whole herd costs one drawing.

## Pens on the ground, as [centre, radius, how many, what].
const PENS := [
	[Vector3(-38, 0.2, 44), 13.0, 3, "cow"],
	[Vector3(-30, 0.2, 120), 16.0, 2, "cow"],
	[Vector3(40, 0.2, 122), 14.0, 2, "cow"],
	[Vector3(-41, 0.2, -40), 7.0, 4, "goat"],
]
const DOGS := 5
const FOLLOW_FOR := 25.0

var player: Node3D

var _now := 0.0
var _kinds := {}          # name -> MultiMeshInstance3D
var _walkers: Array = []  # ground animals: Walker
var _flocks: Array = []   # [name, centre, radius, height, count, speed, seed]
var _dolphins: Array = []
var _splashes: Array[MeshInstance3D] = []
var _whale: Node3D
var _fluke: Node3D
var _spout: Array[MeshInstance3D] = []
var _balloons: Array = []
var _planes: Array = []
var _roads := AStar3D.new()
var _nodes: Array[Vector3] = []
var _rng := RandomNumberGenerator.new()


class Walker:
	var kind := ""
	var at := Vector3.ZERO
	var yaw := 0.0
	var goal := Vector3.ZERO
	var path: PackedVector3Array = []
	var pace := 0.0
	var top := 1.0
	var step := 0.0
	var wait := 0.0
	var home := Vector3.ZERO
	var roam := 10.0
	var following := 0.0


func _ready() -> void:
	_rng.seed = 2026
	for i in Catalog.nodes.size():
		var p: Array = Catalog.nodes[i]
		_nodes.append(Vector3(p[0], p[1], p[2]))
		_roads.add_point(i, _nodes[i])
	for link: Array in Catalog.links:
		_roads.connect_points(int(link[0]), int(link[1]))
	var counts := {"cow": 0, "goat": 0, "dog": DOGS}
	for pen: Array in PENS:
		for i in int(pen[2]):
			var w := Walker.new()
			w.kind = pen[3]
			w.home = pen[0]
			w.roam = pen[1]
			w.at = w.home + Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1)) * w.roam * 0.6
			w.goal = w.at
			w.yaw = _rng.randf() * TAU
			w.top = 0.9 if w.kind == "cow" else 1.3
			w.wait = _rng.randf_range(0, 6)
			_walkers.append(w)
			counts[w.kind] += 1
	for i in DOGS:
		var w := Walker.new()
		w.kind = "dog"
		w.at = _nodes[_rng.randi() % _nodes.size()]
		w.goal = w.at
		w.top = 2.6
		w.wait = _rng.randf_range(0, 4)
		_walkers.append(w)
	for kind: String in counts:
		_kinds[kind] = _make_kind(kind, counts[kind])
	# Flocks: [kind, centre, radius, height, count, speed, seed]
	_flocks = [
		["gull", Vector3(0, 0, 150), 38.0, 16.0, 9, 0.22, 1.0],
		["gull", Vector3(-60, 0, 130), 26.0, 11.0, 5, 0.27, 2.0],
		["butterfly", Vector3(-38, 0, 40), 12.0, 1.2, 14, 0.5, 3.0],
		["butterfly", Vector3(-24, 0, 60), 7.0, 1.0, 8, 0.6, 4.0],
		["eagle", Vector3(-210, 0, 500), 60.0, 175.0, 2, 0.05, 5.0],
		["parrot", Vector3(460, 0, 250), 55.0, 95.0, 14, 0.12, 6.0],
	]
	var per_kind := {}
	for flock: Array in _flocks:
		per_kind[flock[0]] = int(per_kind.get(flock[0], 0)) + int(flock[4])
	for kind: String in per_kind:
		_kinds[kind] = _make_kind(kind, per_kind[kind])
	_make_sea_life()
	_make_sky_traffic()


func _make_kind(kind: String, count: int) -> MultiMeshInstance3D:
	var node := Shapes.batch(Fauna.get_mesh(kind), [], true)
	node.multimesh.instance_count = count
	for i in count:
		node.multimesh.set_instance_color(i, Color.WHITE)
	node.name = kind.capitalize()
	node.extra_cull_margin = 400.0 if kind in ["eagle", "parrot"] else 40.0
	if kind in ["butterfly", "gull", "parrot", "eagle"]:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node


func _make_sea_life() -> void:
	for i in 4:
		var dolphin := MeshInstance3D.new()
		dolphin.mesh = Fauna.get_mesh("dolphin")
		dolphin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		dolphin.extra_cull_margin = 40.0
		add_child(dolphin)
		_dolphins.append([dolphin, i * 1.9 + _rng.randf() * 0.6])
	for i in 6:
		var splash := MeshInstance3D.new()
		splash.mesh = Fauna.get_mesh("puff")
		splash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		splash.visible = false
		add_child(splash)
		_splashes.append(splash)
	_whale = Node3D.new()
	add_child(_whale)
	var back := MeshInstance3D.new()
	back.mesh = Fauna.get_mesh("whale")
	_whale.add_child(back)
	_fluke = MeshInstance3D.new()
	(_fluke as MeshInstance3D).mesh = Fauna.get_mesh("fluke")
	_fluke.position = Vector3(0, 0, -7.0)
	_whale.add_child(_fluke)
	for i in 5:
		var puff := MeshInstance3D.new()
		puff.mesh = Fauna.get_mesh("puff")
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(puff)
		_spout.append(puff)
	for item: GeometryInstance3D in [back, _fluke]:
		item.extra_cull_margin = 80.0
		item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _make_sky_traffic() -> void:
	for i in 3:
		var balloon := MeshInstance3D.new()
		balloon.mesh = Fauna.get_mesh("balloon")
		balloon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		balloon.extra_cull_margin = 200.0
		add_child(balloon)
		_balloons.append([balloon, _rng.randf() * TAU, _rng.randf_range(230, 330), _rng.randf_range(70, 130)])
	for i in 2:
		var plane := MeshInstance3D.new()
		plane.mesh = Fauna.get_mesh("plane")
		var trail := MeshInstance3D.new()
		trail.mesh = Fauna.get_mesh("contrail")
		plane.add_child(trail)
		for item: GeometryInstance3D in [plane, trail]:
			item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			item.extra_cull_margin = 900.0
		add_child(plane)
		_planes.append([plane, _rng.randf() * TAU, i * 70.0])


func _focus() -> Vector3:
	if player:
		return player.global_position
	var camera := get_viewport().get_camera_3d()
	return camera.global_position if camera else Vector3.ZERO


func _physics_process(delta: float) -> void:
	var focus := _focus()
	var space := get_world_3d().direct_space_state
	var night := GameClock.darkness
	for w: Walker in _walkers:
		_walk(w, delta, focus, space, night)
	var counters := {}
	for w: Walker in _walkers:
		var index: int = counters.get(w.kind, 0)
		counters[w.kind] = index + 1
		var many := (_kinds[w.kind] as MultiMeshInstance3D).multimesh
		many.set_instance_transform(index, Transform3D(Basis(Vector3.UP, w.yaw), w.at))
		many.set_instance_custom_data(index, Color(fposmod(w.step, 1.0), w.pace / w.top * 1.4, 0, 0))


func _walk(w: Walker, delta: float, focus: Vector3, space: PhysicsDirectSpaceState3D, night: float) -> void:
	var far := w.at.distance_to(focus) > 140.0
	if w.wait > 0.0:
		w.wait -= delta
		w.pace = move_toward(w.pace, 0.0, delta * 2.0)
	else:
		var to := w.goal - w.at
		to.y = 0.0
		if to.length() < 0.4:
			if not w.path.is_empty():
				w.goal = w.path[0]
				w.path.remove_at(0)
			else:
				_new_goal(w, focus, night)
		else:
			var want := atan2(to.x, to.z)
			w.yaw = lerp_angle(w.yaw, want, minf(1.0, delta * 3.0))
			var aligned := clampf(cos(angle_difference(w.yaw, want)), 0.0, 1.0)
			var top := w.top * (1.6 if w.following > 0.0 else 1.0)
			w.pace = move_toward(w.pace, top * aligned, delta * 2.0)
			w.at += Vector3(sin(w.yaw), 0, cos(w.yaw)) * w.pace * delta
	w.following = maxf(w.following - delta, 0.0)
	# A friendly dog sometimes decides to come along with you.
	if w.kind == "dog" and player and w.following <= 0.0 and w.wait <= 0.0 and w.at.distance_to(focus) < 5.0 and _rng.randf() < delta * 0.15:
		w.following = FOLLOW_FOR
	if w.following > 0.0 and w.at.distance_to(focus) > 2.2:
		w.path = []
		w.goal = focus - (focus - w.at).normalized() * 1.6
		w.wait = 0.0
	w.step += delta * w.pace * (1.6 if w.kind == "dog" else 0.9)
	if not far and Engine.get_physics_frames() % 4 == 0:
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(w.at + Vector3(0, 1.5, 0), w.at + Vector3(0, -3.0, 0), 1))
		if hit:
			w.at.y = lerpf(w.at.y, (hit["position"] as Vector3).y, 0.6)


func _new_goal(w: Walker, focus: Vector3, night: float) -> void:
	if w.kind == "dog":
		var from := _roads.get_closest_point(w.at)
		var to: int = _roads.get_closest_point(focus + Vector3(_rng.randf_range(-40, 40), 0, _rng.randf_range(-40, 40))) if _rng.randf() < 0.5 else _rng.randi() % _nodes.size()
		w.path = _roads.get_point_path(from, to)
		if w.path.size() > 8:
			w.path = w.path.slice(0, 8)
		w.goal = w.path[0] if not w.path.is_empty() else w.at
		w.wait = _rng.randf_range(0.5, 4.0) + night * 10.0
		return
	# Grazers take a few steps, then put their heads down for a while. At night they mostly stand still.
	var a := _rng.randf() * TAU
	var next := w.at + Vector3(cos(a), 0, sin(a)) * _rng.randf_range(2.0, 6.0)
	if next.distance_to(w.home) > w.roam:
		next = w.home + (next - w.home).normalized() * w.roam * 0.6
	w.goal = next
	w.wait = _rng.randf_range(3.0, 12.0) + night * 30.0


func _process(delta: float) -> void:
	_now += delta
	var focus := _focus()
	var night := GameClock.darkness
	_fly(delta, focus, night)
	_sea(focus)
	_sky()


func _fly(_delta: float, focus: Vector3, night: float) -> void:
	var counters := {}
	for flock: Array in _flocks:
		var kind: String = flock[0]
		var centre: Vector3 = flock[1]
		var radius: float = flock[2]
		var height: float = flock[3]
		var speed: float = flock[5]
		var seed_value: float = flock[6]
		var node: MultiMeshInstance3D = _kinds[kind]
		var asleep := kind == "butterfly" and night > 0.5
		for i in int(flock[4]):
			var index: int = counters.get(kind, 0)
			counters[kind] = index + 1
			if asleep:
				node.multimesh.set_instance_transform(index, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), centre))
				continue
			var t := _now * speed + i * 1.37 + seed_value * 10.0
			var at: Vector3
			var ahead: Vector3
			var flap := 1.0
			var beat := 0.0
			if kind == "butterfly":
				# Wandering zigzags from flower to flower.
				at = centre + Vector3(sin(t * 1.3 + i) * radius * 0.6 + sin(t * 3.1) * 1.2, height + sin(t * 2.3 + i) * 0.5 + 0.3, cos(t * 1.1 + i * 2.0) * radius * 0.6 + cos(t * 2.7) * 1.2)
				ahead = Vector3(cos(t * 1.3 + i), 0, -sin(t * 1.1 + i * 2.0))
				beat = _now * 9.0 + i * 0.3
			else:
				# Long lazy circles. Gulls and eagles glide, beating their wings now and then.
				var r := radius * (0.6 + 0.4 * sin(i * 2.1 + seed_value))
				var lift := height + sin(t * 0.7 + i) * height * 0.08 + i * 0.6
				at = centre + Vector3(cos(t + i * 0.7) * r, lift, sin(t + i * 0.7) * r)
				ahead = Vector3(-sin(t + i * 0.7), 0, cos(t + i * 0.7))
				var rate := {"gull": 2.2, "eagle": 0.9, "parrot": 4.5}[kind] as float
				beat = _now * rate + i * 0.37
				flap = 1.0 if kind == "parrot" else smoothstep(0.2, 0.6, sin(_now * 0.4 + i * 1.9))
			var size := {"butterfly": 1.4, "gull": 1.5, "eagle": 2.2, "parrot": 1.4}[kind] as float
			var basis := Basis.looking_at(ahead.normalized(), Vector3.UP, true).scaled(Vector3.ONE * size)
			node.multimesh.set_instance_transform(index, Transform3D(basis, at))
			node.multimesh.set_instance_custom_data(index, Color(fposmod(beat, 1.0), 0, flap, 0))


## Dolphins leap in turns off the end of the pier. The whale comes up to breathe now and then.
func _sea(focus: Vector3) -> void:
	var pod := Vector3(18, 0, 215)
	var splash_at := 0
	for i in _dolphins.size():
		var dolphin: MeshInstance3D = _dolphins[i][0]
		var offset: float = _dolphins[i][1]
		var cycle := fposmod(_now + offset * 3.0, 9.0)
		var lane := pod + Vector3(i * 4.0 - 6.0, 0, sin(i * 1.3) * 5.0)
		var run := Vector3(1, 0, 0.25).normalized()
		var leap := 1.7
		var t := cycle / leap
		var along := lane + run * (cycle * 6.0 - 20.0)
		if t < 1.0:
			var y := -1.0 + 4.2 * t * (1.0 - t) * 1.6
			var climb := 4.2 * 1.6 * (1.0 - 2.0 * t)
			dolphin.visible = true
			var forward := (run * 6.0 / leap * leap + Vector3(0, climb, 0)).normalized()
			dolphin.transform = Transform3D(Basis.looking_at(forward, Vector3.UP, true), along + Vector3(0, y, 0))
			if (t < 0.12 or t > 0.88) and splash_at < _splashes.size():
				var splash := _splashes[splash_at]
				splash_at += 1
				splash.visible = true
				var grow := 0.6 + (0.12 - minf(t, 1.0 - t)) * 10.0
				splash.transform = Transform3D(Basis.from_scale(Vector3(grow, grow * 0.6, grow)), along + Vector3(0, -0.6, 0))
		else:
			dolphin.visible = false
	for i in range(splash_at, _splashes.size()):
		_splashes[i].visible = false
	# The whale: under for a while, then a long slow roll at the surface with a spout, and the tail as it dives.
	var cycle := fposmod(_now, 46.0)
	var place := Vector3(-120, 0, 300) + Vector3(cycle * 1.2, 0, 0)
	var up := smoothstep(0.0, 4.0, cycle) * (1.0 - smoothstep(14.0, 18.0, cycle))
	_whale.visible = cycle < 22.0
	_whale.transform = Transform3D(Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.RIGHT, -0.06 * up), place + Vector3(0, lerpf(-5.0, -0.4, up), 0))
	_fluke.rotation.x = -smoothstep(15.0, 20.0, cycle) * 1.2
	_fluke.position.y = smoothstep(15.0, 19.0, cycle) * 2.0 - 1.0
	for i in _spout.size():
		var age := fposmod(cycle - 5.0 - i * 0.18, 46.0)
		var showing := age < 3.0 and cycle > 5.0 and cycle < 12.0
		_spout[i].visible = showing
		if showing:
			var size := lerpf(0.6, 2.4, age / 3.0) * (1.0 - smoothstep(2.0, 3.0, age))
			_spout[i].transform = Transform3D(Basis.from_scale(Vector3.ONE * size), place + Vector3(2.0, 1.0 + age * 3.5 + i * 0.6, 0))


func _sky() -> void:
	for entry: Array in _balloons:
		var balloon: MeshInstance3D = entry[0]
		var a: float = entry[1] + _now * 0.004
		var r: float = entry[2]
		balloon.position = Vector3(cos(a) * r, entry[3] + sin(_now * 0.05 + a) * 6.0, sin(a) * r * 0.8 + 120.0)
		balloon.rotation.y = _now * 0.02 + a
	for entry: Array in _planes:
		var plane: MeshInstance3D = entry[0]
		var heading: float = entry[1]
		var t: float = fposmod(_now + float(entry[2]), 140.0)
		if t < 0.05:
			entry[1] = _rng.randf() * TAU
		var way := Vector3(sin(heading), 0, cos(heading))
		var side := way.cross(Vector3.UP)
		plane.position = Vector3(0, 480, 150) + side * (sin(heading * 3.0) * 400.0) + way * lerpf(-1800.0, 1800.0, t / 140.0)
		plane.basis = Basis.looking_at(way, Vector3.UP, true)
