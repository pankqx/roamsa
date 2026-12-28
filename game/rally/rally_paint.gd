class_name RallyPaint
## Draws the track itself: painted wooden slabs with a light edge and coloured panels.


## A slab under a line of points. `paint` is [side, edge].
static func slab(points: PackedVector2Array, thick: float, depth: float, paint: Array) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var side := Color(paint[0])
	var edge := Color(paint[1])
	var z := depth * 0.5
	var lip := minf(0.26, thick * 0.4)
	var over := 0.14
	var along := 0.0
	for i in points.size() - 1:
		var a := points[i]
		var b := points[i + 1]
		var length := a.distance_to(b)
		if length < 0.02:
			continue
		var steps := maxi(1, int(length / 2.0))
		var up := Vector3(-(b.y - a.y), b.x - a.x, 0).normalized()
		var flat := absf(b.x - a.x) > 0.05
		for s in steps:
			var p := a.lerp(b, float(s) / steps)
			var q := a.lerp(b, float(s + 1) / steps)
			var panel := side if int(roundf(along / 2.0)) % 2 == 0 else side.lerp(edge, 0.24)
			var top := edge if int(roundf(along / 2.0)) % 2 == 0 else edge.lerp(side, 0.10)
			along += length / steps
			if not flat:
				continue
			# Top, edge, then the coloured side below it.
			_quad(tool, Vector3(p.x, p.y, z + over), Vector3(q.x, q.y, z + over), Vector3(q.x, q.y, -z - over), Vector3(p.x, p.y, -z - over), up, top, top.darkened(0.04))
			if int(roundf(along / 2.0)) % 2 == 0:
				var line := side.lerp(edge, 0.15)
				var on := up * 0.012
				_quad(tool, Vector3(p.x, p.y, 0.09) + on, Vector3(q.x, q.y, 0.09) + on, Vector3(q.x, q.y, -0.09) + on, Vector3(p.x, p.y, -0.09) + on, up, line, line)
			_quad(tool, Vector3(p.x, p.y - lip, z + over), Vector3(q.x, q.y - lip, z + over), Vector3(q.x, q.y, z + over), Vector3(p.x, p.y, z + over), Vector3.BACK, edge.darkened(0.08), edge.darkened(0.02))
			_quad(tool, Vector3(p.x, p.y - lip, z), Vector3(q.x, q.y - lip, z), Vector3(q.x, q.y - lip, z + over), Vector3(p.x, p.y - lip, z + over), Vector3.DOWN, side.darkened(0.3), side.darkened(0.3))
			_quad(tool, Vector3(p.x, p.y - thick, z), Vector3(q.x, q.y - thick, z), Vector3(q.x, q.y - lip, z), Vector3(p.x, p.y - lip, z), Vector3.BACK, panel.darkened(0.16), panel)
			_quad(tool, Vector3(p.x, p.y - thick, -z), Vector3(q.x, q.y - thick, -z), Vector3(q.x, q.y - thick, z), Vector3(p.x, p.y - thick, z), Vector3.DOWN, side.darkened(0.35), side.darkened(0.35))
		# Vertical faces: a step up or down in the track, seen from the other side of the drop.
		if not flat:
			var facing := Vector3.RIGHT if b.y < a.y else Vector3.LEFT
			_quad(tool, Vector3(a.x, minf(a.y, b.y) - 0.01, z), Vector3(a.x, minf(a.y, b.y) - 0.01, -z), Vector3(a.x, maxf(a.y, b.y), -z), Vector3(a.x, maxf(a.y, b.y), z), facing, side.darkened(0.12), side)
	for end: Array in [[points[0], Vector3.LEFT], [points[points.size() - 1], Vector3.RIGHT]]:
		var p: Vector2 = end[0]
		_quad(tool, Vector3(p.x, p.y - thick, z), Vector3(p.x, p.y - thick, -z), Vector3(p.x, p.y, -z), Vector3(p.x, p.y, z), end[1], side.darkened(0.2), side)
	var mesh := tool.commit()
	mesh.surface_set_material(0, preload("res://world/world_material.tres"))
	return mesh


## Corners a, b at the bottom and c, d at the top. The winding is fixed to suit the normal.
static func _quad(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3, low: Color, high: Color) -> void:
	var corners := [[a, low], [b, low], [c, high], [a, low], [c, high], [d, high]]
	# Godot's front faces turn clockwise.
	if (b - a).cross(c - a).dot(normal) > 0.0:
		corners = [[a, low], [c, high], [b, low], [a, low], [d, high], [c, high]]
	for corner: Array in corners:
		tool.set_color((corner[1] as Color).srgb_to_linear())  # Models from Blender store their paint this way too.
		tool.set_normal(normal)
		tool.set_uv(Vector2.ZERO)
		tool.add_vertex(corner[0])
