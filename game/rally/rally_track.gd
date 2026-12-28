class_name RallyTrack
extends Node3D
## Builds one rally level from data/rally.json and keeps its moving parts going.
## Everything happens in one plane: x is along the track, y is up, metres. See docs/RALLY.md for every piece.

const DEPTH := 3.2
const SOLID := 1
const LOOSE := 4
const PAINTS := {
	"coral": ["#c0583f", "#eed8b0"], "marigold": ["#d6a257", "#f0e0bd"], "teal": ["#3f857f", "#ecdfb8"], "rose": ["#c97766", "#eed7c0"],
	"iris": ["#6a8492", "#ebdcba"], "leaf": ["#76894c", "#e9e1ba"], "sky": ["#6b99ab", "#eadfbc"], "brick": ["#a8503a", "#ebcda2"],
}

var data := {}
var clock := 0.0
var with_looks := true

var _movers: Array[Dictionary] = []
var _areas: Array[Dictionary] = []


static func create(level: Dictionary, looks := true) -> RallyTrack:
	var track := RallyTrack.new()
	track.data = level
	track.with_looks = looks
	return track


func _ready() -> void:
	for piece: Dictionary in data["pieces"]:
		var kind := String(piece["t"])
		assert(has_method("_make_" + kind), "Unknown rally piece: " + kind)
		call("_make_" + kind, piece)
	if with_looks:
		var goal: Array = data["finish"]
		_model(self, "rally_finish", Vector3(goal[0], goal[1], 0))


func start() -> Vector3:
	return Vector3(data["start"][0], data["start"][1], 0)


## The lowest solid point. Falling well under it ends the run.
func floor_height() -> float:
	var low := 1e9
	for piece: Dictionary in data["pieces"]:
		if piece["t"] == "ground":
			for p: Array in piece["p"]:
				low = minf(low, p[1])
	return low


func _physics_process(delta: float) -> void:
	clock += delta
	for mover in _movers:
		(mover["body"] as Node3D).transform = (mover["path"] as Callable).call(clock)
	for area in _areas:
		var strength := (area["when"] as Callable).call(clock) as float
		if area.has("show"):
			(area["show"] as Callable).call(strength)
		if strength <= 0.0:
			continue
		for body: Node3D in (area["zone"] as Area3D).get_overlapping_bodies():
			if body is RigidBody3D:
				(area["push"] as Callable).call(body, strength, delta)


# ---- solid ground ----------------------------------------------------------------

## {"t": "ground", "p": [[x, y], ...], "c": paint, "h": thickness} A slab that follows the points, left to right.
func _make_ground(piece: Dictionary) -> void:
	var points := PackedVector2Array()
	for p: Array in piece["p"]:
		points.append(Vector2(p[0], p[1]))
	var thick := float(piece.get("h", 1.3))
	var body := StaticBody3D.new()
	body.collision_layer = SOLID
	body.collision_mask = 0
	body.physics_material_override = RallyCar._surface(float(piece.get("grip", 0.9)), 0.0)
	var faces := PackedVector3Array()
	var ring := PackedVector2Array(points)
	for i in range(points.size() - 1, -1, -1):
		ring.append(points[i] - Vector2(0, thick))
	for i in ring.size():
		var a := ring[i]
		var b := ring[(i + 1) % ring.size()]
		if a.distance_to(b) < 0.0001:
			continue
		var z := DEPTH * 0.5
		faces.append_array([Vector3(a.x, a.y, -z), Vector3(b.x, b.y, -z), Vector3(b.x, b.y, z), Vector3(a.x, a.y, -z), Vector3(b.x, b.y, z), Vector3(a.x, a.y, z)])
	var solid := ConcavePolygonShape3D.new()
	solid.backface_collision = true
	solid.set_faces(faces)
	_shape(body, solid)
	add_child(body)
	if with_looks:
		_look(body, RallyPaint.slab(points, thick, DEPTH, PAINTS[piece.get("c", "coral")]))


# ---- loose things ------------------------------------------------------------------

