extends Node3D
## Starts the game, owns the world, and moves between the menu and play.

enum State { LOADING, MENU, CREATING, FLYING, PLAYING, PAUSED, OPENING, RALLY }

const START_AT := Vector3(-43.2, 0.25, -7.6)
const START_YAW := -2.2
const AUTOSAVE_SECONDS := 120.0

var state := State.LOADING:
	set(value):
		state = value
		Settings.new_view()
var city: City
var air: Atmosphere
var traffic: Traffic
var crowd: Crowd
var player: Player
var scooter: Scooter
var rig: CameraRig
var life: CityLife
var radio: Radio
var rally: Rally

var _world: Node3D
var _from_city := false
## Phone browsers start without the city, which is heavy. It is built when somebody asks for it.
var _light := OS.has_feature("web_android") or OS.has_feature("web_ios") or OS.has_environment("ROAMSA_LIGHT")
var _stand_in: RallyBackdrop
var _menu_camera: Camera3D
var _orbit := 0.9
var _look_again := 0.0
var _layer: CanvasLayer
var _hud: Hud
var _screen: Control
var _fade: ColorRect
var _loading: Control
var _autosave := AUTOSAVE_SECONDS


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_layer = CanvasLayer.new()
	add_child(_layer)
	_fade = ColorRect.new()
	_fade.color = Color(Ui.INK, 0.0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.z_index = 100
	_layer.add_child(Ui.full(_fade))
	get_window().size_changed.connect(_fit_window)
	_fit_window()
	_build_sky()
	if _light:
		show_menu()
	else:
		_with_city(show_menu)


## Phones held upright get a taller page, so that words stay readable.
func _fit_window() -> void:
	var window := get_window()
	window.content_scale_size = Vector2i(900, 1600) if window.size.y > window.size.x else Vector2i(1600, 900)


## Run something that needs the city, building the city first if it is not there yet.
func _with_city(action: Callable) -> void:
	if _world:
		action.call()
		return
	_loading = _loading_screen()
	_layer.add_child(_loading)
	for i in 3:
		await get_tree().process_frame
	_build_world()
	for i in 2:
		await get_tree().process_frame
	_loading.queue_free()
	if _stand_in:
		_stand_in.queue_free()
		_stand_in = null
	action.call()


func _build_sky() -> void:
	air = Atmosphere.new()
	air.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(air)
	air.set_quality(Settings.quality)
	_menu_camera = Camera3D.new()
	_menu_camera.near = 0.5
	_menu_camera.far = 4000.0
	_menu_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_menu_camera)


func _loading_screen() -> Control:
	var back := ColorRect.new()
	back.color = Ui.INK
	Ui.full(back)
	var centre := CenterContainer.new()
	back.add_child(Ui.full(centre))
	var stack := Ui.column(10)
	centre.add_child(stack)
	stack.add_child(Logo.new(150))
	var text := Ui.label("Waking the city up", 28, Ui.CREAM)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stack.add_child(text)
	return back


func _build_world() -> void:
	var world := Node3D.new()
	world.name = "World"
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(world)
	_world = world
	city = City.new()
	world.add_child(city)
	rig = CameraRig.new()
	world.add_child(rig)
	player = Player.new()
	world.add_child(player)
	player.camera = rig
	rig.target = player
	scooter = Scooter.new()
	world.add_child(scooter)
	traffic = Traffic.new()
	traffic.player = player
	world.add_child(traffic)
	crowd = Crowd.new()
	crowd.player = player
	world.add_child(crowd)
	life = CityLife.new()
	life.player = player
	var birds := Birds.new()
	birds.player = player
	world.add_child(birds)
	var animals := Wildlife.new()
	animals.name = "Wildlife"
	animals.player = player
	world.add_child(animals)
	radio = Radio.new()
	world.add_child(radio)
	life.city = city
	world.add_child(life)
	life.shop_requested.connect(_open_dresser.bind(Dresser.Kind.SHOP))
	life.wardrobe_requested.connect(_open_dresser.bind(Dresser.Kind.WARDROBE))
	life.rally_requested.connect(_open_rally)
	life.shift_requested.connect(_open_shift)
	life.fade_requested.connect(_through_dark)
	Events.quality_changed.connect(_apply_quality)
	_reset_positions()
	_apply_quality(Settings.quality)


func _reset_positions() -> void:
	player.place(START_AT, START_YAW)
	rig.yaw = START_YAW
	rig.pitch = -0.14
	scooter.global_position = Vector3(-40.6, 0.25, -7.4)
	scooter.rotation.y = -PI / 2
	scooter.fuel = 4.0
	scooter.pace = 0.0
	scooter.reset_physics_interpolation()


func _apply_quality(profile: String) -> void:
	air.set_quality(profile)
	city.set_detail("none" if state in [State.MENU, State.CREATING] else profile)
	crowd.populate(int(Catalog.balance("world/citizens_" + profile, 24)))


