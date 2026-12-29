class_name Flora
extends RefCounted
## Plants and small buildings for the far lands, made while the game loads.
## Each is one mesh in the world material, so a whole forest is one MultiMesh.

static var _cache := {}


static func get_mesh(name: String) -> ArrayMesh:
	if not _cache.has(name):
		_cache[name] = Callable(Flora, name).call()
	return _cache[name]


## A fir of stacked cones, for cold slopes.
static func pine() -> ArrayMesh:
	var s := Shapes.new()
	s.cone(Vector3.ZERO, 0.45, 2.2, Shapes.paint("#7a4a32"), Shapes.MATTE, 0.0, 5, 0.6, false)
	var tiers := [[1.4, 3.2, 3.6, "#2f6f5f"], [3.6, 2.6, 3.2, "#367a66"], [5.6, 1.8, 2.8, "#3f8570"], [7.4, 1.0, 2.2, "#4a8f76"]]
	for t: Array in tiers:
		s.cone(Vector3(0, t[0], 0), t[1], t[2], Shapes.paint(t[3]), Shapes.LEAF, 0.25, 7, 0.0, true)
	return s.commit()


## A fir with snow on its shoulders.
static func snow_pine() -> ArrayMesh:
	var s := Shapes.new()
	s.cone(Vector3.ZERO, 0.4, 2.0, Shapes.paint("#6e4a36"), Shapes.MATTE, 0.0, 5, 0.6, false)
	var tiers := [[1.3, 2.8, 3.4], [3.4, 2.2, 3.0], [5.2, 1.5, 2.6]]
	for t: Array in tiers:
		s.cone(Vector3(0, t[0], 0), t[1], t[2], Shapes.paint("#2d6457"), Shapes.LEAF, 0.15, 7, 0.0, true)
		s.cone(Vector3(0, t[0] + t[2] * 0.55, 0), t[1] * 0.5, t[2] * 0.45, Shapes.paint("#f4efe4"), Shapes.MATTE, 0.0, 7, 0.0, false)
	return s.commit()


## A round broadleaf tree, for warm green hills.
static func broadleaf() -> ArrayMesh:
	var s := Shapes.new()
	s.cone(Vector3.ZERO, 0.42, 3.4, Shapes.paint("#7a4a32"), Shapes.MATTE, 0.0, 6, 0.55, false)
	s.ball(Vector3(0, 4.4, 0), Vector3(2.6, 2.1, 2.6), Shapes.paint("#5f8a4a"), Shapes.LEAF, 0.5, 9, 6, false, 0.6)
	s.ball(Vector3(1.4, 5.2, 0.6), Vector3(1.6, 1.4, 1.6), Shapes.paint("#6f9a52"), Shapes.LEAF, 0.5, 8, 5, false, 0.6)
	s.ball(Vector3(-1.2, 5.0, -0.8), Vector3(1.5, 1.3, 1.5), Shapes.paint("#55804a"), Shapes.LEAF, 0.5, 8, 5, false, 0.6)
	return s.commit()


## A tall jungle tree with a wide, layered crown.
static func jungle_tree() -> ArrayMesh:
	var s := Shapes.new()
	s.cone(Vector3.ZERO, 0.55, 7.0, Shapes.paint("#6b4a3a"), Shapes.MATTE, 0.0, 6, 0.5, false)
	s.ball(Vector3(0, 7.6, 0), Vector3(3.8, 1.8, 3.8), Shapes.paint("#3f7a52"), Shapes.LEAF, 0.4, 10, 6, false, 0.5)
	s.ball(Vector3(1.6, 8.8, 1.0), Vector3(2.4, 1.4, 2.4), Shapes.paint("#4f8a55"), Shapes.LEAF, 0.4, 8, 5, false, 0.5)
	s.ball(Vector3(-1.8, 8.4, -0.6), Vector3(2.2, 1.3, 2.2), Shapes.paint("#356f4c"), Shapes.LEAF, 0.4, 8, 5, false, 0.5)
	return s.commit()


