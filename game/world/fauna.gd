class_name Fauna
extends RefCounted
## Animals, balloons and aeroplanes, made while the game loads in the world material.
## Legs are painted as LEG and wings as WING, so the world shader can move them. Every animal faces +Z, feet at 0.

static var _cache := {}


static func get_mesh(name: String) -> ArrayMesh:
	if not _cache.has(name):
		_cache[name] = Callable(Fauna, name).call()
	return _cache[name]


## Four legs: front left, front right, back left, back right.
static func _legs(s: Shapes, hip: float, half_width: float, front: float, back: float, radius: float, color: Color, hoof: Color) -> void:
	var spots := [[-half_width, front, 1], [half_width, front, 2], [-half_width, back, 3], [half_width, back, 4]]
	for spot: Array in spots:
		var param: float = hip + 10.0 * float(spot[2])
		s.cone(Vector3(spot[0], hip * 0.12, spot[1]), radius, hip * 0.95, color, Shapes.LEG, param, 6, 1.25, false)
		s.cone(Vector3(spot[0], 0.0, spot[1]), radius * 1.1, hip * 0.14, hoof, Shapes.LEG, param, 5, 0.9, false)


## A humped cow of the kind that strolls through Indian towns: pale coat, curved horns, a hump over the shoulders.
static func cow() -> ArrayMesh:
	var s := Shapes.new()
	var coat := Shapes.paint("#d9cdb6")
	var shade := Shapes.paint("#bfae94")
	var dark := Shapes.paint("#5a4636")
	s.ball(Vector3(0, 0.98, -0.05), Vector3(0.44, 0.40, 0.86), coat, Shapes.MATTE, 0.0, 12, 7)
	s.ball(Vector3(0, 1.30, 0.42), Vector3(0.22, 0.20, 0.24), coat)
	s.ball(Vector3(0, 0.80, 0.70), Vector3(0.13, 0.24, 0.24), shade, Shapes.MATTE, 0.0, 8, 5)
	s.ball(Vector3(0, 1.04, 0.86), Vector3(0.19, 0.22, 0.26), coat, Shapes.MATTE, 0.0, 9, 6)
	s.push(Vector3(0, 1.00, 1.14), 0.0, 0.35)
	s.ball(Vector3.ZERO, Vector3(0.16, 0.19, 0.27), coat, Shapes.MATTE, 0.0, 9, 6)
	s.ball(Vector3(0, -0.04, 0.24), Vector3(0.12, 0.11, 0.10), Shapes.paint("#9a8584"), Shapes.MATTE, 0.0, 7, 4)
	for side: float in [-1.0, 1.0]:
		s.push(Vector3(side * 0.09, 0.15, -0.05), 0.0, -0.35, side * -0.5)
		s.cone(Vector3.ZERO, 0.035, 0.24, dark, Shapes.MATTE, 0.0, 5, 0.0, false)
		s.pop()
		s.ball(Vector3(side * 0.19, 0.06, -0.08), Vector3(0.11, 0.045, 0.07), shade, Shapes.MATTE, 0.0, 6, 3, true)
		s.ball(Vector3(side * 0.11, 0.06, 0.12), Vector3(0.025, 0.025, 0.02), Shapes.paint("#2a2220"), Shapes.MATTE, 0.0, 5, 3)
	s.pop()
	s.push(Vector3(0, 1.05, -0.88), 0.0, 0.25)
	s.box(Vector3(0, -0.28, 0), Vector3(0.05, 0.56, 0.05), shade)
	s.ball(Vector3(0, -0.6, 0), Vector3(0.06, 0.1, 0.06), dark, Shapes.MATTE, 0.0, 5, 3)
	s.pop()
	_legs(s, 0.66, 0.24, 0.52, -0.58, 0.075, coat, dark)
	return s.commit()


