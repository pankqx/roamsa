class_name City
extends Node3D
## Puts Central City together from game/data/central_city.json.
## Buildings are instanced. Repeated props become MultiMesh batches, one per 64 m tile, so they cull well and draw fast.

const MODELS := "res://assets/models/%s.glb"
const TILE := 64.0
const LAMP_LIGHTS := 6

var _lamps: PackedVector3Array = []
var _lamp_lights: Array[OmniLight3D] = []
var _bendable: Array[GeometryInstance3D] = []
var _orbiting: Array = []  # [object, middle, top, half its width, whether it shows at all], while the menu looks at the planet
var _swaps: Array = []  # [full model, light model, half its size]
var _sunwheel: Node3D
var _ferris: Node3D
var _cabins: Array[Node3D] = []
var _train: Array[Node3D] = []
var _rail := Curve3D.new()
var _rail_length := 0.0
var _train_at := 0.0
var _boats: Array = []
var _kites: Array[Node3D] = []
var _now := 0.0
## The rest of the planet, across the water.
var wilds: Wilds


func _ready() -> void:
	var data := Catalog.city
	for ground in ["island", "streets"]:
		_place(ground, Transform3D.IDENTITY)
	for entry: Array in data["buildings"]:
		_place(entry[0], Transform3D(Basis(Vector3.UP, deg_to_rad(entry[3])), Vector3(entry[1], 0.14, entry[2])))
	for entry: Array in data["landmarks"]:
		_place(entry[0], Transform3D(Basis(Vector3.UP, deg_to_rad(entry[4])).scaled(Vector3.ONE * float(entry[5])), Vector3(entry[1], entry[2], entry[3])))
	for model: String in data["props"]:
		_scatter(model, data["props"][model])
	_add_sea()
	_add_lamp_glow(data["lamps"])
	_add_moving_landmarks(data)
	_add_interior_lights()
	wilds = Wilds.new(0.6 if Settings.quality == "low" else 1.0)
	wilds.name = "Wilds"
	add_child(wilds)
	set_detail("medium")


static func scene(model: String) -> Node3D:
	return (load(MODELS % model) as PackedScene).instantiate() as Node3D


## The first mesh in a model file.
static func mesh(model: String) -> Mesh:
	var root := scene(model)
	var found: MeshInstance3D = root.find_children("*", "MeshInstance3D", true, false)[0]
	var result := found.mesh
	root.free()
	return result


## How far outside its real box an object may be drawn. The menu's tiny planet moves things a long way.
func set_bend_margin(margin: float) -> void:
	for item in _bendable:
		item.extra_cull_margin = margin


## The menu looks at the whole planet from outside. Then every object gets a box where it is really drawn, bent round the globe,
## so that it can be drawn in as little detail as its distance allows.
func set_orbit(on: bool) -> void:
	_orbiting.clear()
	# The far lands lie on the far side of the menu's tiny planet, where nobody can see them.
	if wilds:
		wilds.visible = not on
	for item in _bendable:
		item.custom_aabb = AABB()
		if not on:
			item.visible = true
	if not on:
		return
	var movers: Array[Node] = [_sunwheel, _ferris]
	movers.append_array(_cabins)
	movers.append_array(_train)
	movers.append_array(_kites)
	for boat: Array in _boats:
		movers.append(boat[0])
	for item in _bendable:
		if movers.any(func(mover: Node) -> bool: return mover and (mover == item or mover.is_ancestor_of(item))):
			continue
		var box := item.global_transform * item.get_aabb()
		if maxf(box.size.x, box.size.z) > 150.0:
			continue
		var bent := AABB(Planet.wrap(box.get_center()), Vector3.ZERO)
		for ix in 4:
			for iz in 4:
				for iy in 2:
					bent = bent.expand(Planet.wrap(box.position + box.size * Vector3(ix / 3.0, iy, iz / 3.0)))
		item.custom_aabb = item.global_transform.affine_inverse() * bent.grow(1.0)
		item.extra_cull_margin = 0.0
		_orbiting.append([item, box.get_center(), box.end.y, Vector2(box.size.x, box.size.z).length() * 0.5, item.visible])


