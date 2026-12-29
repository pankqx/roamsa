class_name Wilds
extends Node3D
## The rest of the planet, across the water from Central City: a snowy mountain with a pine forest and a waterfall,
## rice terraces with a village and wind turbines, a desert of mesas and dunes, a jungle round a sleeping volcano,
## and a glacier with icebergs in the cold north.
## Everything is made here while the game loads, in the world material, so it matches the city and costs few drawings.
## You cannot walk there yet. Seen over the curve of the planet, only the tall parts show from the street.

## Far things are drawn well below where their flat box says, because the world is round, so they must not be culled by that box.
const BEND_MARGIN := 700.0
const BEND_DROP := 300.0
const BEND_IN := 80.0

const LANDS := [
	# name, centre x, centre z, radius, height, seed. All lie to the south, where the beach and the pier look out to sea.
	["desert", -390.0, 240.0, 150.0, 110.0, 11],
	["peak", -210.0, 500.0, 170.0, 215.0, 3],
	["glacier", 40.0, 560.0, 110.0, 190.0, 23],
	["terraces", 270.0, 490.0, 120.0, 120.0, 7],
	["jungle", 460.0, 250.0, 150.0, 155.0, 19],
]

## Mesas of the desert, from its centre: x, z, radius, height as a share of the land's height.
const MESAS: Array[Vector4] = [Vector4(30, -10, 42, 1.0), Vector4(-40, 40, 30, 0.78), Vector4(55, 55, 24, 0.62), Vector4(-20, -60, 20, 0.86), Vector4(-70, -15, 16, 0.5)]

var lands := {}
var _blades: Array[Node3D] = []
var _smoke: MultiMeshInstance3D
var _berg_batch: MultiMeshInstance3D
var _bergs: Array = []
var _detail := 1.0
var _now := 0.0
var _noise := FastNoiseLite.new()


func _init(detail := 1.0) -> void:
	_detail = detail


func _ready() -> void:
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 0.012
	_noise.fractal_octaves = 4
	for land: Array in LANDS:
		var root := Node3D.new()
		root.name = String(land[0]).capitalize()
		add_child(root)
		lands[land[0]] = {"centre": Vector3(land[1], 0, land[2]), "radius": land[3], "height": land[4], "seed": land[5], "node": root}
		_build_land(land[0])
	_add_icebergs()
	for item: GeometryInstance3D in find_children("*", "GeometryInstance3D", true, false):
		item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if item is MultiMeshInstance3D and item.get_parent() == self or item == _smoke:
			item.extra_cull_margin = BEND_MARGIN  # they move, so their box would go stale
		else:
			item.custom_aabb = bent_box(item)


## A box that holds a far thing both where it really is and where the curve of the planet draws it:
## up to BEND_DROP lower, and up to BEND_IN closer to whoever is looking. Tighter than a margin all round,
## so the lands behind the camera are not drawn.
static func bent_box(item: GeometryInstance3D) -> AABB:
	var box := item.get_aabb()
	var scale := maxf(item.global_basis.get_scale().x, 0.001)
	box.position -= Vector3(BEND_IN, BEND_DROP, BEND_IN) / scale
	box.size += Vector3(BEND_IN * 2.0, BEND_DROP, BEND_IN * 2.0) / scale
	return box


