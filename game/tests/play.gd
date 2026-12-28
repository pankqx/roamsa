extends Node
## Plays the real game with scripted input and photographs it.
##   godot --path game res://tests/play.tscn -- out_dir

var main: Node3D
var out := "/tmp"
var _count := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	OS.set_environment("ROAMSA_NO_FOCUS_PAUSE", "1")
	SaveSystem.path = "user://play_test.json"
	RallyBook.path = "user://rally_play_test.json"
	RallyBook.load_book()
	for s: String in ["", ".bak"]:
		if FileAccess.file_exists(SaveSystem.path + s):
			DirAccess.remove_absolute(SaveSystem.path + s)
	var args := OS.get_cmdline_user_args()
	out = args[0]
	if OS.has_environment("QUALITY"):
		Settings.quality = OS.get_environment("QUALITY")
	main = (load("res://main.tscn") as PackedScene).instantiate()
	get_parent().add_child.call_deferred(main)
	RenderingServer.render_loop_enabled = false # needs --fixed-fps 60. Remove when the game relies on GPU particles in a photo.
	await seconds(1.0)
	await get_tree().process_frame
	seed(4)
	for step in args.slice(1):
		await call("play_" + step)
	get_tree().quit()


func seconds(t: float) -> void:
	await get_tree().create_timer(t, true, false, true).timeout


func shot(label: String) -> void:
	RenderingServer.render_loop_enabled = true
	for i in 4:
		await RenderingServer.frame_post_draw
	_count += 1
	get_viewport().get_texture().get_image().save_png("%s/play_%s.png" % [out, label])
	RenderingServer.render_loop_enabled = false
	print("shot ", label, " player ", main.player.global_position.snappedf(0.01) if main.player else "")


func hold(actions: Array, t: float) -> void:
	for a: String in actions:
		Input.action_press(a)
	await seconds(t)
	for a: String in actions:
		Input.action_release(a)


func tap(action: String) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	Input.parse_input_event(event)
	await get_tree().process_frame
	event = InputEventAction.new()
	event.action = action
	Input.parse_input_event(event)
	await get_tree().physics_frame
	await get_tree().physics_frame


func go(at: Vector3, yaw: float) -> void:
	if main.player.mode == Player.Mode.RIDING:
		main.player.vehicle.pace = 0.0
		main.player.vehicle.leave()
	main.player.place(at, yaw)
	main.rig.yaw = yaw
	main.rig.pitch = -0.14
	main.rig.snap()
	await seconds(0.5)


func play_menu() -> void:
	await shot("menu")


func play_create() -> void:
	main._start_new()
	await seconds(0.6)
	await shot("create_body")
	main._screen._open_tab("top")
	RenderingServer.render_loop_enabled = true
	await seconds(0.8)
	await shot("create_tops")


func play_start() -> void:
	if main.state != 2:
		main._start_new()
	main._screen.confirmed.emit()
	await seconds(0.3)
	main._layer.get_children().filter(func(n: Node) -> bool: return n is Opening)[0]._leave()
	await seconds(2.4)
	await shot("fly_1")
	await seconds(1.8)
	await shot("fly_2")
	await seconds(3.6)
	await shot("street")


func play_run() -> void:
	await go(Vector3(-9.0, 0.3, 44), 0.35)
	Input.action_press("sprint")
	Input.action_press("move_forward")
	await seconds(1.1)
	await shot("sprint")
	Input.action_press("jump")
	await seconds(0.22)
	await shot("jump")
	Input.action_release("jump")
	await seconds(1.2)
	Input.action_release("sprint")
	Input.action_release("move_forward")
	await shot("after_run")


func play_scooter() -> void:
	await go(main.scooter.global_position + Vector3(0, 0, -0.9), PI)
	await seconds(0.3)
	await tap("interact")
	print("riding: ", main.player.mode == 1)
	await seconds(0.3)
	await shot("mount")
	await hold(["move_forward"], 2.6)
	Input.action_press("move_forward")
	Input.action_press("move_right")
	await seconds(0.5)
	await shot("ride")
	Input.action_release("move_right")
	Input.action_release("move_forward")
	print("pace ", main.scooter.pace, " fuel ", main.scooter.fuel)


func play_shop() -> void:
	await go(Vector3(48, 0.3, 19.6), PI)
	await seconds(0.4)
	await shot("in_shop")
	await tap("interact")
	await seconds(0.3)
	RenderingServer.render_loop_enabled = true
	await seconds(1.0)
	main._screen._choose(Catalog.item("jacket_iris"))
	await seconds(0.8)
	await shot("shop")
	print("before ", Ledger.balance())
	main._screen._buy_now()
	print("after ", Ledger.balance(), " owns ", Wardrobe.owns("jacket_iris"))
	main._screen.close()
	await seconds(0.3)