## A coconut palm: a curved trunk and a burst of fronds.
static func palm() -> ArrayMesh:
	var s := Shapes.new()
	var bark := Shapes.paint("#9a6a44")
	var top := Vector3.ZERO
	for i in 6:
		var a := Vector3(sin(i * 0.22) * i * 0.35, i * 1.3, 0)
		var b := Vector3(sin((i + 1) * 0.22) * (i + 1) * 0.35, (i + 1) * 1.3, 0)
		s.push(a)
		s.cone(Vector3.ZERO, 0.32 - i * 0.025, (b - a).length(), bark, Shapes.MATTE, 0.0, 5, 0.9, false)
		s.pop()
		top = b
	for i in 7:
		var yaw := TAU * i / 7.0 + 0.3
		s.push(top, yaw, -0.25)
		var green := Shapes.paint("#4f8a4a" if i % 2 == 0 else "#62994f")
		s.tri(Vector3(0, 0, 0), Vector3(0.7, 0.2, 2.0), Vector3(0, -1.2, 4.2), green, Shapes.LEAF, 1.0)
		s.tri(Vector3(0, 0, 0), Vector3(0, -1.2, 4.2), Vector3(-0.7, 0.2, 2.0), green, Shapes.LEAF, 1.0)
		s.tri(Vector3(0, 0, 0), Vector3(0, -1.2, 4.2), Vector3(0.7, 0.2, 2.0), green, Shapes.LEAF, 1.0)
		s.tri(Vector3(0, 0, 0), Vector3(-0.7, 0.2, 2.0), Vector3(0, -1.2, 4.2), green, Shapes.LEAF, 1.0)
		s.pop()
	s.ball(top + Vector3(0, -0.3, 0), Vector3(0.5, 0.4, 0.5), Shapes.paint("#7a5a30"), Shapes.MATTE, 0.0, 6, 4, true)
	return s.commit()


## A saguaro-like cactus with two arms.
static func cactus() -> ArrayMesh:
	var s := Shapes.new()
	var green := Shapes.paint("#5f8a5a")
	s.cone(Vector3.ZERO, 0.45, 4.2, green, Shapes.MATTE, 0.0, 7, 0.85, true)
	for side: float in [-1.0, 1.0]:
		s.box(Vector3(side * 0.75, 1.9, 0), Vector3(1.2, 0.55, 0.55), green)
		s.cone(Vector3(side * 1.2, 1.7, 0), 0.3, 1.9, green, Shapes.MATTE, 0.0, 6, 0.8, true)
	return s.commit()


## A date palm: straight, with a heavy crown.
static func date_palm() -> ArrayMesh:
	var s := Shapes.new()
	s.cone(Vector3.ZERO, 0.38, 7.0, Shapes.paint("#8a6040"), Shapes.MATTE, 0.0, 6, 0.75, false)
	for i in 9:
		var yaw := TAU * i / 9.0
		s.push(Vector3(0, 7.0, 0), yaw, -0.45 + (i % 3) * 0.2)
		var green := Shapes.paint("#6f8a45" if i % 2 == 0 else "#7f9a4f")
		s.tri(Vector3.ZERO, Vector3(0.6, 0.0, 1.8), Vector3(0, -0.9, 3.6), green, Shapes.LEAF, 0.8)
		s.tri(Vector3.ZERO, Vector3(0, -0.9, 3.6), Vector3(-0.6, 0.0, 1.8), green, Shapes.LEAF, 0.8)
		s.tri(Vector3.ZERO, Vector3(0, -0.9, 3.6), Vector3(0.6, 0.0, 1.8), green, Shapes.LEAF, 0.8)
		s.tri(Vector3.ZERO, Vector3(-0.6, 0.0, 1.8), Vector3(0, -0.9, 3.6), green, Shapes.LEAF, 0.8)
		s.pop()
	return s.commit()


static func bush() -> ArrayMesh:
	var s := Shapes.new()
	s.ball(Vector3(0, 0.6, 0), Vector3(1.4, 1.0, 1.4), Shapes.paint("#6a8f4f"), Shapes.LEAF, 0.4, 8, 5, false, 0.4)
	s.ball(Vector3(0.9, 0.5, 0.4), Vector3(0.9, 0.7, 0.9), Shapes.paint("#7a9a55"), Shapes.LEAF, 0.4, 7, 4, false, 0.4)
	return s.commit()


static func rock() -> ArrayMesh:
	var s := Shapes.new()
	s.ball(Vector3(0, 0.4, 0), Vector3(1.6, 1.1, 1.3), Shapes.paint("#9a8f8a"), Shapes.MATTE, 0.0, 6, 4, true, 0.3)
	return s.commit()


