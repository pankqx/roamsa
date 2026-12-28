extends Node
## Photographs a rally level:  godot --path game res://tests/rally_shot.tscn -- out_folder level_number [x ...]
## Without x it drives the stored solution and takes pictures on the way.

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	RallyBook.path = "user://rally_test.json"
	RallyBook.load_book()
	var air := Atmosphere.new()
	air.holiday = true
	air.fixed_sun = Rally.SUN
	add_child(air)
	air.set_quality("medium")
	var rally := Rally.new()
	add_child(rally)
	rally._hud._close_list()
	var level := int(args[1]) - 1
	rally.load_level(level)
	var spots := args.slice(2)
	if spots.is_empty():
		var steps: Array = Rally.levels()[level].get("drive", [[1, 6.0]])
		var shots := 0
		for step: Array in steps:
			rally.pedal = float(step[0]) if float(step[0]) != 0.0 else 0.0001
			var left := float(step[1])
			while left > 0.0:
				await get_tree().create_timer(minf(left, 0.8), true, true).timeout
				left -= 0.8
				await _shoot("%s/rally_%d_%02d.png" % [args[0], level + 1, shots])
				shots += 1
	else:
		rally.set_process(false)
		rally.set_physics_process(false)
		for spot in spots:
			var focus := Rally.FAR_FROM_TOWN + Vector3(float(spot), 2.5, 0)
			rally.camera.global_position = focus + Vector3(-3.4, 5.6, 30.0)
			rally.camera.look_at(focus)
			Planet.set_origin(focus)
			Planet.set_radius(2600.0)
			for i in 4:
				await get_tree().process_frame
			await _shoot("%s/rally_%d_x%s.png" % [args[0], level + 1, spot])
	get_tree().quit()


func _shoot(file: String) -> void:
	# Frames in between are not drawn: this script runs with --fixed-fps, and there may be no graphics card.
	RenderingServer.render_loop_enabled = true
	for i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(file)
	RenderingServer.render_loop_enabled = false
	print("shot ", file, " draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " tris ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
