class_name Avatar
extends Node3D
## A person, assembled from separate wearable meshes on one skeleton. Faces -Z like every Godot character.
##
## The look is plain data: { "skin": "#..", "eyes": "#..", "hair_color": "#..", "face": "soft|even|strong",
##   "hair"|"beard"|"top"|"bottom"|"shoes"|"accessory": { "mesh": "top_tee", "colors": ["#..", "#..", "#.."], "print": "buti" } }

const SOURCE := "res://assets/models/people.glb"
const SHADER: Shader = preload("res://characters/avatar.gdshader")
## Textile prints, in the order avatar.gdshader numbers them.
const PRINTS: Array[String] = ["", "buti", "stripes", "ikat", "checks", "leheriya"]
const SLOTS: Array[String] = ["hair", "beard", "top", "bottom", "shoes", "accessory"]
## How far each face shape goes towards the "strong" morph.
const FACES := {"soft": 0.0, "even": 0.5, "strong": 1.0}
## Metres covered by one cycle of each clip. Must match tools/blender/motion.py.
const STRIDE := {"walk": 1.46, "run": 2.75, "sprint": 3.65}
const GAIT_SPEEDS := {"walk": 1.9, "run": 4.6, "sprint": 7.4}

static var _meshes := {}
static var _rig: PackedScene
static var _tree_root: AnimationNodeBlendTree

var skeleton: Skeleton3D
var tree: AnimationTree
var pose: AvatarPose
var look := {}

var _parts := {}
var _materials := {}
var _state := "ground"
var _has_shadow := true
var _blink_in := 2.0
var _blink := 0.0
var _mood := {"grin": 0.0, "brow_up": 0.0, "brow_down": 0.0, "ooh": 0.0, "talk": 0.0}
var _mood_target := {"grin": 0.0, "brow_up": 0.0, "brow_down": 0.0, "ooh": 0.0, "talk": 0.0}
var _talking := 0.0
var _move := 0.0


static func _load_source() -> void:
	if _rig:
		return
	var scene: Node = (load(SOURCE) as PackedScene).instantiate()
	var skel: Skeleton3D = scene.find_children("*", "Skeleton3D", true, false)[0]
	for mesh_node: MeshInstance3D in skel.find_children("*", "MeshInstance3D", true, false):
		_meshes[String(mesh_node.name)] = {"mesh": mesh_node.mesh, "skin": mesh_node.skin}
		mesh_node.get_parent().remove_child(mesh_node)
		mesh_node.free()
	_rig = PackedScene.new()
	_rig.pack(scene)
	scene.free()
	_tree_root = _make_tree()


static func has_mesh(mesh_name: String) -> bool:
	_load_source()
	return _meshes.has(mesh_name)


func _init() -> void:
	_load_source()
	var rig := _rig.instantiate() as Node3D
	rig.name = "Rig"
	rig.rotation.y = PI
	add_child(rig)
	skeleton = rig.find_children("*", "Skeleton3D", true, false)[0]
	var player: AnimationPlayer = rig.find_children("*", "AnimationPlayer", true, false)[0]
	player.playback_default_blend_time = 0.2
	tree = AnimationTree.new()
	tree.name = "AnimationTree"
	tree.tree_root = _tree_root
	rig.add_child(tree)
	tree.anim_player = NodePath("../" + String(player.name))
	tree.root_node = NodePath("..")
	pose = AvatarPose.new()
	skeleton.add_child(pose)
	_add_part("body", "body")
	_blink_in = randf_range(0.5, 4.0)


func _ready() -> void:
	tree.active = true
	# A Transition node plays nothing until it is asked for a state.
	tree.set("parameters/state/transition_request", _state)


# ---- looks -----------------------------------------------------------------