## Leave out what is on the far side of the globe.
func hide_far_side(camera: Vector3) -> void:
	for entry: Array in _orbiting:
		(entry[0] as GeometryInstance3D).visible = entry[4] and not Planet.hides(entry[1], entry[2], entry[3], camera)


func _place(model: String, at: Transform3D) -> Node3D:
	var node := scene(model)
	node.transform = at
	add_child(node)
	for item: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		_register(item)
		if ResourceLoader.exists(MODELS % (model + "_far")):
			_add_light_version(item, mesh(model + "_far"))
	return node


## Buildings have a light twin, `<name>_far.glb`. It is drawn from a distance, and it alone casts the shadow.
func _add_light_version(full: MeshInstance3D, twin: Mesh) -> void:
	full.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for shadow_only: bool in [false, true]:
		var light := MeshInstance3D.new()
		light.mesh = twin
		light.transform = full.transform
		light.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if shadow_only else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		full.get_parent().add_child(light)
		_register(light)
		if not shadow_only:
			_swaps.append([full, light, full.get_aabb().size.length() * 0.5 * full.global_basis.get_scale().x])


## How close a building has to be before all its details are drawn. "none" is for views of the whole planet.
func set_detail(profile: String) -> void:
	var reach: float = {"none": 0.0, "low": 22.0, "medium": 48.0, "high": 95.0, "ultra": 170.0}[profile]
	for swap: Array in _swaps:
		var at := 0.1 if profile == "none" else reach + float(swap[2])
		(swap[0] as MeshInstance3D).visibility_range_end = at
		(swap[1] as MeshInstance3D).visibility_range_begin = at
	# From orbit a flower pot is smaller than a pixel.
	for item in _bendable:
		if item is MultiMeshInstance3D:
			var small := item.get_aabb().size.y < 3.0
			item.visible = profile != "none" or not small
			item.visibility_range_end = 110.0 if small and profile == "low" else 0.0


func _register(item: GeometryInstance3D) -> void:
	item.extra_cull_margin = 24.0
	_bendable.append(item)


func _scatter(model: String, entries: Array) -> void:
	var root := scene(model)
	var source: MeshInstance3D = root.find_children("*", "MeshInstance3D", true, false)[0]
	var shapes: Array = root.find_children("*", "CollisionShape3D", true, false)
	var tiles := {}
	for entry: Array in entries:
		var at := Transform3D(Basis(Vector3.UP, deg_to_rad(entry[3])).scaled(Vector3.ONE * float(entry[4])), Vector3(entry[0], entry[1], entry[2]))
		var key := Vector2i(floori(entry[0] / TILE), floori(entry[2] / TILE))
		if not tiles.has(key):
			tiles[key] = []
		(tiles[key] as Array).append(at)
	for key: Vector2i in tiles:
		var list: Array = tiles[key]
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = source.mesh
		batch.instance_count = list.size()
		for i in list.size():
			batch.set_instance_transform(i, list[i])
		var node := MultiMeshInstance3D.new()
		node.name = "%s_%d_%d" % [model, key.x, key.y]
		node.multimesh = batch
		add_child(node)
		_register(node)
		if model in ["flowers", "lamp_string"]:
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if not shapes.is_empty():
			var body := StaticBody3D.new()
			add_child(body)
			for at: Transform3D in list:
				for shape: CollisionShape3D in shapes:
					var copy := CollisionShape3D.new()
					copy.shape = shape.shape
					copy.transform = at
					body.add_child(copy)
	root.free()


