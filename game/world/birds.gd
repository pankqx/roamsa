class_name Birds
extends Node3D
## Pigeons that peck about in the squares and take off when someone runs at them.

const HOMES := [Vector3(14, 0.15, 14), Vector3(-15, 0.15, -12), Vector3(44, 0.17, 47), Vector3(-12, 0.15, 101)]
const PER_FLOCK := 9
const SHY := 5.0

var player: Player

var _birds: Array = []
var _now := 0.0


class Bird:
	var node: Node3D
	var home := Vector3.ZERO
	var velocity := Vector3.ZERO
	var flying := 0.0
	var phase := 0.0
	var wings: Array[Node3D] = []


func _ready() -> void:
	var body := City.mesh("pigeon")
	var wing := City.mesh("pigeon_wing")
	for home: Vector3 in HOMES:
		for i in PER_FLOCK:
			var bird := Bird.new()
			bird.home = home + Vector3(randf_range(-3.2, 3.2), 0, randf_range(-3.2, 3.2))
			bird.phase = randf() * 10.0
			bird.node = Node3D.new()
			bird.node.position = bird.home
			bird.node.rotation.y = randf() * TAU
			add_child(bird.node)
			var mesh := MeshInstance3D.new()
			mesh.mesh = body
			mesh.visibility_range_end = 60.0
			bird.node.add_child(mesh)
			for side: float in [-1.0, 1.0]:
				var w := MeshInstance3D.new()
				w.mesh = wing
				w.visibility_range_end = 36.0
				w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				w.scale.x = side
				w.position = Vector3(side * 0.05, 0.17, 0)
				bird.node.add_child(w)
				bird.wings.append(w)
			_birds.append(bird)


func _physics_process(delta: float) -> void:
	if player == null:
		return
	var threat := player.global_position
	var scary := SHY if player.speed() > 5.5 or player.mode == Player.Mode.RIDING else SHY * 0.42
	_now += delta
	var now := _now
	for bird: Bird in _birds:
		var node := bird.node
		var offset := node.position - threat
		if offset.length_squared() > 8000.0:
			continue
		if bird.flying <= 0.0:
			if Vector2(offset.x, offset.z).length() < scary and absf(offset.y) < 3.0:
				bird.flying = randf_range(4.0, 7.0)
				var away := Vector3(offset.x, 0, offset.z).normalized().rotated(Vector3.UP, randf_range(-0.7, 0.7))
				bird.velocity = away * randf_range(4.0, 7.0) + Vector3(0, randf_range(4.0, 6.0), 0)
				if randf() < 0.3:
					Sfx.play("flap", -10.0, 1.0, 0.15)
			else:
				# Peck, and hop a little.
				var beat := fposmod(now * 1.3 + bird.phase, 4.0)
				node.rotation.x = -0.75 * maxf(0.0, sin(beat * 9.0)) if beat < 1.4 else 0.0
				if beat > 3.2 and beat < 3.4:
					node.position += -node.global_basis.z * delta * 0.9
					node.rotation.y += delta * sin(bird.phase * 7.0) * 6.0
			for wing in bird.wings:
				wing.rotation.z = lerpf(wing.rotation.z, 1.25 * signf(wing.scale.x), 0.2)
			continue
		bird.flying -= delta
		if bird.flying > 1.6:
			bird.velocity.y = lerpf(bird.velocity.y, 0.6, delta * 0.9)
			bird.velocity = bird.velocity.rotated(Vector3.UP, sin(bird.phase) * delta * 0.7)
		else:
			# Glide home.
			var back := bird.home - node.position
			bird.velocity = bird.velocity.lerp(back.normalized() * clampf(back.length() * 1.5, 1.0, 11.0), delta * 4.0)
			bird.flying = maxf(bird.flying, 0.2)
			if back.length() < 0.35:
				node.position = bird.home
				node.rotation.x = 0.0
				bird.flying = 0.0
		node.position += bird.velocity * delta
		if bird.velocity.length() > 0.3 and bird.flying > 0.0:
			node.rotation.y = lerp_angle(node.rotation.y, atan2(-bird.velocity.x, -bird.velocity.z), delta * 8.0)
		var flap := sin(now * 26.0 + bird.phase * 5.0) * 0.95
		for wing in bird.wings:
			wing.rotation.z = flap * signf(wing.scale.x)