## Height of the land above the sea at a flat point, or a negative number under water.
func height_at(name: String, p: Vector3) -> float:
	var land: Dictionary = lands[name]
	var c: Vector3 = land["centre"]
	var r: float = land["radius"]
	var top: float = land["height"]
	var seed_offset := float(land["seed"]) * 97.0
	var local := Vector2(p.x - c.x, p.z - c.z)
	var d := local.length() / r
	var n := _noise.get_noise_2d(p.x + seed_offset, p.z - seed_offset)
	var n2 := _noise.get_noise_2d(p.x * 3.1 + seed_offset, p.z * 3.1)
	var coast := 1.0 - smoothstep(0.62, 1.0, d + n * 0.18)
	var h := 0.0
	match name:
		"peak":
			# One great peak with ridges running down from it.
			var a := atan2(local.y, local.x)
			var ridge := absf(sin(a * 3.0 + n * 2.0)) * 0.22
			h = top * pow(clampf(1.0 - d * 1.05, 0.0, 1.0), 1.7) * (0.82 + ridge) + n2 * 6.0
		"terraces":
			# A green hill cut into steps.
			var hill := top * pow(clampf(1.0 - d * 1.1, 0.0, 1.0), 1.1) * (0.85 + n * 0.3)
			h = floorf(hill / 6.0) * 6.0 + smoothstep(0.0, 1.0, fposmod(hill, 6.0) / 6.0) * 1.2
		"desert":
			# Low dunes with a few flat-topped mesas standing out of them.
			var dunes := (sin(p.x * 0.05 + n * 3.0) * 0.5 + 0.5) * 7.0 + n2 * 3.0
			# Mesas are wide, with flat tops and steep sides, as wind and rain leave them.
			var mesa := 0.0
			for m: Vector4 in MESAS:
				var off := Vector2(local.x - m.x, local.y - m.y).length() / m.z + n * 0.22
				mesa = maxf(mesa, (1.0 - smoothstep(0.82, 1.0, off)) * m.w + (1.0 - smoothstep(1.0, 1.5, off)) * m.w * 0.18)
			h = 3.0 + dunes + top * mesa + n2 * 1.5
		"jungle":
			# A volcano: a steep cone with a crater, on a skirt of green hills.
			var cone := top * clampf(1.0 - d * 1.6, 0.0, 1.0)
			var crater := smoothstep(0.10, 0.03, d) * top * 0.28
			h = maxf(cone - crater, 18.0 * (1.0 - d) + n * 14.0) + n2 * 3.0
		"glacier":
			h = top * pow(clampf(1.0 - d, 0.0, 1.0), 0.8) * (0.7 + n * 0.4)
	return lerpf(-5.0, maxf(h, 0.6), coast)


func _build_land(name: String) -> void:
	var land: Dictionary = lands[name]
	var c: Vector3 = land["centre"]
	var r: float = land["radius"]
	var steps := int(roundf(lerpf(48.0, 84.0, _detail)))
	var cell := r * 2.0 / steps
	var grid: Array = []
	for j in steps + 1:
		var row := PackedVector3Array()
		for i in steps + 1:
			var p := c + Vector3(-r + i * cell, 0, -r + j * cell)
			p.y = height_at(name, p)
			row.append(p)
		grid.append(row)
	var s := Shapes.new()
	for j in steps:
		for i in steps:
			var a: Vector3 = grid[j][i]
			var b: Vector3 = grid[j][i + 1]
			var cc: Vector3 = grid[j + 1][i + 1]
			var d: Vector3 = grid[j + 1][i]
			if maxf(maxf(a.y, b.y), maxf(cc.y, d.y)) < -1.6:
				continue
			for t: Array in [[a, d, cc], [a, cc, b]]:
				var mid: Vector3 = (t[0] + t[1] + t[2]) / 3.0
				var n: Vector3 = ((t[1] as Vector3) - t[0]).cross((t[2] as Vector3) - t[0]).normalized() * -1.0
				var look := _ground_paint(name, mid, absf(n.y), land["height"])
				s.tri(t[0], t[1], t[2], look[0], look[1], look[2])
	var ground := MeshInstance3D.new()
	ground.name = "Ground"
	ground.mesh = s.commit()
	(land["node"] as Node3D).add_child(ground)
	_dress(name)


