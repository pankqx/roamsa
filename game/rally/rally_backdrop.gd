class_name RallyBackdrop
extends Node3D
## The sea behind the track, with islands of ROAMSA standing in it.

const WATER := -9.0

## x, z, island size, then what stands on it: [model, x, z, turn, size]
const ISLES := [
	[-34, -46, 1.6, [["haveli_rose", 0, -2, 0, 0.55], ["palm", -8, 5, 0, 1.0], ["palm", 9, 4, 80, 0.9]]],
	[14, -92, 2.2, [["spire", 0, 0, 0, 0.9]]],
	[46, -44, 1.3, [["palm", -4, 2, 10, 1.1], ["palm", 3, 4, 130, 1.3], ["pavilion", 0, -3, 0, 1.0]]],
	[88, -78, 2.4, [["tower_violet", -6, 0, 20, 0.8], ["tower_glass", 9, -4, -10, 0.9], ["tree_gulmohar", -2, 13, 0, 1.5]]],
	[130, -48, 1.4, [["tree_jacaranda", -5, 3, 0, 1.4], ["tree_round", 4, 1, 60, 1.5], ["tree_deep", 0, -5, 90, 1.6]]],
	[168, -90, 2.2, [["cinema", 0, 0, 0, 0.9], ["palm", 14, 9, 0, 1.3]]],
	[206, -50, 1.5, [["palm", -5, 4, 40, 1.2], ["palm", 6, 2, 220, 1.0], ["tree_gulmohar", 0, -3, 0, 1.6]]],
	[246, -84, 2.3, [["tower_sunset", 0, 0, 15, 0.9], ["tower_leaf", 13, -8, -20, 0.7]]],
	[290, -52, 1.5, [["pavilion", 0, 0, 0, 1.3], ["palm", -8, 3, 0, 1.1]]],
]

const LONG := 340.0  ## The islands repeat after this many metres.

var _isles: Array = []  ## [node, home x]
var _sea: MeshInstance3D
var _kites: Array[Node3D] = []
var _now := 0.0


func _ready() -> void:
	_sea = MeshInstance3D.new()
	_sea.mesh = City.sea_mesh(0.05)
	var material := ShaderMaterial.new()
	material.shader = preload("res://world/shaders/water.gdshader")
	_sea.material_override = material
	_sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sea.extra_cull_margin = 400.0
	add_child(_sea)
	for isle: Array in ISLES:
		var group := Node3D.new()
		group.position = Vector3(isle[0], WATER, isle[1])
		add_child(group)
		_isles.append([group, float(isle[0])])
		var ground := _put("rally_isle", Vector3.ZERO, 0.0, isle[2], group)
		ground.scale.y *= 0.8
		for thing: Array in isle[3]:
			var out := Vector2(thing[1], thing[2]).length() / float(isle[2])
			_put(thing[0], Vector3(thing[1], 0.8 * float(isle[2]) * lerpf(3.4, 1.5, clampf(out / 8.0, 0.0, 1.0)), thing[2]), thing[3], thing[4], group)
	for i in 9:
		var kite := _put("kite", Vector3(i * 34.0 - 10.0, 12.0 + 5.0 * sin(i * 2.1), -22.0 - 9.0 * fmod(i * 1.7, 3.0)), 0.0, 1.7)
		_kites.append(kite)
	for i in 5:
		_put("boat", Vector3(i * 66.0 + 8.0, WATER + 0.1, -26.0 - 6.0 * (i % 2)), 90.0 + i * 30.0, 1.4)


## Every level looks out on a different part of the sea.
func arrange(level: int) -> void:
	for isle: Array in _isles:
		(isle[0] as Node3D).position.x = wrapf(float(isle[1]) - level * 83.0, -60.0, LONG - 60.0)


func _put(model: String, at: Vector3, turn: float, size: float, on: Node3D = self) -> Node3D:
	# Buildings out at sea are never seen up close, so the light version will do.
	var light := model + "_far"
	var node := City.scene(light if ResourceLoader.exists(City.MODELS % light) else model)
	node.position = at
	node.rotation.y = deg_to_rad(turn)
	node.scale = Vector3.ONE * size
	on.add_child(node)
	# Only a picture: nothing back here is solid.
	for solid: Node in node.find_children("*", "CollisionObject3D", true, false):
		solid.queue_free()
	return node


func _process(delta: float) -> void:
	_now += delta
	var camera := get_viewport().get_camera_3d()
	if camera:
		_sea.position = Vector3(snappedf(camera.global_position.x - global_position.x, 24.0), WATER + 1.0, 0)
	for i in _kites.size():
		_kites[i].rotation = Vector3(0.3 * sin(_now * 1.1 + i), 0.4 * sin(_now * 0.6 + i * 2.0), 0.35 * sin(_now * 1.4 + i))
		_kites[i].position.y += sin(_now * 0.9 + i) * delta * 0.7