## {"t": "crate", "x", "y", "w", "h", "m": weight, "look": "red|teal|gold"} Bottom centre at x, y.
func _make_crate(piece: Dictionary) -> void:
	var size := Vector2(piece.get("w", 1.0), piece.get("h", 1.0))
	var body := _loose(piece, Vector3(piece["x"], float(piece["y"]) + size.y * 0.5, 0), size.x * size.y * 9.0)
	var box := BoxShape3D.new()
	box.size = Vector3(size.x, size.y, 2.0)
	box.margin = 0.02
	_shape(body, box)
	if with_looks:
		_model(body, "rally_crate_" + String(piece.get("look", "red")), Vector3(0, -size.y * 0.5, 0), Vector3(size.x, size.y, 1.0))


## {"t": "stack", "x", "y", "cols", "rows", "s": size, "look"} A wall of crates.
func _make_stack(piece: Dictionary) -> void:
	var s := float(piece.get("s", 1.0))
	var looks: Array = piece.get("looks", ["red", "teal", "gold"])
	for row in int(piece["rows"]):
		for col in int(piece["cols"]):
			_make_crate({"x": float(piece["x"]) + col * s, "y": float(piece["y"]) + row * s, "w": s * 0.99, "h": s, "m": piece.get("m", s * s * 9.0), "look": looks[(row + col) % looks.size()]})


## {"t": "matka", "x", "y", "r"} A clay pot. {"t": "laddoo", "x", "y", "r", "m"} A sweet you can roll. Bottom at y.
func _make_matka(piece: Dictionary) -> void:
	_ball(piece, "rally_matka", 5.0)


func _make_laddoo(piece: Dictionary) -> void:
	_ball(piece, "rally_laddoo", 10.0)


func _ball(piece: Dictionary, model: String, density: float) -> void:
	var r := float(piece.get("r", 0.5))
	var body := _loose(piece, Vector3(piece["x"], float(piece["y"]) + r, 0), PI * r * r * density)
	body.angular_damp = 0.3
	body.linear_velocity.x = float(piece.get("vx", 0.0))
	var ball := SphereShape3D.new()
	ball.radius = r
	_shape(body, ball)
	if with_looks:
		_model(body, model, Vector3.ZERO, Vector3.ONE * r)


## {"t": "plank", "x", "y", "w"} A loose plank, middle at x, underside at y.
func _make_plank(piece: Dictionary) -> void:
	_plank(piece, Vector3(piece["x"], float(piece["y"]) + 0.12, 0), float(piece["w"]))


func _plank(piece: Dictionary, at: Vector3, width: float, biscuits := false) -> RigidBody3D:
	var body := _loose(piece, at, width * 5.0)
	body.physics_material_override = RallyCar._surface(0.9, 0.0)
	var box := BoxShape3D.new()
	box.size = Vector3(width, 0.24, 2.6)
	box.margin = 0.02
	_shape(body, box)
	if with_looks:
		if biscuits:
			var n := maxi(1, roundi(width))
			for i in n:
				_model(body, "rally_biscuit", Vector3((i + 0.5) * width / n - width * 0.5, 0, 0), Vector3(width / n, 1, 1))
		else:
			_model(body, "rally_plank", Vector3.ZERO, Vector3(width, 1, 1))
	return body


## {"t": "seesaw", "x", "y", "w", "tilt": degrees, "m"} A plank that turns around its middle.
func _make_seesaw(piece: Dictionary) -> void:
	var at := Vector3(piece["x"], piece["y"], 0)
	var body := _plank(piece, at, float(piece["w"]))
	body.rotation.z = deg_to_rad(float(piece.get("tilt", 0.0)))
	body.angular_damp = float(piece.get("damp", 0.8))
	_pin(null, body, at)
	# Small stops under both ends, so that it tips and does not spin.
	var reach := float(piece["w"]) * 0.44
	var tilt := deg_to_rad(maxf(4.0, absf(float(piece.get("tilt", 0.0)))))
	var stops := StaticBody3D.new()
	stops.collision_layer = SOLID
	for side: float in [-1.0, 1.0]:
		var block := BoxShape3D.new()
		block.size = Vector3(0.3, 0.3, 2.0)
		_shape(stops, block, Transform3D(Basis.IDENTITY, at + Vector3(side * reach, -reach * sin(tilt) - 0.12 - 0.17, 0)))
	add_child(stops)
	if with_looks:
		_model(self, "rally_pivot", at)