## The colour and the paint kind of a piece of ground, from what it is, how high and how steep.
func _ground_paint(name: String, p: Vector3, flatness: float, top: float) -> Array:
	var jitter := _noise.get_noise_2d(p.x * 5.0, p.z * 5.0) * 0.5 + 0.5
	var shade := lerpf(0.86, 1.0, jitter)
	var steep := flatness < 0.72
	if p.y < 1.4:
		return [Shapes.paint("#f0d79a" if name != "glacier" else "#dfe6e2", shade), Shapes.SAND, 0.0]
	match name:
		"peak":
			if p.y > top * 0.58 + jitter * 14.0:
				return [Shapes.paint("#f6f1e6" if flatness > 0.6 else "#d9e2e4", shade), Shapes.MATTE, 0.0]
			if steep or p.y > top * 0.45:
				return [Shapes.paint("#8f8790" if jitter > 0.5 else "#a39ba0", shade), Shapes.MATTE, 0.0]
			return [Shapes.paint("#6f8a4f" if jitter > 0.4 else "#5f7f48", shade), Shapes.GRASS, 0.0]
		"terraces":
			if steep:
				return [Shapes.paint("#9a7a55", shade), Shapes.MATTE, 0.0]
			# Flooded paddies shine like the sky. Ripening ones are straw.
			var field := fposmod(floorf(p.y / 6.0) * 1.7 + floorf(p.x / 14.0) * 0.37, 1.0)
			if field < 0.28:
				return [Shapes.paint("#8fc0bf", shade), Shapes.GLOSS, 0.0]
			if field < 0.42:
				return [Shapes.paint("#d9c56a", shade), Shapes.GRASS, 0.0]
			return [Shapes.paint("#8fb055" if jitter > 0.5 else "#7fa34c", shade), Shapes.GRASS, 0.0]
		"desert":
			if p.y > 16.0:
				# The mesas show their layers of rock.
				var band := int(floorf(p.y / 7.0)) % 3
				var rock: String = ["#db8a57", "#c96f48", "#e5a271"][band]
				return [Shapes.paint(rock, shade * (0.88 if steep else 1.0)), Shapes.MATTE, 0.0]
			return [Shapes.paint("#ebc98a" if jitter > 0.45 else "#e3bb78", shade), Shapes.SAND, 0.0]
		"jungle":
			if p.y > top * 0.62:
				return [Shapes.paint("#6e5a5a" if jitter > 0.5 else "#7d6862", shade), Shapes.MATTE, 0.0]
			if steep and p.y > 30.0:
				return [Shapes.paint("#7a6a55", shade), Shapes.MATTE, 0.0]
			return [Shapes.paint("#3f7a4a" if jitter > 0.5 else "#4f8a50", shade), Shapes.GRASS, 0.0]
		"glacier":
			if steep:
				return [Shapes.paint("#a9cbd3", shade), Shapes.GLOSS, 0.0]
			return [Shapes.paint("#f2f4ee" if jitter > 0.3 else "#e1ecec", shade), Shapes.MATTE, 0.0]
	return [Shapes.paint("#788a4d", shade), Shapes.GRASS, 0.0]


## Scatter `count` copies of a plant where `fits(height, flatness)` says yes.
func _plant(name: String, mesh_name: String, count: int, fits: Callable, size_range := Vector2(0.8, 1.3)) -> void:
	var land: Dictionary = lands[name]
	var c: Vector3 = land["centre"]
	var r: float = land["radius"]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(name + mesh_name)
	var places: Array = []
	var tries := 0
	count = int(count * _detail)
	while places.size() < count and tries < count * 12:
		tries += 1
		var a := rng.randf() * TAU
		var d := sqrt(rng.randf()) * r
		var p := c + Vector3(cos(a) * d, 0, sin(a) * d)
		p.y = height_at(name, p)
		var slope := (Vector2(height_at(name, p + Vector3(1.5, 0, 0)) - p.y, height_at(name, p + Vector3(0, 0, 1.5)) - p.y) / 1.5).length()
		if not fits.call(p.y, slope):
			continue
		var size := rng.randf_range(size_range.x, size_range.y)
		places.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * size), p - Vector3(0, 0.3, 0)))
	if places.is_empty():
		return
	var node := Shapes.batch(Flora.get_mesh(mesh_name), places)
	node.name = mesh_name.capitalize()
	(land["node"] as Node3D).add_child(node)


func _put(name: String, mesh: Mesh, at: Vector3, yaw := 0.0, size := 1.0) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.mesh = mesh
	at.y = height_at(name, at) if at.y == 0.0 else at.y
	item.transform = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * size), at)
	(lands[name]["node"] as Node3D).add_child(item)
	return item


## Towards the city from a land, at `fraction` of its radius.
func _facing_city(name: String, fraction: float, turn := 0.0) -> Vector3:
	var c: Vector3 = lands[name]["centre"]
	var way := (-c).normalized().rotated(Vector3.UP, turn)
	return c + way * lands[name]["radius"] * fraction


