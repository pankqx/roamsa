extends Node3D
## Photographs the city from fixed spots, so a visual change can be compared before and after.
##   godot --path game res://tests/tour.tscn -- out_dir [shot names]

const SHOTS := {
	"avenue": [Vector3(0.0, 2.6, 62), Vector3(0, 5.5, 0), 9.0, "clear", 62.0],
	"plaza": [Vector3(20, 3.2, 22), Vector3(-6, 7.0, -14), 16.8, "clear", 64.0],
	"market": [Vector3(36, 2.4, 30), Vector3(48, 3.4, 58), 19.3, "clear", 64.0],
	"gate": [Vector3(3, 2.2, -62), Vector3(0, 17, -112), 17.6, "clear", 66.0],
	"shop": [Vector3(48, 2.3, 2), Vector3(48, 3.4, 18), 11.0, "clear", 60.0],
	"beach": [Vector3(-30, 3.0, 96), Vector3(8, 6, 150), 18.1, "clear", 62.0],
	"night": [Vector3(12, 2.6, 40), Vector3(-2, 8, -20), 21.5, "clear", 66.0],
	"rain": [Vector3(0, 2.4, 50), Vector3(3, 5, 0), 14.0, "rain", 62.0],
	"above": [Vector3(70, 62, 105), Vector3(-6, 0, -12), 10.0, "clear", 58.0],
	"flat": [Vector3(-45.5, 10.0, -18.6), Vector3(-51.5, 8.7, -10), 9.5, "clear", 74.0],
	"lobby": [Vector3(56, 2.4, -14.5), Vector3(48, 3.0, -28), 13.0, "clear", 72.0],
	"store": [Vector3(53, 2.6, 13.0), Vector3(45, 1.6, 23), 13.0, "clear", 74.0],
	"zenith": [Vector3(34, 2.6, 2.5), Vector3(54, 15, -26), 15.0, "clear", 68.0],
	"park": [Vector3(-24, 2.6, 24), Vector3(-42, 4.4, 40), 16.9, "clear", 64.0],
	"road": [Vector3(-31.5, 2.2, -7.4), Vector3(0, 3.6, -4), 16.49, "clear", 70.0],
	"tiny": [Vector3(60, 60, 200), Vector3(0, -62, 0), 17.0, "clear", 50.0],
	"shore": [Vector3(-20, 3.0, 140), Vector3(-190, 70, 510), 10.5, "clear", 60.0],
	"terraces": [Vector3(0, 3.5, 160), Vector3(300, 50, 470), 12.5, "clear", 60.0],
	"volcano": [Vector3(40, 3.0, 140), Vector3(470, 60, 230), 11.0, "clear", 58.0],
	"desert": [Vector3(-40, 3.0, 140), Vector3(-390, 40, 240), 13.0, "clear", 58.0],
	"glacier": [Vector3(0, 3.5, 160), Vector3(90, 60, 640), 9.0, "clear", 58.0],
	"sea": [Vector3(0, 9.0, 165), Vector3(0, 20, 600), 10.0, "clear", 80.0],
	"cows": [Vector3(-26, 1.8, 54), Vector3(-38, 0.8, 44), 10.0, "clear", 60.0],
	"herd": [Vector3(-33, 1.5, 51), Vector3(-39, 0.8, 43), 10.0, "clear", 55.0],
	"goats": [Vector3(-36, 1.4, -34), Vector3(-41, 0.5, -40), 10.0, "clear", 60.0],
	"pier": [Vector3(4, 4.0, 170), Vector3(20, 2, 215), 10.0, "clear", 64.0],
	"rainbow": [Vector3(0, 9.0, 150), Vector3(-140, 40, -20), 9.0, "clear", 80.0],
	"balloons": [Vector3(0, 2.5, 104), Vector3(-80, 60, 300), 10.0, "clear", 70.0],
	"orbit": [Vector3(240, 420, 640), Vector3(0, 0, 60), 11.0, "clear", 56.0],
}


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var wanted: Array = args.slice(1) if args.size() > 1 else SHOTS.keys()
	var city := City.new()
	add_child(city)
	add_child(Wildlife.new())
	var air := Atmosphere.new()
	add_child(air)
	var profile := OS.get_environment("QUALITY") if OS.has_environment("QUALITY") else "high"
	air.set_quality(profile)
	var shadow_reach := air.sun.directional_shadow_max_distance
	var camera := Camera3D.new()
	camera.near = 0.15
	camera.far = 4000.0
	add_child(camera)
	camera.current = true
	for shot: String in wanted:
		var info: Array = SHOTS[shot]
		camera.position = info[0]
		camera.look_at(info[1])
		camera.fov = info[4]
		GameClock.hour = info[2]
		GameClock.set_weather(info[3], true)
		GameClock.wetness = 0.9 if shot == "rainbow" else GameClock.wetness
		Planet.set_origin(info[0])
		Planet.set_radius(Planet.PLAY_RADIUS)
		air.space = 0.0
		air.fixed_sun = Vector3.ZERO
		if shot == "tiny":
			Planet.set_origin(Vector3.ZERO)
			Planet.set_radius(Planet.TINY_RADIUS)
			city.set_bend_margin(900.0)
			city.set_detail("none")
			city.set_orbit(true)
			city.hide_far_side(camera.position)
			air.space = 1.0
			air.fixed_sun = Vector3(-0.55, 0.45, 0.7)
			air.environment.fog_enabled = false
			air.sun.directional_shadow_max_distance = 420.0
		else:
			city.set_orbit(false)
			city.set_bend_margin(24.0)
			city.set_detail(profile)
			air.environment.fog_enabled = true
			air.sun.directional_shadow_max_distance = shadow_reach
		for i in 5:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [args[0], shot])
		print(shot, " draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " tris ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	get_tree().quit()