## {"t": "bridge", "x", "y", "w", "n": planks} A rope bridge from x to x + w.
func _make_bridge(piece: Dictionary) -> void:
	var n := int(piece.get("n", 8))
	var step := float(piece["w"]) / n
	var last: RigidBody3D = null
	for i in n:
		var centre := Vector3(float(piece["x"]) + step * (i + 0.5), piece["y"], 0)
		var body := _plank({"m": piece.get("m", step * 9.0)}, centre, step * 0.96)
		body.linear_damp = 0.5
		body.angular_damp = 1.5
		_pin(last, body, centre - Vector3(step * 0.5, 0, 0))
		last = body
	_pin(last, null, Vector3(float(piece["x"]) + float(piece["w"]), piece["y"], 0))


## {"t": "crumble", "x", "y", "w", "wait": seconds} A platform that falls soon after it is touched.
func _make_crumble(piece: Dictionary) -> void:
	var width := float(piece["w"])
	var body := _plank({"m": width * 20.0}, Vector3(float(piece["x"]) + width * 0.5, float(piece["y"]) - 0.12, 0), width, true)
	body.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	body.freeze = true
	var touched := [-1.0]
	var zone := _zone(Vector3(float(piece["x"]) + width * 0.5, float(piece["y"]) + 0.15, 0), Vector2(width, 0.4))
	_areas.append({"zone": zone, "when": func(t: float) -> float:
		if touched[0] >= 0.0 and t - touched[0] > float(piece.get("wait", 0.35)) and body.freeze:
			body.freeze = false
		return 1.0, "push": func(who: RigidBody3D, _s: float, _d: float) -> void:
			if touched[0] < 0.0 and who.get_parent() is RallyCar:
				touched[0] = clock})


# ---- moving parts ------------------------------------------------------------------

## {"t": "lift", "x", "y", "w", "to": [dx, dy], "s": seconds there and back, "o": where in the cycle it starts, 0 to 1}
func _make_lift(piece: Dictionary) -> void:
	var width := float(piece["w"])
	var home := Vector3(float(piece["x"]) + width * 0.5, float(piece["y"]) - 0.25, 0)
	var way := Vector3(piece["to"][0], piece["to"][1], 0)
	var body := AnimatableBody3D.new()
	_kinematic(body)
	var box := BoxShape3D.new()
	box.size = Vector3(width, 0.5, DEPTH)
	_shape(body, box)
	if with_looks:
		_look(body, RallyPaint.slab(PackedVector2Array([Vector2(-width * 0.5, 0.25), Vector2(width * 0.5, 0.25)]), 0.5, DEPTH, PAINTS[piece.get("c", "marigold")]))
	_move(body, func(t: float) -> Transform3D:
		# Rests a little at both ends.
		var k := 0.5 - 0.5 * cos(TAU * (t / float(piece.get("s", 5.0)) + float(piece.get("o", 0.0))))
		return Transform3D(Basis.IDENTITY, home + way * smoothstep(0.08, 0.92, k)))


## {"t": "spin", "x", "y", "r", "arms", "s": turns per second, "o"} Turning planks. Negative s turns with the car.
func _make_spin(piece: Dictionary) -> void:
	var r := float(piece["r"])
	var arms := int(piece.get("arms", 4))
	var body := AnimatableBody3D.new()
	_kinematic(body)
	for i in arms:
		var arm := BoxShape3D.new()
		arm.size = Vector3(r, 0.3, DEPTH - 0.4)
		var turned := Basis(Vector3.BACK, TAU * i / arms)
		_shape(body, arm, Transform3D(turned, turned * Vector3(r * 0.5, 0, 0)))
		if with_looks:
			var look := _model(body, "rally_plank", Vector3.ZERO)
			look.transform = Transform3D(turned * Basis.from_scale(Vector3(r, 1.25, 1.05)), turned * Vector3(r * 0.5, 0, 0))
	if with_looks:
		_model(body, "rally_hub", Vector3.ZERO)
	var at := Vector3(piece["x"], piece["y"], 0)
	_move(body, func(t: float) -> Transform3D: return Transform3D(Basis(Vector3.BACK, TAU * (t * float(piece.get("s", 0.2)) + float(piece.get("o", 0.0)))), at))