## The sea as rings that get wider with distance: fine waves near the middle, few triangles far away.
static func sea_mesh(inner: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SPOKES := 96
	var radii: Array[float] = []
	var r := inner
	while r < 1100.0:
		radii.append(r)
		r += clampf((r - 60.0) * 0.06, 4.0, 40.0)
	for ring in radii:
		for i in SPOKES:
			var a := TAU * i / SPOKES
			tool.set_normal(Vector3.UP)
			tool.add_vertex(Vector3(sin(a) * ring, -1.0, cos(a) * ring))
	for j in radii.size() - 1:
		for i in SPOKES:
			var k := (i + 1) % SPOKES
			var p := j * SPOKES
			for index: int in [p + i, p + k, p + SPOKES + k, p + i, p + SPOKES + k, p + SPOKES + i]:
				tool.add_index(index)
	return tool.commit()


func _add_sea() -> void:
	var sea := MeshInstance3D.new()
	sea.name = "Sea"
	sea.mesh = sea_mesh(78.0)
	var material := ShaderMaterial.new()
	material.shader = preload("res://world/shaders/water.gdshader")
	sea.material_override = material
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sea)
	_register(sea)
	# Still water in the plaza pool and the park pond.
	for pool: Array in [[Vector3(0, 0.62, 0), 8.9], [Vector3(-60, 0.32, 28), 8.75]]:
		var disc := MeshInstance3D.new()
		var plane := CylinderMesh.new()
		plane.top_radius = pool[1]
		plane.bottom_radius = pool[1]
		plane.height = 0.01
		plane.radial_segments = 40
		plane.cap_bottom = false
		disc.mesh = plane
		var still := material.duplicate() as ShaderMaterial
		still.set_shader_parameter("wave_height", 0.02)
		still.set_shader_parameter("foam_width", 0.12)
		still.set_shader_parameter("pattern_size", 0.9)
		still.set_shader_parameter("deep", Color("#2aa7b8"))
		disc.material_override = still
		disc.position = pool[0]
		add_child(disc)
		_register(disc)


func _add_lamp_glow(lamps: Array) -> void:
	var quad := PlaneMesh.new()
	quad.size = Vector2(9, 9)
	quad.subdivide_width = 2
	quad.subdivide_depth = 2
	var material := ShaderMaterial.new()
	material.shader = preload("res://world/shaders/glow_pool.gdshader")
	quad.material = material
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = quad
	batch.instance_count = lamps.size()
	for i in lamps.size():
		var at := Vector3(lamps[i][0], 0.18, lamps[i][1])
		batch.set_instance_transform(i, Transform3D(Basis.IDENTITY, at))
		_lamps.append(at + Vector3(0, 4.0, 0))
	var node := MultiMeshInstance3D.new()
	node.multimesh = batch
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	_register(node)
	# A few real lights follow the player from lamp to lamp.
	for i in LAMP_LIGHTS:
		var light := OmniLight3D.new()
		light.light_color = Color("#ffc27a")
		light.omni_range = 11.0
		light.omni_attenuation = 1.3
		light.light_energy = 0.0
		add_child(light)
		_lamp_lights.append(light)


func _add_interior_lights() -> void:
	for spot: Array in [[Vector3(48, 3.4, 18), 13.0, 0.9], [Vector3(-49, 9.9, -16.5), 13.0, 0.9], [Vector3(51, 4.6, -18), 15.0, 0.9], [Vector3(51, 46.3, -20.0), 15.0, 1.7]]:
		var light := OmniLight3D.new()
		light.position = spot[0]
		light.omni_range = spot[1]
		light.light_energy = spot[2]
		light.omni_attenuation = 0.7
		light.light_color = Color("#ffe3b8")
		add_child(light)


func _add_moving_landmarks(data: Dictionary) -> void:
	_sunwheel = _place("sunwheel", Transform3D(Basis.IDENTITY, Vector3(0, 6.5, 0)))
	_place("ferris_frame", Transform3D(Basis.IDENTITY, Vector3(0, 0.14, 153)))
	_ferris = _place("ferris_wheel", Transform3D(Basis.IDENTITY, Vector3(0, 13.2, 153)))
	for i in 12:
		_cabins.append(_place("ferris_cabin", Transform3D.IDENTITY))
	for point: Array in data["rail"]:
		_rail.add_point(Vector3(point[0], 8.3, point[1]))
	_rail.add_point(Vector3(data["rail"][0][0], 8.3, data["rail"][0][1]))
	_rail_length = _rail.get_baked_length()
	_add_rail_beam()
	for i in 4:
		_train.append(_place("train", Transform3D.IDENTITY))
	for entry: Array in data["boats"]:
		_boats.append([_place("boat", Transform3D.IDENTITY), entry])
	for i in 5:
		_kites.append(_place("kite", Transform3D.IDENTITY))