func _dress(name: String) -> void:
	var top: float = lands[name]["height"]
	match name:
		"peak":
			_plant(name, "pine", 900, func(h: float, slope: float) -> bool: return h > 3.0 and h < top * 0.42 and slope < 0.9)
			_plant(name, "snow_pine", 260, func(h: float, slope: float) -> bool: return h >= top * 0.40 and h < top * 0.55 and slope < 0.8)
			_plant(name, "rock", 120, func(h: float, slope: float) -> bool: return h > 1.0 and slope > 0.5, Vector2(0.8, 2.6))
			_add_waterfall(name)
			_put(name, Flora.get_mesh("lighthouse"), _facing_city(name, 0.74, 0.35))
		"terraces":
			_plant(name, "palm", 140, func(h: float, slope: float) -> bool: return h > 1.0 and h < 9.0 and slope < 0.6)
			_plant(name, "broadleaf", 120, func(h: float, slope: float) -> bool: return h > 6.0 and slope > 0.25)
			var village := _facing_city(name, 0.62)
			var rng := RandomNumberGenerator.new()
			rng.seed = 41
			var houses: Array = []
			for i in 14:
				var at := village + Vector3(rng.randf_range(-30, 30), 0, rng.randf_range(-24, 24))
				at.y = height_at(name, at)
				if at.y > 1.5 and at.y < 14.0:
					houses.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.9, 1.2)), at))
			_add_batch(name, "hut", houses)
			_put(name, Flora.get_mesh("shrine"), lands[name]["centre"] + Vector3(0, top * 0.92, 0), 0.4, 1.4)
			for i in 4:
				var at := _facing_city(name, 0.36, -1.2 + i * 0.5)
				var tower := _put(name, Flora.get_mesh("turbine_tower"), at, 0.0)
				var blades := MeshInstance3D.new()
				blades.mesh = Flora.get_mesh("turbine_blades")
				blades.position = Vector3(0, 34.6, 2.4)
				blades.rotation.z = i * 0.7
				tower.add_child(blades)
				tower.look_at(tower.global_position + (Vector3(0, 0, 0) - tower.global_position) * Vector3(1, 0, 1), Vector3.UP, true)
				_blades.append(blades)
		"desert":
			_plant(name, "cactus", 160, func(h: float, slope: float) -> bool: return h > 2.0 and h < 14.0 and slope < 0.5, Vector2(0.7, 1.4))
			_plant(name, "rock", 90, func(h: float, slope: float) -> bool: return h > 2.0 and slope > 0.4, Vector2(1.0, 3.0))
			# An oasis on the side that faces the city.
			var oasis := _facing_city(name, 0.55, 0.3)
			var pool := MeshInstance3D.new()
			var disc := CylinderMesh.new()
			disc.top_radius = 16.0
			disc.bottom_radius = 16.0
			disc.height = 0.05
			disc.radial_segments = 28
			pool.mesh = disc
			var water := ShaderMaterial.new()
			water.shader = preload("res://world/shaders/water.gdshader")
			water.set_shader_parameter("wave_height", 0.02)
			water.set_shader_parameter("foam_width", 0.2)
			water.set_shader_parameter("deep", Color("#2aa7b8"))
			pool.material_override = water
			pool.position = oasis + Vector3(0, height_at(name, oasis) + 0.25, 0)
			(lands[name]["node"] as Node3D).add_child(pool)
			var rng := RandomNumberGenerator.new()
			rng.seed = 77
			var palms: Array = []
			for i in 16:
				var a := rng.randf() * TAU
				var at := oasis + Vector3(cos(a), 0, sin(a)) * rng.randf_range(18, 30)
				at.y = height_at(name, at)
				palms.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.9, 1.3)), at))
			_add_batch(name, "date_palm", palms)
		"jungle":
			_plant(name, "jungle_tree", 700, func(h: float, slope: float) -> bool: return h > 2.0 and h < top * 0.55 and slope < 1.1, Vector2(0.9, 1.5))
			_plant(name, "palm", 90, func(h: float, slope: float) -> bool: return h > 0.8 and h < 5.0 and slope < 0.5)
			_plant(name, "bush", 260, func(h: float, slope: float) -> bool: return h > 2.0 and h < top * 0.5, Vector2(1.0, 2.2))
			_add_smoke(name)
		"glacier":
			_plant(name, "rock", 40, func(h: float, slope: float) -> bool: return h > 1.0 and slope > 0.6, Vector2(1.0, 2.0))


