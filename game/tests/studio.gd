extends Node3D
## Photo studio for looking at models and people. Not part of the game.
##   godot --path game res://tests/studio.tscn -- people out.png
##   godot --path game res://tests/studio.tscn -- model name out.png [distance] [yaw]

const LOOKS := [
	{"skin": "#c98a5e", "eyes": "#5b3a1e", "hair_color": "#2a1712", "face": "strong", "beard": {"mesh": "beard_stubble"}, "hair": {"mesh": "hair_quiff"}, "top": {"mesh": "top_hoodie", "colors": ["#ff5d3b", "#1f2f6b", "#fff1dc"], "print": "buti"}, "bottom": {"mesh": "bottom_joggers", "colors": ["#26377f", "#1b2a49", "#ffd166"]}, "shoes": {"mesh": "shoes_hightop", "colors": ["#ffd166", "#ffffff", "#ff5d3b"]}},
	{"skin": "#8a5533", "eyes": "#2c1a10", "hair_color": "#1c1016", "hair": {"mesh": "hair_curls"}, "top": {"mesh": "top_jacket", "colors": ["#6a5acd", "#fff1dc", "#ffb703"]}, "bottom": {"mesh": "bottom_skirt", "colors": ["#f25f7a", "#ffd166", "#ffffff"], "print": "leheriya"}, "shoes": {"mesh": "shoes_sneaker", "colors": ["#ffffff", "#ffd1dc", "#6a5acd"]}, "accessory": {"mesh": "acc_headphones", "colors": ["#3fc1c0", "#ffffff", "#ffb703"]}},
	{"skin": "#a8693f", "eyes": "#3b2415", "hair_color": "#1b0f12", "hair": {"mesh": "hair_braid", "colors": ["", "#e4002b", "#fff"]}, "top": {"mesh": "top_kurta", "colors": ["#00a676", "#ffd166", "#ffb703"], "print": "ikat"}, "bottom": {"mesh": "bottom_joggers", "colors": ["#fff1dc", "#ffb703", "#ffb703"]}, "shoes": {"mesh": "shoes_runner", "colors": ["#ffb703", "#ffffff", "#00a676"]}},
	{"skin": "#f0c19a", "eyes": "#2f6f8f", "hair_color": "#d0672f", "hair": {"mesh": "hair_bun", "colors": ["", "#3fc1c0", "#ffffff"]}, "top": {"mesh": "top_tee", "colors": ["#3fc1c0", "#fff1dc", "#ffd166"], "print": "stripes"}, "bottom": {"mesh": "bottom_shorts", "colors": ["#ffb703", "#ffffff", "#1b2a49"]}, "shoes": {"mesh": "shoes_hightop", "colors": ["#e4002b", "#ffffff", "#ffffff"]}, "accessory": {"mesh": "acc_backpack", "colors": ["#6a5acd", "#f25f7a", "#ffd166"]}},
	{"skin": "#6b3f26", "eyes": "#24140c", "hair_color": "#120b10", "face": "strong", "beard": {"mesh": "beard_goatee"}, "hair": {"mesh": "hair_crop"}, "top": {"mesh": "top_tee", "colors": ["#ffd166", "#e4002b", "#e4002b"], "print": "checks"}, "bottom": {"mesh": "bottom_jeans", "colors": ["#3d5fa8", "#9db9e8", "#c98a3a"]}, "shoes": {"mesh": "shoes_sneaker", "colors": ["#e4002b", "#ffffff", "#ffffff"]}, "accessory": {"mesh": "acc_glasses", "colors": ["#1b2a49"]}},
	{"skin": "#b9794a", "eyes": "#3a2413", "hair_color": "#24140f", "face": "strong", "beard": {"mesh": "beard_full"}, "hair": {"mesh": "hair_wrap", "colors": ["#f25f7a", "#ffb703", "#fff1dc"]}, "top": {"mesh": "top_kurta", "colors": ["#fff1dc", "#ffb703", "#6a5acd"], "print": "buti"}, "bottom": {"mesh": "bottom_jeans", "colors": ["#2f3e6e", "#8fa6dd", "#ffd166"]}, "shoes": {"mesh": "shoes_runner", "colors": ["#6a5acd", "#ffffff", "#ffb703"]}},
	{"skin": "#b9794a", "eyes": "#3a2413", "hair_color": "#1c1016", "face": "strong", "beard": {"mesh": "beard_moustache"}, "hair": {"mesh": "hair_quiff"}, "top": {"mesh": "top_jacket", "colors": ["#b3352c", "#fff1dc", "#ffb703"]}, "bottom": {"mesh": "bottom_jeans", "colors": ["#2f3e6e", "#8fa6dd", "#ffd166"]}, "shoes": {"mesh": "shoes_hightop", "colors": ["#1b2a49", "#ffffff", "#ffb703"]}},
]


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("#8fd6ef")
	env.environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 28, 0)
	sun.light_energy = 1.25
	sun.light_color = Color("#fff0d6")
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 9.0
	sun.shadow_blur = 1.5
	add_child(sun)
	RenderingServer.global_shader_parameter_set("sun_direction", sun.global_basis.z)
	RenderingServer.global_shader_parameter_set("sky_top", Vector3(0.22, 0.45, 0.85))
	RenderingServer.global_shader_parameter_set("sky_horizon", Vector3(0.66, 0.82, 0.95))
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.mesh = PlaneMesh.new()
	(floor_mesh.mesh as PlaneMesh).size = Vector2(200, 200)
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color("#f3dcc0")
	floor_mesh.material_override = fm
	add_child(floor_mesh)
	var cam := Camera3D.new()
	cam.fov = 28
	add_child(cam)
	Ink.on(cam)
	var out := args[args.size() - 1]
	match args[0]:
		"people":
			var list := LOOKS
			for i in list.size():
				var a := Avatar.new()
				a.position = Vector3((i - (list.size() - 1) / 2.0) * 0.95, 0, 0)
				a.rotation.y = PI + (0.25 if args.size() < 4 else deg_to_rad(float(args[2])))
				add_child(a)
				a.dress(list[i])
				if i % 2 == 0: a.set_mood("grin", 1.0)
			out = args[1]
			cam.position = Vector3(0, 1.25, 6.6)
			cam.look_at(Vector3(0, 0.95, 0))
		"face":
			var a := Avatar.new()
			add_child(a)
			a.rotation.y = PI + deg_to_rad(float(args[2]) if args.size() > 2 else 20.0)
			a.dress(LOOKS[int(args[3]) if args.size() > 3 else 0])
			out = args[1]
			cam.position = Vector3(0, 1.62, 1.75)
			cam.look_at(Vector3(0, 1.56, 0))
		"clip":
			out = args[1]
			for i in 6:
				var a := Avatar.new()
				a.position = Vector3((i - 2.5) * 1.15, 0, 0)
				a.rotation.y = PI + PI / 2
				add_child(a)
				a.dress(LOOKS[i % 3])
				a.tree.active = false
				var ap: AnimationPlayer = a.find_children("*", "AnimationPlayer", true, false)[0]
				ap.play(args[2])
				ap.seek(ap.current_animation_length * i / 6.0, true)
				ap.speed_scale = 0.0
			cam.position = Vector3(0, 1.1, 8.2)
			cam.look_at(Vector3(0, 0.95, 0))
		"model":
			out = args[2]
			var dist := float(args[3]) if args.size() > 3 else 30.0
			var yaw := deg_to_rad(float(args[4]) if args.size() > 4 else 30.0)
			var x := 0.0
			for file in args[1].split(","):
				var m: Node3D = (load("res://assets/models/%s.glb" % file) as PackedScene).instantiate()
				m.position.x = x
				add_child(m)
				var box := AABB()
				for g: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
					box = box.merge(g.get_aabb())
				m.position.x += -box.position.x
				x += box.size.x + dist * 0.05
			var h := float(args[5]) if args.size() > 5 else dist * 0.18
			cam.position = Vector3(x / 2 + sin(yaw) * dist, h + dist * 0.18, cos(yaw) * dist)
			cam.look_at(Vector3(x / 2, h, 0))
	for i in 26:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out)
	get_tree().quit()