# ---- screens --------------------------------------------------------------------

func _show(screen: Control) -> void:
	if _screen and is_instance_valid(_screen):
		_screen.queue_free()
	_screen = screen
	if screen:
		_layer.add_child(screen)


func _open_settings(back_to: Callable) -> void:
	var panel := Menus.SettingsPanel.new()
	panel.done.connect(func() -> void:
		panel.queue_free()
		if _screen and is_instance_valid(_screen):
			_screen.visible = true
		back_to.call())
	_screen.visible = false
	_layer.add_child(panel)


func show_menu() -> void:
	state = State.MENU
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if _hud:
		_hud.queue_free()
		_hud = null
	if _world:
		player.controllable = false
		rig.active = false
	GameClock.running = false
	GameClock.hour = 11.0
	GameClock.set_weather("clear", true)
	if _world:
		_tiny_planet()
	else:
		_sea_view()
	_menu_camera.current = true
	var menu := Menus.MainMenu.new()
	menu.rally_first = _light
	menu.new_game.connect(_with_city.bind(_start_new))
	menu.carry_on.connect(_with_city.bind(_continue))
	menu.rally.connect(_open_rally)
	menu.open_settings.connect(func() -> void: _open_settings(func() -> void: pass))
	_show(menu)


## The menu's picture while there is no city: the rally's islands.
func _sea_view() -> void:
	if _stand_in == null:
		_stand_in = RallyBackdrop.new()
		_stand_in.position = Rally.FAR_FROM_TOWN
		add_child(_stand_in)
	var focus := Rally.FAR_FROM_TOWN + Vector3(60, 0, -40)
	_menu_camera.position = focus + Vector3(-26, 9, 66)
	_menu_camera.look_at(focus)
	_menu_camera.fov = 40.0
	_menu_camera.h_offset = 0.0
	Planet.set_origin(focus)
	Planet.set_radius(2600.0)
	air.space = 0.0
	air.fixed_sun = Rally.SUN
	air.environment.fog_enabled = true


func _tiny_planet() -> void:
	_menu_camera.h_offset = _menu_offset()
	Planet.set_origin(Vector3.ZERO)
	Planet.set_radius(Planet.TINY_RADIUS)
	air.space = 1.0
	air.fixed_sun = _menu_sun()
	air.environment.fog_enabled = false
	air.sun.directional_shadow_max_distance = 460.0
	_set_margins(900.0)


## The menu shows the whole planet at once, bent far out of place. From up there nobody can see a door handle.
func _set_margins(margin: float) -> void:
	var from_orbit := margin > 100.0
	city.set_orbit(false)
	city.set_bend_margin(margin)
	city.set_detail("none" if from_orbit else Settings.quality)
	if from_orbit and state in [State.MENU, State.CREATING]:
		city.set_orbit(true)
	var too_small := from_orbit and Settings.quality == "low"
	crowd.visible = not too_small
	crowd.process_mode = Node.PROCESS_MODE_DISABLED if too_small else Node.PROCESS_MODE_INHERIT
	traffic.set_bend_margin(margin)


func _start_new() -> void:
	SaveSystem.forget_loaded_world()
	Ledger.start_new()
	Wardrobe.start_new()
	life.from_save({})
	state = State.CREATING
	var creator := Dresser.new(Dresser.Kind.CREATE)
	creator.confirmed.connect(func() -> void:
		GameClock.day = 1
		GameClock.hour = 9.0
		_reset_positions()
		_play_opening())
	_show(creator)


func _continue() -> void:
	_reset_positions()
	if not SaveSystem.load_game():
		_start_new()
		return
	rig.yaw = player.heading()
	_fly_in(false)


func _play_opening() -> void:
	state = State.OPENING
	_show(null)
	if _hud:
		_hud.queue_free()
		_hud = null
	crowd.settle_all()
	var opening := Opening.new()
	opening.main = self
	opening.camera = _menu_camera
	opening.finished.connect(func() -> void:
		opening.queue_free()
		_tiny_planet()
		_fly_in(true))
	_layer.add_child(opening)