## A street dog: lean, tan, ears up, tail high.
static func dog() -> ArrayMesh:
	var s := Shapes.new()
	var coat := Shapes.paint("#c98d58")
	var light := Shapes.paint("#e6cfa4")
	s.ball(Vector3(0, 0.47, -0.04), Vector3(0.14, 0.15, 0.30), coat, Shapes.MATTE, 0.0, 9, 6)
	s.ball(Vector3(0, 0.48, 0.18), Vector3(0.14, 0.17, 0.16), coat, Shapes.MATTE, 0.0, 8, 5)
	s.ball(Vector3(0, 0.42, 0.20), Vector3(0.10, 0.12, 0.12), light, Shapes.MATTE, 0.0, 6, 4)
	s.ball(Vector3(0, 0.62, 0.30), Vector3(0.08, 0.10, 0.09), coat, Shapes.MATTE, 0.0, 6, 4)
	s.ball(Vector3(0, 0.70, 0.38), Vector3(0.10, 0.10, 0.11), coat, Shapes.MATTE, 0.0, 8, 5)
	s.ball(Vector3(0, 0.66, 0.49), Vector3(0.055, 0.05, 0.085), light, Shapes.MATTE, 0.0, 6, 4)
	s.ball(Vector3(0, 0.68, 0.565), Vector3(0.025, 0.02, 0.02), Shapes.paint("#2a2220"), Shapes.MATTE, 0.0, 4, 3)
	for side: float in [-1.0, 1.0]:
		s.push(Vector3(side * 0.055, 0.78, 0.35), 0.0, -0.15, side * -0.25)
		s.cone(Vector3.ZERO, 0.04, 0.12, coat, Shapes.MATTE, 0.0, 4, 0.0, false)
		s.pop()
		s.ball(Vector3(side * 0.05, 0.73, 0.46), Vector3(0.015, 0.015, 0.012), Shapes.paint("#2a2220"), Shapes.MATTE, 0.0, 4, 3)
	s.push(Vector3(0, 0.55, -0.32), 0.0, -0.7)
	s.cone(Vector3.ZERO, 0.03, 0.32, coat, Shapes.MATTE, 0.0, 5, 0.4, false)
	s.pop()
	_legs(s, 0.38, 0.08, 0.20, -0.22, 0.03, coat, light)
	return s.commit()


## A goat: small, dark, with swept-back horns and a beard.
static func goat() -> ArrayMesh:
	var s := Shapes.new()
	var coat := Shapes.paint("#6a5446")
	var pale := Shapes.paint("#d9c9ae")
	s.ball(Vector3(0, 0.60, -0.02), Vector3(0.21, 0.23, 0.40), coat, Shapes.MATTE, 0.0, 9, 6)
	s.ball(Vector3(0, 0.58, 0.05), Vector3(0.17, 0.12, 0.28), pale, Shapes.MATTE, 0.0, 7, 4)
	s.ball(Vector3(0, 0.80, 0.32), Vector3(0.09, 0.14, 0.11), coat, Shapes.MATTE, 0.0, 7, 4)
	s.push(Vector3(0, 0.90, 0.42), 0.0, 0.5)
	s.ball(Vector3.ZERO, Vector3(0.085, 0.10, 0.16), coat, Shapes.MATTE, 0.0, 7, 5)
	s.cone(Vector3(0, -0.12, 0.10), 0.025, 0.12, Shapes.paint("#2f2a28"), Shapes.MATTE, 0.0, 4, 0.0, false)
	for side: float in [-1.0, 1.0]:
		s.push(Vector3(side * 0.04, 0.08, -0.04), 0.0, -1.1)
		s.cone(Vector3.ZERO, 0.022, 0.20, pale, Shapes.MATTE, 0.0, 4, 0.0, false)
		s.pop()
		s.ball(Vector3(side * 0.10, 0.03, -0.04), Vector3(0.07, 0.025, 0.04), coat, Shapes.MATTE, 0.0, 5, 3, true)
	s.pop()
	s.push(Vector3(0, 0.74, -0.40), 0.0, -0.8)
	s.cone(Vector3.ZERO, 0.03, 0.12, coat, Shapes.MATTE, 0.0, 4, 0.0, false)
	s.pop()
	_legs(s, 0.42, 0.11, 0.24, -0.26, 0.032, coat, Shapes.paint("#2f2a28"))
	return s.commit()