func dress(new_look: Dictionary) -> void:
	look = new_look.duplicate(true)
	var body: ShaderMaterial = _materials["body"]
	body.set_shader_parameter("tint_1", Color(String(look.get("skin", "#c98a5e"))))
	body.set_shader_parameter("tint_2", Color(String(look.get("eyes", "#5a3a22"))))
	body.set_shader_parameter("tint_3", Color(String(look.get("hair_color", "#2b1a14"))).lerp(Color("#1a0e14"), 0.35))
	body.set_shader_parameter("skin_glow", 1.0)
	for slot in SLOTS:
		var part: Dictionary = look.get(slot, {}) if look.get(slot) is Dictionary else {}
		var mesh_name := String(part.get("mesh", ""))
		if mesh_name.is_empty() or not _meshes.has(mesh_name):
			_remove_part(slot)
			continue
		_add_part(slot, mesh_name)
		var colors: Array = part.get("colors", [])
		if slot == "beard":
			var whiskers := Color(String(look.get("hair_color", "#2b1a14")))
			if mesh_name == "beard_stubble":
				whiskers = whiskers.lerp(Color(String(look.get("skin", "#c98a5e"))), 0.52)
			colors = [whiskers.to_html(false)]
			(_materials[slot] as ShaderMaterial).set_shader_parameter("is_hair", mesh_name != "beard_stubble")
		if slot == "hair":
			(_materials[slot] as ShaderMaterial).set_shader_parameter("is_hair", mesh_name != "hair_wrap")
			var hair := Color(String(look.get("hair_color", "#2b1a14")))
			colors = [hair.to_html(false), colors[1] if colors.size() > 1 else "#e4002b", colors[2] if colors.size() > 2 else "#ffb703"]
			if mesh_name == "hair_wrap" and part.get("colors", []).size() > 0:
				colors = part["colors"]
		(_materials[slot] as ShaderMaterial).set_shader_parameter("print_id", maxi(0, PRINTS.find(String(part.get("print", "")))))
		for i in 3:
			var value := Color(String(colors[i])) if i < colors.size() else Color.WHITE
			(_materials[slot] as ShaderMaterial).set_shader_parameter("tint_%d" % (i + 1), value)
	var strong: float = FACES.get(String(look.get("face", "soft")), 0.0)
	for slot: String in ["body", "beard"]:
		if _parts.has(slot):
			(_parts[slot] as MeshInstance3D).set("blend_shapes/strong", strong)


func _add_part(slot: String, mesh_name: String) -> void:
	var node: MeshInstance3D = _parts.get(slot)
	if node == null:
		node = MeshInstance3D.new()
		node.name = slot.capitalize()
		skeleton.add_child(node)
		_parts[slot] = node
		var material := ShaderMaterial.new()
		material.shader = SHADER
		_materials[slot] = material
	node.mesh = _meshes[mesh_name]["mesh"]
	node.skin = _meshes[mesh_name]["skin"]
	node.skeleton = NodePath("..")
	node.set_surface_override_material(0, _materials[slot])


func _remove_part(slot: String) -> void:
	if _parts.has(slot):
		(_parts[slot] as Node).queue_free()
		_parts.erase(slot)
		_materials.erase(slot)


func set_fade(value: float) -> void:
	for material: ShaderMaterial in _materials.values():
		material.set_shader_parameter("fade", value)
	for part: MeshInstance3D in _parts.values():
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


## Far away nobody misses the shadow, and every piece of clothing would have to be drawn twice.
func set_shadow(on: bool) -> void:
	if on == _has_shadow:
		return
	_has_shadow = on
	for part: MeshInstance3D in _parts.values():
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func set_cull_margin(value: float) -> void:
	for part: MeshInstance3D in _parts.values():
		part.extra_cull_margin = value


# ---- motion ----------------------------------------------------------------

## Drive walking and running from real ground speed so feet stay planted.
func set_speed(speed: float, delta: float) -> void:
	_move = lerpf(_move, clampf(speed / 0.9, 0.0, 1.0), 1.0 - exp(-12.0 * delta))
	tree.set("parameters/move/blend_amount", _move)
	var gait := 0.0
	var stride: float = STRIDE["walk"]
	if speed <= GAIT_SPEEDS["run"]:
		gait = clampf(inverse_lerp(GAIT_SPEEDS["walk"], GAIT_SPEEDS["run"], speed), 0.0, 1.0)
		stride = lerpf(STRIDE["walk"], STRIDE["run"], gait)
	else:
		var t := clampf(inverse_lerp(GAIT_SPEEDS["run"], GAIT_SPEEDS["sprint"], speed), 0.0, 1.0)
		gait = 1.0 + t
		stride = lerpf(STRIDE["run"], STRIDE["sprint"], t)
	tree.set("parameters/gait/blend_position", gait)
	tree.set("parameters/pace/scale", clampf(speed / stride, 0.55, 3.2))


