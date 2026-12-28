extends Node
## Presses random buttons for a while and watches for trouble: script errors, falling out of the world, impossible balances.
##   godot --headless --path game --fixed-fps 60 res://tests/monkey.tscn -- minutes seed

const HOLD: Array[String] = ["move_forward", "move_back", "move_left", "move_right", "sprint", "look_left", "look_right"]
const TAP: Array[String] = ["jump", "interact", "interact", "interact", "wardrobe", "wave", "dance", "pause", "radio", "horn", "zoom_in", "zoom_out"]

var main: Node3D
var problems := 0
var seen := {}
var did := {}
var walked := 0.0
var _last := Vector3.ZERO
var _still := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var args := OS.get_cmdline_user_args()
	var minutes := float(args[0]) if args.size() > 0 else 5.0
	seed(int(args[1]) if args.size() > 1 else 1)
	SaveSystem.path = "user://monkey_test.json"
	RallyBook.path = "user://rally_play_test.json"
	RallyBook.load_book()
	Settings.path = "user://monkey_settings.cfg"  # It will change the settings too. Leave the real ones alone.
	main = (load("res://main.tscn") as PackedScene).instantiate()
	get_parent().add_child.call_deferred(main)
	await get_tree().create_timer(1.0).timeout
	main._start_new()
	main._screen.confirmed.emit()
	await get_tree().create_timer(0.5).timeout
	await _tap("interact")
	await get_tree().create_timer(8.0).timeout
	Events.place_entered.connect(func(place: String) -> void: seen[place] = true)
	Events.vehicle_entered.connect(func(vehicle: Node3D) -> void: _count("rode a " + vehicle.kind))
	Events.transaction_made.connect(func(entry: Dictionary) -> void: _count(entry["reason"]))
	Events.dialogue_requested.connect(func(who: String, _job: String, _line: String) -> void: _count("talked to " + who))
	var left := minutes * 60.0
	while left > 0.0:
		var step := randf_range(0.2, 2.5)
		left -= step
		for action in HOLD:
			if randf() < (0.62 if action == "move_forward" else 0.16):
				Input.action_press(action)
			else:
				Input.action_release(action)
		if randf() < 0.55:
			await _tap(TAP.pick_random())
		if randf() < 0.30:
			await _visit()
		await get_tree().create_timer(step, true, false, true).timeout
		_press_a_button()
		_look_for_trouble()
	for action in HOLD:
		Input.action_release(action)
	print("%.0f minutes, day %d, %d sols, %.1f km" % [minutes, GameClock.day, Ledger.balance(), walked / 1000.0])
	print("places: ", ", ".join(seen.keys()))
	print("did: ", did)
	print("trouble: ", problems)
	get_tree().quit(1 if problems > 0 else 0)


## Random walking rarely finds a lift. Go to something usable and use it.
func _visit() -> void:
	if main.state != main.State.PLAYING or main.player.mode != Player.Mode.FOOT or not main.player.controllable:
		return
	var thing: Interactable = get_tree().get_nodes_in_group("interactable").pick_random()
	var text := thing.text()
	if text.is_empty() or thing.get_parent() is Vehicle and randf() < 0.5:
		return
	main.player.place(thing.global_position + Vector3(randf_range(-0.4, 0.4), 0.25, randf_range(-0.4, 0.4)), randf() * TAU)
	await get_tree().create_timer(0.4, true, false, true).timeout
	_count("used: " + text)
	await _tap("interact")


func _count(what: String) -> void:
	did[what] = int(did.get(what, 0)) + 1


func _tap(action: String) -> void:
	for down: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = down
		Input.parse_input_event(event)
		await get_tree().process_frame


## Screens are used too, but never "quit to menu", which would end the run.
func _press_a_button() -> void:
	var buttons: Array = main._layer.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.is_visible_in_tree() and not b.disabled and not ("quit" in b.text.to_lower() or "exit" in b.text.to_lower()))
	if not buttons.is_empty():
		(buttons.pick_random() as Button).pressed.emit()


func _look_for_trouble() -> void:
	var at: Vector3 = main.player.global_position
	if not at.is_finite() or at.y < -4.0 or at.y > 70.0 or Vector2(at.x, at.z).length() > 260.0:
		problems += 1
		print("TROUBLE player at ", at)
		main.player.place(Vector3(0, 0.4, 30), 0.0)
	var moved := at.distance_to(_last)
	walked += moved if moved < 60.0 else 0.0
	_last = at
	# Not moving for a long time while in control means something is holding the player.
	_still = _still + 1 if main.state == main.State.PLAYING and main.player.controllable and moved < 0.05 and main.player.mode == Player.Mode.FOOT else 0
	if _still == 14:
		problems += 1
		print("TROUBLE stuck at ", at)
	if Ledger.balance() < 0:
		problems += 1
		print("TROUBLE balance ", Ledger.balance())
	if main.state not in [main.State.PLAYING, main.State.PAUSED]:
		problems += 1
		print("TROUBLE state ", main.state)