## A sea gull with long wings.
static func gull() -> ArrayMesh:
	var s := Shapes.new()
	var white := Shapes.paint("#f4efe4")
	var grey := Shapes.paint("#a9b8c0")
	s.ball(Vector3.ZERO, Vector3(0.10, 0.09, 0.26), white, Shapes.MATTE, 0.0, 7, 4)
	s.ball(Vector3(0, 0.05, 0.22), Vector3(0.07, 0.07, 0.08), white, Shapes.MATTE, 0.0, 6, 4)
	s.cone(Vector3(0, 0.04, 0.29), 0.02, 0.07, Shapes.paint("#ebbf73"), Shapes.MATTE, 0.0, 3, 0.0, false)
	for side: float in [-1.0, 1.0]:
		var wing := [Vector3(side * 0.05, 0.02, 0.10), Vector3(side * 0.42, 0.03, 0.02), Vector3(side * 0.75, 0.0, -0.10), Vector3(side * 0.05, 0.02, -0.10)]
		s.quad(wing[0], wing[1], wing[2], wing[3], grey, Shapes.WING, side)
		s.quad(wing[3], wing[2], wing[1], wing[0], white, Shapes.WING, side)
	return s.commit()


## A big dark bird of the mountains, for circling high over the peak.
static func eagle() -> ArrayMesh:
	var s := Shapes.new()
	var brown := Shapes.paint("#6a4a36")
	s.ball(Vector3.ZERO, Vector3(0.22, 0.18, 0.55), brown, Shapes.MATTE, 0.0, 7, 4)
	s.ball(Vector3(0, 0.08, 0.5), Vector3(0.13, 0.13, 0.15), Shapes.paint("#f0e0bf"), Shapes.MATTE, 0.0, 6, 4)
	for side: float in [-1.0, 1.0]:
		var wing := [Vector3(side * 0.1, 0.03, 0.22), Vector3(side * 1.1, 0.05, 0.1), Vector3(side * 1.6, 0.0, -0.2), Vector3(side * 0.1, 0.03, -0.25)]
		s.quad(wing[0], wing[1], wing[2], wing[3], brown, Shapes.WING, side)
		s.quad(wing[3], wing[2], wing[1], wing[0], brown, Shapes.WING, side)
	return s.commit()


## A parrot, for the flocks over the jungle.
static func parrot() -> ArrayMesh:
	var s := Shapes.new()
	var green := Shapes.paint("#4f9a5a")
	s.ball(Vector3.ZERO, Vector3(0.09, 0.09, 0.22), green, Shapes.MATTE, 0.0, 6, 4)
	s.cone(Vector3(0, 0.0, 0.2), 0.04, 0.08, Shapes.paint("#b84a36"), Shapes.MATTE, 0.0, 3, 0.0, false)
	for side: float in [-1.0, 1.0]:
		var wing := [Vector3(side * 0.04, 0.02, 0.08), Vector3(side * 0.32, 0.02, 0.0), Vector3(side * 0.40, 0.0, -0.12), Vector3(side * 0.04, 0.02, -0.08)]
		s.quad(wing[0], wing[1], wing[2], wing[3], green, Shapes.WING, side)
		s.quad(wing[3], wing[2], wing[1], wing[0], Shapes.paint("#ebbf73"), Shapes.WING, side)
	return s.commit()


## A butterfly. Two coats of paint, so a flock is never one colour.
static func butterfly() -> ArrayMesh:
	var s := Shapes.new()
	s.box(Vector3.ZERO, Vector3(0.012, 0.012, 0.07), Shapes.paint("#3a2f2a"))
	for side: float in [-1.0, 1.0]:
		var top := Shapes.paint("#ebbf73")
		var under := Shapes.paint("#db8a57")
		var wing := [Vector3(side * 0.005, 0, 0.03), Vector3(side * 0.07, 0, 0.06), Vector3(side * 0.08, 0, -0.03), Vector3(side * 0.005, 0, -0.03)]
		s.quad(wing[0], wing[1], wing[2], wing[3], top, Shapes.WING, side)
		s.quad(wing[3], wing[2], wing[1], wing[0], under, Shapes.WING, side)
	return s.commit()


