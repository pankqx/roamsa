extends Node3D
## Photographs the made-at-load models up close: godot --path game res://tests/zoo.tscn -- out.png name...

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var air := Atmosphere.new()
	add_child(air)
	air.set_quality("high")
	GameClock.hour = 10.0
	Planet.set_origin(Vector3.ZERO)
	Planet.set_radius(Planet.PLAY_RADIUS)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(40, 40)
	ground.mesh = plane
	add_child(ground)
	var names: Array = args.slice(1)
	for i in names.size():
		var mesh: Mesh = Flora.get_mesh(names[i]) if names[i] in ["pine", "snow_pine", "broadleaf", "jungle_tree", "palm", "cactus", "date_palm", "bush", "rock", "hut", "shrine", "iceberg", "lighthouse"] else Fauna.get_mesh(names[i])
		var item := MeshInstance3D.new()
		item.mesh = mesh
		item.position = Vector3((i - (names.size() - 1) * 0.5) * 2.6, 0, 0)
		item.rotation.y = 1.2
		add_child(item)
	var camera := Camera3D.new()
	add_child(camera)
	camera.position = Vector3(0, 1.3, 2.2 + names.size() * 1.0)
	camera.look_at(Vector3(0, 0.7, 0))
	camera.current = true
	for i in 6:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(args[0])
	get_tree().quit()