func play_people() -> void:
	GameClock.hour = 16.8
	main.crowd.settle_all()
	var p: Node3D = main.crowd.people[0]
	await go(p.global_position + Vector3(0.3, 0.1, -1.7), PI + 0.5)
	await seconds(0.5)
	await tap("interact")
	await seconds(0.8)
	await shot("talk")


func play_flat() -> void:
	await go(Vector3(-47.6, 7.99, -22.0), PI * 0.9)
	await shot("flat")
	await go(Vector3(-50, 7.99, -10.5), PI * 1.15)
	await shot("balcony")


func play_office() -> void:
	GameClock.hour = 10.0
	await go(CityLife.OFFICE_DOOR, PI)
	await seconds(0.6)
	await shot("office")
	await go(Vector3(47.5, 44.4, -18.5), -1.9)
	await seconds(0.4)
	await shot("office_side")
	await go(CityLife.DESK_CHAIR + Vector3(0, 0.05, -1.2), PI)
	await tap("interact")
	await seconds(0.8)
	await shot("shift")
	for i in Shift.CARDS:
		main._screen._stamp(i % 3 != 0)
		await seconds(0.4)
	await shot("shift_end")
	main._screen.finished.emit(100)
	await seconds(0.5)


## Pictures for the README. Run with QUALITY=high at 1600x900.
func play_photos() -> void:
	Wardrobe.set_body("face", "strong")
	Wardrobe.equip("beard", "beard_stubble")
	main._hud.visible = false
	await _pose(Vector3(-4.5, 0.4, 121), 2.62, -0.02, 17.92, 1.2, "photo_pier")
	await _pose(Vector3(15.5, 0.4, 20), 0.62, 0.02, 16.6, 1.0, "photo_plaza")
	await _pose(Vector3(3.4, 0.4, 52), 0.06, 0.03, 9.4, 1.0, "photo_avenue")
	await _pose(Vector3(40, 0.4, 40), -2.75, 0.0, 20.2, 0.6, "photo_market")
	main._hud.visible = true
	GameClock.hour = 16.7
	await play_scooter()


func _pose(at: Vector3, yaw: float, pitch: float, hour: float, walk: float, label: String) -> void:
	GameClock.hour = hour
	main.crowd.settle_all()
	main.crowd.gather(at, at - Vector3(sin(yaw), 0, cos(yaw)))
	await go(at, yaw)
	main.rig.pitch = pitch
	await hold(["move_forward"], walk)
	await shot(label)


func play_night() -> void:
	GameClock.hour = 20.4
	main.crowd.settle_all()
	await go(Vector3(38, 0.3, 36), -2.5)
	await seconds(0.5)
	await shot("night_market")
	await go(Vector3(5, 0.3, 45), 0.08)
	await shot("night_avenue")


func play_pause() -> void:
	await tap("pause")
	await seconds(0.2)
	await shot("pause")
	await tap("pause")


func play_opening() -> void:
	main._start_new()
	main._screen.confirmed.emit()
	for i in 5:
		await seconds(2.2)
		await shot("open_%d" % i)
		await seconds(2.2)
	await seconds(8.0)


func play_car() -> void:
	var car: CityCar = main.life.get_children().filter(func(n: Node) -> bool: return n is CityCar)[0]
	await go(car.global_position + Vector3(-1.9, 0.2, 0), 0.0)
	await seconds(0.3)
	await tap("interact")
	print("driving: ", main.player.mode == 1)
	await shot("car_in")
	await hold(["move_forward"], 1.5)
	await shot("car_drive")
	Input.action_press("move_right")
	Input.action_press("jump")
	Input.action_press("move_forward")
	await seconds(0.7)
	print("slip ", car._slip, " pace ", car.pace)
	await shot("car_slide")
	for a: String in ["move_right", "jump", "move_forward"]:
		Input.action_release(a)
	await tap("radio")
	await seconds(0.4)
	await shot("car_radio")


func play_views() -> void:
	GameClock.hour = 17.0
	await go(Vector3(4, 0.3, 58), 0.10)
	await shot("view_north")
	await go(Vector3(17, 0.3, 17), 2.4)
	await shot("view_birds")
	GameClock.hour = 18.0
	await go(Vector3(-3, 0.3, 120), 2.7)
	await shot("view_pier")
	main.player.place(Vector3(0, 0.3, 146.5), 0.0)
	await seconds(0.3)
	await tap("interact")
	print("on wheel: ", main.player.mode == 2)
	await seconds(38.0)
	await shot("view_wheel")
	await tap("interact")