## A village house: whitewashed walls and a terracotta roof.
static func hut() -> ArrayMesh:
	var s := Shapes.new()
	s.box(Vector3(0, 1.4, 0), Vector3(5.0, 2.8, 4.0), Shapes.paint("#f0e0bf"))
	s.box(Vector3(0, 0.9, 2.02), Vector3(1.0, 1.8, 0.05), Shapes.paint("#408580"))
	s.box(Vector3(1.6, 1.6, 2.02), Vector3(0.8, 0.8, 0.05), Shapes.paint("#2f4f55"))
	var roof := Shapes.paint("#b84a36")
	s.quad(Vector3(-2.8, 2.8, -2.4), Vector3(2.8, 2.8, -2.4), Vector3(2.8, 4.4, 0), Vector3(-2.8, 4.4, 0), roof)
	s.quad(Vector3(2.8, 2.8, 2.4), Vector3(-2.8, 2.8, 2.4), Vector3(-2.8, 4.4, 0), Vector3(2.8, 4.4, 0), roof)
	var gable := Shapes.paint("#e8d4ad")
	s.tri(Vector3(2.5, 2.8, -2.0), Vector3(2.5, 2.8, 2.0), Vector3(2.5, 4.3, 0), gable)
	s.tri(Vector3(-2.5, 2.8, 2.0), Vector3(-2.5, 2.8, -2.0), Vector3(-2.5, 4.3, 0), gable)
	return s.commit()


## A small white shrine with a dome, for hilltops.
static func shrine() -> ArrayMesh:
	var s := Shapes.new()
	s.box(Vector3(0, 0.5, 0), Vector3(6, 1, 6), Shapes.paint("#e8d4ad"))
	s.box(Vector3(0, 2.4, 0), Vector3(4, 2.8, 4), Shapes.paint("#f0e0bf"))
	s.ball(Vector3(0, 4.0, 0), Vector3(2.0, 2.4, 2.0), Shapes.paint("#f4ead4"), Shapes.MATTE, 0.0, 12, 7, false, 0.1)
	s.cone(Vector3(0, 6.2, 0), 0.25, 1.4, Shapes.paint("#ebbf73"), Shapes.GLOSS, 0.0, 6)
	return s.commit()


## A tall wind turbine tower. The blades are a separate mesh, so they can turn.
static func turbine_tower() -> ArrayMesh:
	var s := Shapes.new()
	s.cone(Vector3.ZERO, 1.1, 34.0, Shapes.paint("#f0e8d8"), Shapes.MATTE, 0.0, 10, 0.45, false)
	s.box(Vector3(0, 34.6, 0.6), Vector3(1.6, 1.6, 3.4), Shapes.paint("#f0e8d8"))
	return s.commit()


static func turbine_blades() -> ArrayMesh:
	var s := Shapes.new()
	var white := Shapes.paint("#f6f0e4")
	for i in 3:
		s.push(Vector3.ZERO, 0.0, 0.0, TAU * i / 3.0)
		s.quad(Vector3(-0.35, 0, 0), Vector3(0.35, 0, 0), Vector3(0.1, 15.0, 0), Vector3(-0.15, 15.0, 0), white, Shapes.GLOSS)
		s.quad(Vector3(0.35, 0, 0), Vector3(-0.35, 0, 0), Vector3(-0.15, 15.0, 0), Vector3(0.1, 15.0, 0), white, Shapes.GLOSS)
		s.pop()
	s.ball(Vector3.ZERO, Vector3(0.6, 0.6, 0.9), white, Shapes.GLOSS, 0.0, 8, 5)
	return s.commit()


## An iceberg: a heap of flat-faced blocks.
static func iceberg() -> ArrayMesh:
	var s := Shapes.new()
	s.ball(Vector3(0, 0, 0), Vector3(9, 6, 7), Shapes.paint("#eef3f0"), Shapes.MATTE, 0.0, 7, 5, true, 0.4)
	s.ball(Vector3(3, 4, 1), Vector3(5, 7, 4), Shapes.paint("#e2ecec"), Shapes.MATTE, 0.0, 6, 4, true, 0.3)
	s.ball(Vector3(-3, 2, -2), Vector3(4, 5, 4), Shapes.paint("#cfe1e4"), Shapes.MATTE, 0.0, 6, 4, true, 0.3)
	return s.commit()


## A lighthouse in red and cream bands. Its lamp glows at night.
static func lighthouse() -> ArrayMesh:
	var s := Shapes.new()
	for i in 5:
		s.cone(Vector3(0, i * 3.6, 0), 2.4 - i * 0.22, 3.6, Shapes.paint("#b84a36" if i % 2 == 0 else "#f0e0bf"), Shapes.MATTE, 0.0, 10, (2.4 - (i + 1) * 0.22) / (2.4 - i * 0.22), false)
	s.cone(Vector3(0, 18.0, 0), 1.5, 2.0, Shapes.paint("#ffd98a"), Shapes.LAMP, 0.0, 10, 1.0, false)
	s.cone(Vector3(0, 20.0, 0), 1.9, 1.8, Shapes.paint("#2f4f55"), Shapes.MATTE, 0.0, 10, 0.0, true)
	return s.commit()