## A waterfall that leaps from a shelf on the mountain into a pool, then runs to the sea.
func _add_waterfall(name: String) -> void:
	var c: Vector3 = lands[name]["centre"]
	var way := (-c).normalized().rotated(Vector3.UP, -0.25)
	var side := way.cross(Vector3.UP).normalized()
	var points: Array[Vector3] = []
	var steps := 40
	for i in steps + 1:
		var f := lerpf(0.30, 0.84, float(i) / steps)
		var p: Vector3 = c + way * float(lands[name]["radius"]) * f
		p.y = maxf(height_at(name, p), -0.8) + 0.6
		points.append(p)
	var falls := ArrayMesh.new()
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in steps:
		var a := points[i]
		var b := points[i + 1]
		var width := lerpf(3.0, 9.0, float(i) / steps)
		for corner: Array in [[a, -1.0, i], [b, -1.0, i + 1], [b, 1.0, i + 1], [a, -1.0, i], [b, 1.0, i + 1], [a, 1.0, i]]:
			var at: Vector3 = corner[0]
			tool.set_uv(Vector2((corner[1] + 1.0) * 0.5, float(corner[2]) / steps))
			tool.set_normal(Vector3.UP)
			tool.add_vertex(at + side * corner[1] * width)
	tool.commit(falls)
	var node := MeshInstance3D.new()
	node.name = "Waterfall"
	node.mesh = falls
	var material := ShaderMaterial.new()
	material.shader = preload("res://world/shaders/falls.gdshader")
	node.material_override = material
	(lands[name]["node"] as Node3D).add_child(node)


## Soft puffs that rise from the crater and fade, one after another. The volcano sleeps: it only breathes.
func _add_smoke(name: String) -> void:
	var s := Shapes.new()
	s.ball(Vector3.ZERO, Vector3(1, 0.8, 1), Shapes.paint("#ece6dc"), Shapes.MATTE, 0.0, 9, 6)
	var places: Array = []
	for i in 9:
		places.append(Transform3D.IDENTITY)
	_smoke = Shapes.batch(s.commit(), places)
	_smoke.name = "Smoke"
	(lands[name]["node"] as Node3D).add_child(_smoke)


func _add_icebergs() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var c: Vector3 = lands["glacier"]["centre"]
	var places: Array = []
	for i in 12:
		var a := rng.randf() * TAU
		var at := c + Vector3(cos(a), 0, sin(a)) * rng.randf_range(150, 300)
		if at.z < 330.0:
			continue
		var size := rng.randf_range(0.6, 1.8)
		_bergs.append([at, rng.randf() * TAU, Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * size)])
		places.append(Transform3D(_bergs[-1][2], at))
	_berg_batch = Shapes.batch(Flora.get_mesh("iceberg"), places)
	_berg_batch.name = "Icebergs"
	add_child(_berg_batch)


func _add_batch(name: String, mesh_name: String, places: Array) -> void:
	if places.is_empty():
		return
	var node := Shapes.batch(Flora.get_mesh(mesh_name), places)
	node.name = mesh_name.capitalize()
	(lands[name]["node"] as Node3D).add_child(node)


func _process(delta: float) -> void:
	_now += delta
	for blade in _blades:
		blade.rotation.z += delta * (0.6 + lerpf(0.8, 1.9, GameClock.rain) * 0.6)
	if _smoke:
		var crater: Vector3 = lands["jungle"]["centre"] + Vector3(0, lands["jungle"]["height"] * 0.78, 0)
		var wind := lerpf(0.8, 1.9, GameClock.rain)
		for i in 9:
			var age := fposmod(_now * 0.045 + float(i) / 9.0, 1.0)
			var drift: Vector3 = Vector3(sin(i * 1.7) * 6.0, 0, cos(i * 2.3) * 6.0) + Vector3(24.0, 0, 10.0) * age * (0.6 + wind)
			var size := lerpf(8.0, 30.0, age) * sin(minf(age * 6.0, PI * 0.5)) * (1.0 - smoothstep(0.75, 1.0, age)) + 0.001
			_smoke.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * size), crater + drift + Vector3(0, age * 70.0, 0)))
	for i in _bergs.size():
		var at: Vector3 = _bergs[i][0]
		var phase: float = _bergs[i][1]
		_berg_batch.multimesh.set_instance_transform(i, Transform3D(_bergs[i][2], at + Vector3(sin(_now * 0.01 + phase) * 8.0, -1.5 + sin(_now * 0.4 + phase) * 0.25, cos(_now * 0.012 + phase) * 8.0)))