## The planet unrolls into a street while the camera comes down to the player.
func _fly_in(first_time: bool) -> void:
	state = State.FLYING
	_set_margins(900.0)
	_show(null)
	crowd.settle_all()
	var from := _menu_camera.global_transform
	var sun_goal := Atmosphere.light_vector()
	var home := player.global_position
	rig.active = true
	rig.snap()
	rig.active = false
	var to := rig.camera.global_transform
	var lens := rig.camera.fov
	Sfx.play("swoosh", -4.0)
	var sun_from := _menu_sun().normalized()
	var fly := func(t: float) -> void:
		var e := t * t * (3.0 - 2.0 * t)
		var unroll := smoothstep(0.15, 1.0, t)
		Planet.set_radius(exp(lerpf(log(Planet.TINY_RADIUS), log(Planet.PLAY_RADIUS), unroll)))
		Planet.set_origin(home * smoothstep(0.0, 0.55, t))
		# Come in from high above and behind, level out at the end.
		var over := to.origin + Vector3(to.basis.z.x * 60.0, 120.0, to.basis.z.z * 60.0)
		var path := from.origin.lerp(over, smoothstep(0.0, 0.6, t)).lerp(to.origin, smoothstep(0.35, 1.0, t))
		var look := Vector3(0, -30, 0).lerp(to.origin - to.basis.z * 9.0, smoothstep(0.0, 0.7, t))
		var aim := Basis.looking_at((look - path).normalized(), Vector3.UP)
		_menu_camera.global_transform = Transform3D(aim.slerp(to.basis, smoothstep(0.8, 1.0, t)).orthonormalized(), path)
		_menu_camera.fov = lerpf(46.0, lens, e)
		_menu_camera.h_offset = lerpf(_menu_offset(), 0.0, smoothstep(0.0, 0.4, t))
		air.space = 1.0 - smoothstep(0.10, 0.55, t)
		air.fixed_sun = sun_from.slerp(sun_goal, smoothstep(0.1, 0.8, t)) if t < 0.999 else Vector3.ZERO
		air.environment.fog_enabled = t > 0.55
	var tween := create_tween()
	tween.tween_method(fly, 0.0, 1.0, 7.0 if first_time else 4.0)
	tween.tween_callback(_begin_play.bind(first_time))


func _begin_play(first_time: bool) -> void:
	state = State.PLAYING
	Planet.set_radius(Planet.PLAY_RADIUS)
	air.space = 0.0
	air.fixed_sun = Vector3.ZERO
	air.environment.fog_enabled = true
	air.set_quality(Settings.quality)
	_set_margins(24.0)
	rig.camera.current = true
	rig.active = true
	rig.snap()
	GameClock.running = true
	_hud = Hud.new()
	_hud.player = player
	_hud.goal = life.goal
	_layer.add_child(_hud)
	_hand_over()
	_autosave = AUTOSAVE_SECONDS
	Events.game_started.emit()
	_pay_prizes()
	if first_time:
		SaveSystem.save_game()
		Events.toast_requested.emit("Welcome to Central City. The scooter outside your building is yours.", "info")
		Events.toast_requested.emit("Red postboxes have delivery work if you need sols.", "info")


## Give control to the player.
func _hand_over() -> void:
	player.controllable = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _take_back() -> void:
	player.controllable = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _open_dresser(kind: Dresser.Kind) -> void:
	if state != State.PLAYING or (_screen and is_instance_valid(_screen)):
		return
	_take_back()
	_hud.visible = false
	var dresser := Dresser.new(kind)
	dresser.closed.connect(func() -> void:
		_show(null)
		_hud.visible = true
		_hand_over())
	_show(dresser)


func _open_shift() -> void:
	if state != State.PLAYING or (_screen and is_instance_valid(_screen)):
		return
	_take_back()
	_hud.visible = false
	var shift := Shift.new()
	shift.finished.connect(func(pay: int) -> void:
		_show(null)
		_hud.visible = true
		_hand_over()
		player.stand_up()
		life.end_shift(pay))
	_show(shift)


# ---- the rally ------------------------------------------------------------------

func _open_rally() -> void:
	if state not in [State.MENU, State.PLAYING] or rally:
		return
	_from_city = state == State.PLAYING
	state = State.RALLY
	_show(null)
	if _from_city:
		_take_back()
		_hud.visible = false
		GameClock.running = false
	if _world:
		_world.visible = false
		_world.process_mode = Node.PROCESS_MODE_DISABLED
	if _stand_in:
		_stand_in.queue_free()
		_stand_in = null
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	air.holiday = true
	air.space = 0.0
	air.fixed_sun = Rally.SUN
	air.environment.fog_enabled = true
	air.set_quality(Settings.quality)
	rally = Rally.new()
	rally.process_mode = Node.PROCESS_MODE_PAUSABLE
	rally.left.connect(_close_rally)
	add_child(rally)


func _close_rally() -> void:
	rally.queue_free()
	rally = null
	air.holiday = false
	if _world:
		_world.visible = true
		_world.process_mode = Node.PROCESS_MODE_PAUSABLE
	if not _from_city:
		show_menu()
		return
	state = State.PLAYING
	air.fixed_sun = Vector3.ZERO
	Planet.set_radius(Planet.PLAY_RADIUS)
	rig.camera.current = true
	rig.snap()
	GameClock.running = true
	_hud.visible = true
	_hand_over()
	_pay_prizes()