## One of: ground, jump, fall, ride, sit, talk, dance.
func set_state(state: String) -> void:
	if state == _state:
		return
	_state = state
	tree.set("parameters/state/transition_request", state)


func get_state() -> String:
	return _state


func land() -> void:
	tree.set("parameters/land/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


func wave() -> void:
	tree.set("parameters/wave/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	smile(2.4)


# ---- face ------------------------------------------------------------------

func set_mood(mood: String, amount := 1.0) -> void:
	for key: String in _mood_target:
		_mood_target[key] = amount if key == mood else 0.0


func smile(seconds := 1.5) -> void:
	_mood_target["grin"] = 1.0
	_mood_target["brow_up"] = 0.5
	if is_inside_tree():
		get_tree().create_timer(seconds).timeout.connect(func() -> void:
			_mood_target["grin"] = 0.0
			_mood_target["brow_up"] = 0.0)


func talk_for(seconds: float) -> void:
	_talking = seconds


func _process(delta: float) -> void:
	_blink_in -= delta
	if _blink_in < 0.0:
		_blink_in = randf_range(1.8, 5.5)
		_blink = 1.0
	_blink = maxf(0.0, _blink - delta * 6.5)
	var body: MeshInstance3D = _parts["body"]
	body.set("blend_shapes/blink", sin(minf(_blink, 1.0) * PI))
	_talking = maxf(0.0, _talking - delta)
	for key: String in _mood:
		var goal: float = _mood_target[key]
		if key == "talk" and _talking > 0.0:
			goal = 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.021) * sin(Time.get_ticks_msec() * 0.0067)
		_mood[key] = lerpf(_mood[key], goal, 1.0 - exp(-14.0 * delta))
		body.set("blend_shapes/" + key, _mood[key])


# ---- animation graph, shared by everyone ------------------------------------

static func _clip(clip_name: String) -> AnimationNodeAnimation:
	var node := AnimationNodeAnimation.new()
	node.animation = clip_name
	return node


static func _make_tree() -> AnimationNodeBlendTree:
	var root := AnimationNodeBlendTree.new()
	var gait := AnimationNodeBlendSpace1D.new()
	gait.min_space = 0.0
	gait.max_space = 2.0
	gait.sync = true
	gait.add_blend_point(_clip("walk"), 0.0, -1, "walk")
	gait.add_blend_point(_clip("run"), 1.0, -1, "run")
	gait.add_blend_point(_clip("sprint"), 2.0, -1, "sprint")
	root.add_node("gait", gait)
	root.add_node("pace", AnimationNodeTimeScale.new())
	root.connect_node("pace", 0, "gait")
	root.add_node("idle", _clip("idle"))
	root.add_node("move", AnimationNodeBlend2.new())
	root.connect_node("move", 0, "idle")
	root.connect_node("move", 1, "pace")

	var land_shot := AnimationNodeOneShot.new()
	land_shot.fadein_time = 0.05
	land_shot.fadeout_time = 0.16
	root.add_node("landing", _clip("land"))
	root.add_node("land", land_shot)
	root.connect_node("land", 0, "move")
	root.connect_node("land", 1, "landing")

	var state := AnimationNodeTransition.new()
	state.xfade_time = 0.14
	var states := ["ground", "jump", "fall", "ride", "sit", "talk", "dance"]
	root.add_node("state", state)
	for i in states.size():
		state.add_input(states[i])
		if states[i] == "ground":
			root.connect_node("state", i, "land")
		else:
			root.add_node(states[i] + "_clip", _clip(states[i]))
			root.connect_node("state", i, states[i] + "_clip")

	var wave_shot := AnimationNodeOneShot.new()
	wave_shot.fadein_time = 0.12
	wave_shot.fadeout_time = 0.25
	wave_shot.filter_enabled = true
	for bone in ["shoulder.R", "arm.R", "forearm.R", "hand.R", "fingers.R", "head", "chest"]:
		wave_shot.set_filter_path(NodePath("rig/Skeleton3D:" + bone), true)
	root.add_node("waving", _clip("wave"))
	root.add_node("wave", wave_shot)
	root.connect_node("wave", 0, "state")
	root.connect_node("wave", 1, "waving")
	root.connect_node("output", 0, "wave")
	return root