## A dolphin, facing +Z, for the leaps off the pier.
static func dolphin() -> ArrayMesh:
	var s := Shapes.new()
	var back := Shapes.paint("#5f7f90")
	var belly := Shapes.paint("#d9e2e4")
	s.ball(Vector3.ZERO, Vector3(0.34, 0.36, 1.25), back, Shapes.GLOSS, 0.0, 10, 6)
	s.ball(Vector3(0, -0.10, 0.1), Vector3(0.26, 0.24, 1.0), belly, Shapes.GLOSS, 0.0, 8, 5)
	s.cone(Vector3(0, -0.02, 1.15), 0.10, 0.42, back, Shapes.GLOSS, 0.0, 6, 0.0, false)
	s.push(Vector3(0, -0.02, 1.2), 0.0, PI * 0.5)
	s.cone(Vector3.ZERO, 0.09, 0.32, back, Shapes.GLOSS, 0.0, 6, 0.4, true)
	s.pop()
	s.tri(Vector3(0, 0.30, 0.2), Vector3(0, 0.75, -0.25), Vector3(0, 0.30, -0.35), back, Shapes.GLOSS)
	s.tri(Vector3(0, 0.30, -0.35), Vector3(0, 0.75, -0.25), Vector3(0, 0.30, 0.2), back, Shapes.GLOSS)
	for side: float in [-1.0, 1.0]:
		s.tri(Vector3(0, 0, -1.15), Vector3(side * 0.55, 0.0, -1.55), Vector3(side * 0.15, 0.0, -1.35), back, Shapes.GLOSS)
		s.tri(Vector3(side * 0.15, 0.0, -1.35), Vector3(side * 0.55, 0.0, -1.55), Vector3(0, 0, -1.15), back, Shapes.GLOSS)
	return s.commit()


## A whale's back and its tail. Most of it stays under the water.
static func whale() -> ArrayMesh:
	var s := Shapes.new()
	var slate := Shapes.paint("#4f6878")
	s.ball(Vector3(0, -0.6, 0), Vector3(2.2, 1.6, 7.5), slate, Shapes.GLOSS, 0.0, 12, 7)
	s.tri(Vector3(0, 0.9, -2.5), Vector3(0, 1.6, -3.5), Vector3(0, 0.9, -3.8), slate, Shapes.GLOSS)
	s.tri(Vector3(0, 0.9, -3.8), Vector3(0, 1.6, -3.5), Vector3(0, 0.9, -2.5), slate, Shapes.GLOSS)
	return s.commit()


static func fluke() -> ArrayMesh:
	var s := Shapes.new()
	var slate := Shapes.paint("#4f6878")
	s.cone(Vector3(0, -1.0, 0), 0.6, 2.6, slate, Shapes.GLOSS, 0.0, 7, 0.4, false)
	for side: float in [-1.0, 1.0]:
		s.tri(Vector3(0, 1.6, 0), Vector3(side * 2.6, 2.6, -0.3), Vector3(side * 0.9, 1.9, 0), slate, Shapes.GLOSS)
		s.tri(Vector3(side * 0.9, 1.9, 0), Vector3(side * 2.6, 2.6, -0.3), Vector3(0, 1.6, 0), slate, Shapes.GLOSS)
	return s.commit()