func _pay_prizes() -> void:
	var sum := RallyBook.collect()
	if sum > 0:
		Sfx.play("coins", -4.0)
		Events.toast_requested.emit("%d sols of rally prize money." % sum, "good")


func _pause() -> void:
	state = State.PAUSED
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var menu := Menus.PauseMenu.new()
	menu.resume.connect(_resume)
	menu.open_settings.connect(func() -> void: _open_settings(func() -> void: pass))
	menu.leave.connect(func() -> void:
		if not SaveSystem.save_game():
			Events.toast_requested.emit("The game could not be saved.", "warn")
		if player.mode == Player.Mode.RIDING:
			scooter.pace = 0.0
			scooter.leave()
		elif player.mode == Player.Mode.SEATED:
			player.stand_up()
		_through_dark(show_menu))
	_show(menu)


func _resume() -> void:
	state = State.PLAYING
	get_tree().paused = false
	_show(null)
	_hand_over()


func _through_dark(action: Callable) -> void:
	var was_controllable := player.controllable
	player.controllable = false
	var tween := create_tween()
	tween.tween_property(_fade, "color:a", 1.0, 0.28)
	tween.tween_callback(func() -> void: action.call())
	tween.tween_interval(0.25)
	tween.tween_property(_fade, "color:a", 0.0, 0.4)
	tween.tween_callback(func() -> void: player.controllable = was_controllable and state == State.PLAYING)


# ---- every frame ------------------------------------------------------------------

## The sun goes round with the camera, so the side of the planet we see always has daylight.
func _menu_sun() -> Vector3:
	return Vector3(sin(_orbit - 0.75), 0.62, cos(_orbit - 0.75))


func _menu_offset() -> float:
	return -70.0


func _process(delta: float) -> void:
	if state in [State.MENU, State.CREATING] and _world:
		_orbit += delta * 0.05
		var around := Vector3(sin(_orbit) * 285.0, 92.0, cos(_orbit) * 285.0)
		_menu_camera.position = around + Vector3(0, -Planet.TINY_RADIUS, 0)
		_menu_camera.look_at(Vector3(0, -Planet.TINY_RADIUS + 6.0, 0))
		_menu_camera.fov = 46.0
		_menu_camera.h_offset = _menu_offset()
		air.fixed_sun = _menu_sun()
		_look_again -= delta
		if _look_again <= 0.0:
			_look_again = 0.2
			city.hide_far_side(_menu_camera.position)
			traffic.hide_far_side(_menu_camera.position)
	_mix_sound()
	if state == State.PLAYING:
		_autosave -= delta
		if _autosave <= 0.0:
			_autosave = AUTOSAVE_SECONDS
			SaveSystem.save_game()


func _mix_sound() -> void:
	var in_city := state in [State.PLAYING, State.PAUSED, State.OPENING]
	var tune := in_city and state != State.OPENING and not radio.playing()
	var at := player.global_position if player else Vector3.ZERO
	var night := 1.0 if GameClock.is_night() else 0.0
	var racing := state == State.RALLY
	Sfx.loop("music_rally", 0.5 if racing else 0.0, "Music")
	Sfx.loop("music_menu", 0.0 if state in [State.PLAYING, State.PAUSED, State.RALLY] else 0.85, "Music")
	Sfx.loop("music_day", 0.55 * (1.0 - night) if tune else 0.0, "Music")
	Sfx.loop("music_night", 0.55 * night if tune else 0.0, "Music")
	Sfx.loop("city", 0.5 * (1.0 - smoothstep(80.0, 150.0, at.length())) if in_city else 0.0)
	Sfx.loop("birds", 0.4 * (1.0 - night) * (1.0 - GameClock.rain) if in_city else 0.0)
	Sfx.loop("crickets", 0.35 * night * (1.0 - GameClock.rain) if in_city else 0.0)
	Sfx.loop("sea", 0.75 * smoothstep(60.0, 125.0, at.z) if in_city else (0.25 if racing else 0.0))
	Sfx.loop("rain", 0.8 * GameClock.rain if in_city else 0.0)


func _unhandled_input(event: InputEvent) -> void:
	if state == State.PLAYING and _screen == null:
		if event.is_action_pressed("pause"):
			get_viewport().set_input_as_handled()
			_pause()
		elif event.is_action_pressed("wardrobe") and player.mode == Player.Mode.FOOT:
			_open_dresser(Dresser.Kind.WARDROBE)
		elif event is InputEventMouseButton and event.is_pressed() and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif state == State.PAUSED and event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		_resume()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and state in [State.PLAYING, State.PAUSED]:
		SaveSystem.save_game()
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT and state == State.PLAYING and _screen == null:
		if not OS.has_feature("editor") and DisplayServer.get_name() != "headless" and not OS.has_environment("ROAMSA_NO_FOCUS_PAUSE"):
			_pause()
