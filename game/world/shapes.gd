class_name Shapes
extends RefCounted
## A small modelling kit for things that are made while the game loads: the far lands, their plants and the animals.
## It writes the same vertex paint as the Blender scripts (see docs/ART_BIBLE.md): colour in the vertices, the paint kind in UV.x,
## its parameter in UV.y and baked shade in vertex alpha. So everything it makes is drawn by the one world material.

const MATTE := 0
const GLOSS := 1
const LAMP := 3
const LEAF := 5
const CLOTH := 6
const GRASS := 10
const SAND := 11
const LEG := 12   ## Swings when the animal walks. UV.y: pivot height + 10 x leg group (1 to 4).
const WING := 13  ## Beats. UV.y: the side, -1 or 1.

const MATERIAL := preload("res://world/world_material.tres")

var _points := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()
var _uvs := PackedVector2Array()
var _at := Transform3D.IDENTITY
var _stack: Array[Transform3D] = []


## Colours are written as in the art bible, in sRGB. The world shader expects them in linear light, like glTF.
static func paint(hex: String, shade := 1.0) -> Color:
	var c := Color(hex).srgb_to_linear()
	return Color(c.r, c.g, c.b, shade)


func push(offset: Vector3, yaw := 0.0, pitch := 0.0, roll := 0.0, size := Vector3.ONE) -> void:
	_stack.append(_at)
	_at = _at * Transform3D(Basis.from_euler(Vector3(pitch, yaw, roll)).scaled(size), offset)


func pop() -> void:
	_at = _stack.pop_back()


func vertex_count() -> int:
	return _points.size()


## One flat-shaded triangle.
func tri(a: Vector3, b: Vector3, c: Vector3, color: Color, kind := MATTE, param := 0.0) -> void:
	a = _at * a
	b = _at * b
	c = _at * c
	var n := (b - a).cross(c - a)
	if n.length_squared() < 1e-12:
		return
	n = -n.normalized()
	for p: Vector3 in [a, b, c]:
		_points.append(p)
		_normals.append(n)
		_colors.append(color)
		_uvs.append(Vector2(kind, param))


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color, kind := MATTE, param := 0.0) -> void:
	tri(a, b, c, color, kind, param)
	tri(a, c, d, color, kind, param)


## A triangle with its own normals, for smooth round things.
func smooth_tri(a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3, color: Color, kind := MATTE, param := 0.0) -> void:
	var turn := _at.basis.inverse().transposed()
	var corners := [[a, na], [b, nb], [c, nc]]
	for corner: Array in corners:
		_points.append(_at * (corner[0] as Vector3))
		_normals.append((turn * (corner[1] as Vector3)).normalized())
		_colors.append(color)
		_uvs.append(Vector2(kind, param))


func box(centre: Vector3, size: Vector3, color: Color, kind := MATTE, param := 0.0, top := 1.0) -> void:
	var h := size * 0.5
	var t := Vector2(h.x, h.z) * top
	var c := [
		centre + Vector3(-h.x, -h.y, -h.z), centre + Vector3(h.x, -h.y, -h.z), centre + Vector3(h.x, -h.y, h.z), centre + Vector3(-h.x, -h.y, h.z),
		centre + Vector3(-t.x, h.y, -t.y), centre + Vector3(t.x, h.y, -t.y), centre + Vector3(t.x, h.y, t.y), centre + Vector3(-t.x, h.y, t.y),
	]
	var shade := Color(color.r, color.g, color.b, color.a * 0.86)
	quad(c[4], c[5], c[6], c[7], color, kind, param)
	quad(c[3], c[2], c[1], c[0], shade, kind, param)
	quad(c[0], c[1], c[5], c[4], color, kind, param)
	quad(c[2], c[3], c[7], c[6], color, kind, param)
	quad(c[1], c[2], c[6], c[5], color, kind, param)
	quad(c[3], c[0], c[4], c[7], color, kind, param)


## An ellipsoid. `segs` around, `rings` from pole to pole. Smooth unless `flat`.
func ball(centre: Vector3, radius: Vector3, color: Color, kind := MATTE, param := 0.0, segs := 10, rings := 6, flat := false, squash_bottom := 1.0) -> void:
	var grid: Array = []
	for j in rings + 1:
		var v := PI * j / rings
		var row: Array = []
		for i in segs + 1:
			var u := TAU * i / segs
			var n := Vector3(sin(v) * cos(u), cos(v), sin(v) * sin(u))
			var r := radius
			if n.y < 0.0:
				r.y *= squash_bottom
			row.append([centre + n * r, (n / radius).normalized()])
		grid.append(row)
	for j in rings:
		var low := color if j < rings - 1 else Color(color.r, color.g, color.b, color.a * 0.78)
		for i in segs:
			var a: Array = grid[j][i]
			var b: Array = grid[j][i + 1]
			var c: Array = grid[j + 1][i + 1]
			var d: Array = grid[j + 1][i]
			if flat:
				if j > 0:
					tri(a[0], c[0], b[0], low, kind, param)
				if j < rings - 1:
					tri(a[0], d[0], c[0], low, kind, param)
			else:
				if j > 0:
					smooth_tri(a[0], c[0], b[0], a[1], c[1], b[1], low, kind, param)
				if j < rings - 1:
					smooth_tri(a[0], d[0], c[0], a[1], d[1], c[1], low, kind, param)


## A cone or a tapered cylinder along +Y.
func cone(base: Vector3, radius: float, height: float, color: Color, kind := MATTE, param := 0.0, segs := 8, top := 0.0, cap := true) -> void:
	for i in segs:
		var a := TAU * i / segs
		var b := TAU * (i + 1) / segs
		var p0 := base + Vector3(cos(a) * radius, 0, sin(a) * radius)
		var p1 := base + Vector3(cos(b) * radius, 0, sin(b) * radius)
		var q0 := base + Vector3(cos(a) * radius * top, height, sin(a) * radius * top)
		var q1 := base + Vector3(cos(b) * radius * top, height, sin(b) * radius * top)
		if top <= 0.001:
			tri(p0, p1, base + Vector3(0, height, 0), color, kind, param)
		else:
			quad(p0, p1, q1, q0, color, kind, param)
			if cap:
				tri(q0, q1, base + Vector3(0, height, 0), color, kind, param)
		if cap:
			tri(p0, base, p1, Color(color.r, color.g, color.b, color.a * 0.7), kind, param)


func commit(mesh: ArrayMesh = null) -> ArrayMesh:
	if mesh == null:
		mesh = ArrayMesh.new()
	if _points.is_empty():
		return mesh
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _points
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_TEX_UV] = _uvs
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(mesh.get_surface_count() - 1, MATERIAL)
	return mesh


## Many copies of one mesh, as one drawing.
static func batch(mesh: Mesh, places: Array, custom := false) -> MultiMeshInstance3D:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = custom
	# The Compatibility renderer reads vertex colours wrongly when a MultiMesh has custom data but no instance colours.
	many.use_colors = custom
	many.mesh = mesh
	many.instance_count = places.size()
	for i in places.size():
		many.set_instance_transform(i, places[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	return node