## A hot air balloon in printed stripes.
static func balloon() -> ArrayMesh:
	var s := Shapes.new()
	var stripes := ["#b84a36", "#ebbf73", "#408580", "#f0e0bf"]
	var segs := 16
	var rings := 9
	var radius := func(v: float) -> float: return sin(v) * (1.0 - 0.35 * smoothstep(1.6, PI, v)) * 6.0
	for j in rings:
		var v0 := PI * j / rings
		var v1 := PI * (j + 1) / rings
		for i in segs:
			var u0 := TAU * i / segs
			var u1 := TAU * (i + 1) / segs
			var color := Shapes.paint(stripes[i % stripes.size()], 0.95 if j < rings - 2 else 0.8)
			var p := func(u: float, v: float) -> Vector3: return Vector3(cos(u) * radius.call(v), 12.0 + cos(v) * 6.5, sin(u) * radius.call(v))
			var a: Vector3 = p.call(u0, v0)
			var b: Vector3 = p.call(u1, v0)
			var c: Vector3 = p.call(u1, v1)
			var d: Vector3 = p.call(u0, v1)
			s.smooth_tri(a, c, b, (a - Vector3(0, 12, 0)).normalized(), (c - Vector3(0, 12, 0)).normalized(), (b - Vector3(0, 12, 0)).normalized(), color, Shapes.CLOTH, 0.25)
			s.smooth_tri(a, d, c, (a - Vector3(0, 12, 0)).normalized(), (d - Vector3(0, 12, 0)).normalized(), (c - Vector3(0, 12, 0)).normalized(), color, Shapes.CLOTH, 0.25)
	s.box(Vector3(0, 1.2, 0), Vector3(1.6, 1.2, 1.6), Shapes.paint("#9a6a44"))
	for x: float in [-0.7, 0.7]:
		for z: float in [-0.7, 0.7]:
			s.box(Vector3(x * 1.6, 3.6, z * 1.6), Vector3(0.05, 4.2, 0.05), Shapes.paint("#5a4636"))
	return s.commit()


## A passenger plane, high up, small and pale.
static func plane() -> ArrayMesh:
	var s := Shapes.new()
	var body := Shapes.paint("#f6f0e4")
	s.ball(Vector3.ZERO, Vector3(1.6, 1.6, 14.0), body, Shapes.GLOSS, 0.0, 8, 5)
	s.quad(Vector3(-15, 0, -1), Vector3(15, 0, -1), Vector3(2, 0, 4), Vector3(-2, 0, 4), body, Shapes.GLOSS)
	s.quad(Vector3(-2, 0, 4), Vector3(2, 0, 4), Vector3(15, 0, -1), Vector3(-15, 0, -1), body, Shapes.GLOSS)
	s.tri(Vector3(0, 0, -10), Vector3(0, 5, -14), Vector3(0, 0, -14), Shapes.paint("#b84a36"), Shapes.GLOSS)
	s.tri(Vector3(0, 0, -14), Vector3(0, 5, -14), Vector3(0, 0, -10), Shapes.paint("#b84a36"), Shapes.GLOSS)
	s.quad(Vector3(-5, 0, -13), Vector3(5, 0, -13), Vector3(1, 0, -10), Vector3(-1, 0, -10), body, Shapes.GLOSS)
	s.quad(Vector3(-1, 0, -10), Vector3(1, 0, -10), Vector3(5, 0, -13), Vector3(-5, 0, -13), body, Shapes.GLOSS)
	return s.commit()


## The trail a plane leaves: two long soft strokes of paper, wider and fainter behind.
static func contrail() -> ArrayMesh:
	var s := Shapes.new()
	for side: float in [-8.0, 8.0]:
		for i in 12:
			var z0 := -14.0 - i * 40.0
			var w0 := 0.8 + i * 0.35
			var w1 := 0.8 + (i + 1) * 0.35
			var fade := Shapes.paint("#f4ecdc")
			s.quad(Vector3(side - w0, 0, z0), Vector3(side + w0, 0, z0), Vector3(side + w1, 0, z0 - 40.0), Vector3(side - w1, 0, z0 - 40.0), fade)
			s.quad(Vector3(side - w1, 0, z0 - 40.0), Vector3(side + w1, 0, z0 - 40.0), Vector3(side + w0, 0, z0), Vector3(side - w0, 0, z0), fade)
	return s.commit()


## A puff of spray or smoke.
static func puff() -> ArrayMesh:
	var s := Shapes.new()
	s.ball(Vector3.ZERO, Vector3.ONE, Shapes.paint("#f2f0ea"), Shapes.MATTE, 0.0, 9, 6)
	return s.commit()