## {"t": "bell", "x", "y", "len", "swing": degrees, "s": seconds, "o", "r"} A heavy temple bell on a rope. x, y is where it hangs from.
func _make_bell(piece: Dictionary) -> void:
	var length := float(piece["len"])
	var r := float(piece.get("r", 0.9))
	var body := AnimatableBody3D.new()
	_kinematic(body)
	var ball := SphereShape3D.new()
	ball.radius = r
	_shape(body, ball, Transform3D(Basis.IDENTITY, Vector3(0, -length, 0)))
	if with_looks:
		_model(body, "rally_bell", Vector3(0, -length, 0), Vector3.ONE * r)
		_model(body, "rally_rope", Vector3.ZERO, Vector3(1, length - r * 0.6, 1))
		_model(self, "rally_beam", Vector3(piece["x"], piece["y"], 0))
	var at := Vector3(piece["x"], piece["y"], 0)
	_move(body, func(t: float) -> Transform3D: return Transform3D(Basis(Vector3.BACK, deg_to_rad(float(piece.get("swing", 55.0))) * sin(TAU * (t / float(piece.get("s", 3.0)) + float(piece.get("o", 0.0))))), at))


# ---- pushes ------------------------------------------------------------------------

## {"t": "tabla", "x", "y", "v": speed up, "w"} A drum that throws you into the air.
func _make_tabla(piece: Dictionary) -> void:
	var width := float(piece.get("w", 2.0))
	var zone := _zone(Vector3(piece["x"], float(piece["y"]) + 0.35, 0), Vector2(width, 0.7))
	var look: Node3D = _model(self, "rally_tabla", Vector3(piece["x"], piece["y"], 0), Vector3(width * 0.5, 1, 1)) if with_looks else null
	var last := [-9.0]
	_areas.append({"zone": zone, "when": func(_t: float) -> float: return 1.0, "push": func(body: RigidBody3D, _s: float, _d: float) -> void:
		var car := body.get_parent() as RallyCar
		if car == null:
			body.linear_velocity.y = maxf(body.linear_velocity.y, float(piece["v"]))
		elif clock - last[0] > 0.5:
			last[0] = clock
			car.kick(Vector3(0, float(piece["v"]), 0))
			if look:
				Sfx.play("tabla", -3.0, 1.0, 0.06)
				var tween := look.create_tween()
				tween.tween_property(look, "scale:y", 0.55, 0.05)
				tween.tween_property(look, "scale:y", 1.0, 0.35).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)})


## {"t": "mirchi", "x", "y", "w", "v": top speed} Chillies on the road. Very fast, very suddenly.
func _make_mirchi(piece: Dictionary) -> void:
	var width := float(piece.get("w", 3.0))
	var zone := _zone(Vector3(float(piece["x"]) + width * 0.5, float(piece["y"]) + 0.6, 0), Vector2(width, 1.2))
	if with_looks:
		for i in maxi(1, int(width)):
			_model(self, "rally_mirchi", Vector3(float(piece["x"]) + 0.5 + i, piece["y"], 0))
	_areas.append({"zone": zone, "when": func(_t: float) -> float: return 1.0, "push": func(body: RigidBody3D, _s: float, d: float) -> void:
		var car := body.get_parent() as RallyCar
		if car and body == car.chassis:
			car.hurry(float(piece.get("v", 22.0)), d)})