func _add_rail_beam() -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var profile: Array[Vector2] = [Vector2(-0.55, -0.45), Vector2(-0.62, 0.0), Vector2(-0.45, 0.42), Vector2(0.45, 0.42), Vector2(0.62, 0.0), Vector2(0.55, -0.45)]
	var steps := int(_rail_length / 4.0)
	var paint := Color("#efe2c4").srgb_to_linear()
	for i in steps:
		var a := _rail_transform(_rail_length * i / steps)
		var b := _rail_transform(_rail_length * (i + 1) / steps)
		for j in profile.size():
			var p := profile[j]
			var q := profile[(j + 1) % profile.size()]
			var n2 := Vector2(q.y - p.y, p.x - q.x).normalized() * -1.0
			for corner: Array in [[a, p], [b, q], [b, p], [a, p], [a, q], [b, q]]:
				var frame: Transform3D = corner[0]
				var at: Vector2 = corner[1]
				tool.set_color(Color(paint.r, paint.g, paint.b, 0.95))
				tool.set_uv(Vector2.ZERO)
				tool.set_normal(frame.basis * Vector3(n2.x, n2.y, 0))
				tool.add_vertex(frame * Vector3(at.x, at.y, 0))
	var beam := MeshInstance3D.new()
	beam.mesh = tool.commit()
	beam.material_override = preload("res://world/world_material.tres")
	add_child(beam)
	_register(beam)


## The big wheel's cabin that is nearest the platform right now.
func lowest_cabin() -> Node3D:
	var best := _cabins[0]
	for cabin in _cabins:
		if cabin.position.y < best.position.y:
			best = cabin
	return best


func _rail_transform(distance: float) -> Transform3D:
	var at := _rail.sample_baked(fposmod(distance, _rail_length))
	var ahead := _rail.sample_baked(fposmod(distance + 1.5, _rail_length))
	return Transform3D(Basis.looking_at((ahead - at).normalized(), Vector3.UP), at)


func _process(delta: float) -> void:
	_now += delta
	var now := _now
	_sunwheel.rotation.z = now * 0.12
	_ferris.rotation.z = now * 0.07
	for i in _cabins.size():
		var a := TAU * i / _cabins.size() - now * 0.07
		_cabins[i].position = _ferris.position + Vector3(sin(a) * 11.0, cos(a) * 11.0, 0)
		_cabins[i].rotation.z = sin(now * 0.9 + i) * 0.05
	_train_at += delta * 13.0
	for i in _train.size():
		_train[i].transform = _rail_transform(_train_at - i * 11.6).translated_local(Vector3(0, 0.45, 0))
	for boat: Array in _boats:
		var info: Array = boat[1]
		var drift := now * 0.05 + float(info[2])
		(boat[0] as Node3D).transform = Transform3D(Basis.from_euler(Vector3(sin(now * 0.8 + drift) * 0.05, deg_to_rad(info[2]) + sin(drift) * 0.5, sin(now + drift) * 0.07)), Vector3(info[0] + sin(drift) * 10.0, -1.0 + sin(now * 0.9 + info[0]) * 0.12, info[1] + cos(drift) * 6.0))
	for i in _kites.size():
		var t := now * 0.35 + i * 2.1
		_kites[i].transform = Transform3D(Basis.from_euler(Vector3(-0.5, sin(t) * 0.4 + PI, sin(t * 1.7) * 0.35)).scaled(Vector3.ONE * 1.8), Vector3(-46 + i * 21 + sin(t) * 5.0, 24 + i % 3 * 6 + sin(t * 1.3) * 2.0, 86 + cos(t * 0.8) * 5.0))
	_follow_lamps()


func _follow_lamps() -> void:
	var night := GameClock.darkness
	if night < 0.02:
		for light in _lamp_lights:
			light.visible = false
		return
	var order: Array = []
	for lamp in _lamps:
		order.append([lamp.distance_squared_to(Planet.origin + Vector3(0, 4, 0)), lamp])
	order.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for i in _lamp_lights.size():
		var light := _lamp_lights[i]
		light.visible = true
		light.position = order[i][1]
		var distance := sqrt(order[i][0])
		light.light_energy = 1.5 * night * (1.0 - smoothstep(22.0, 34.0, distance))