## {"t": "steam", "x", "y", "w", "h", "f": lift, 1 floats, "on", "off": seconds, "o"} A pressure cooker letting off steam.
func _make_steam(piece: Dictionary) -> void:
	var width := float(piece.get("w", 2.0))
	var height := float(piece.get("h", 6.0))
	var at := Vector3(piece["x"], piece["y"], 0)
	var zone := _zone(at + Vector3(0, height * 0.5, 0), Vector2(width, height))
	var on := float(piece.get("on", 1.0))
	var cycle := on + float(piece.get("off", 0.0))
	var puff: Node3D = null
	if with_looks:
		_model(self, "rally_cooker", at, Vector3(width * 0.5, 1, 1))
		puff = _model(self, "rally_steam", at + Vector3(0, 0.6, 0), Vector3(width * 0.5, height / 6.0, 1))
	_areas.append({"zone": zone, "when": func(t: float) -> float: return 1.0 if fposmod(t + float(piece.get("o", 0.0)), cycle) < on else 0.0,
		"push": func(body: RigidBody3D, _s: float, d: float) -> void:
			var fade := clampf(1.3 - (body.global_position.y - global_position.y - at.y) / height, 0.0, 1.0)
			body.linear_velocity.y += Rally.GRAVITY * float(piece.get("f", 2.0)) * fade * d,
		"show": func(strength: float) -> void:
			if puff:
				puff.scale.y = move_toward(puff.scale.y, height / 6.0 if strength > 0.0 else 0.02, 0.09)})


## {"t": "sign", "x", "y", "text"} Words on a board beside the track.
func _make_sign(piece: Dictionary) -> void:
	if not with_looks:
		return
	_model(self, "rally_sign", Vector3(piece["x"], piece["y"], -1.1))
	var words := Label3D.new()
	words.text = piece["text"]
	words.font = Ui.display_font()
	words.font_size = 96
	words.pixel_size = 0.0052
	words.outline_size = 0
	words.modulate = Ui.INK
	words.position = Vector3(piece["x"], float(piece["y"]) + 2.02, -0.98)
	add_child(words)


# ---- helpers -----------------------------------------------------------------------

func _shape(body: CollisionObject3D, solid: Shape3D, at := Transform3D.IDENTITY) -> void:
	var node := CollisionShape3D.new()
	node.shape = solid
	node.transform = at
	body.add_child(node)


func _loose(piece: Dictionary, at: Vector3, weight: float) -> RigidBody3D:
	var body := RigidBody3D.new()
	body.mass = maxf(0.5, float(piece.get("m", weight)))
	body.axis_lock_linear_z = true
	body.axis_lock_angular_x = true
	body.axis_lock_angular_y = true
	body.collision_layer = LOOSE
	body.collision_mask = SOLID | 2 | LOOSE
	body.physics_material_override = RallyCar._surface(0.7, 0.05)
	body.position = at
	add_child(body)
	return body


func _kinematic(body: AnimatableBody3D) -> void:
	body.sync_to_physics = false
	body.collision_layer = SOLID
	body.collision_mask = 0
	body.physics_material_override = RallyCar._surface(0.9, 0.0)


## Give a body a path over time. It has to be in place before physics sees it, or it flies in from the origin.
func _move(body: AnimatableBody3D, path: Callable) -> void:
	body.transform = path.call(clock)
	add_child(body)
	_movers.append({"body": body, "path": path})


func _zone(at: Vector3, size: Vector2) -> Area3D:
	var area := Area3D.new()
	area.collision_layer = 0
	area.collision_mask = 2 | LOOSE
	area.monitorable = false
	area.position = at
	var box := BoxShape3D.new()
	box.size = Vector3(size.x, size.y, DEPTH)
	_shape(area, box)
	add_child(area)
	return area


## Join two bodies, or a body and the world, so that they can only turn around a point.
func _pin(a: RigidBody3D, b: RigidBody3D, at: Vector3) -> void:
	var joint := HingeJoint3D.new()
	joint.position = at
	add_child(joint)
	if a:
		joint.node_a = joint.get_path_to(a)
	if b:
		joint.node_b = joint.get_path_to(b)


func _model(parent: Node3D, model: String, at: Vector3, size := Vector3.ONE) -> Node3D:
	var node := City.scene(model)
	node.position = at
	node.scale = size
	parent.add_child(node)
	return node


func _look(parent: Node3D, mesh: Mesh) -> void:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	parent.add_child(node)
