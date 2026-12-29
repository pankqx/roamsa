extends Node
## Headless tests. Exit code 0 means everything passed.
##   godot --headless --path game res://tests/run_tests.tscn

## A script error stops a function halfway but not the game, so count them as failures.
class ErrorCounter:
	extends Logger
	var errors: Array[String] = []

	func _log_error(_function: String, file: String, line: int, code: String, rationale: String, _editor: bool, type: int, _backtraces: Array[ScriptBacktrace]) -> void:
		if type == Logger.ERROR_TYPE_SCRIPT or type == Logger.ERROR_TYPE_SHADER:
			errors.append("%s:%d %s %s" % [file, line, code, rationale])


var _errors := ErrorCounter.new()
var _passed := 0
var _failed := 0


func _ready() -> void:
	OS.add_logger(_errors)
	SaveSystem.path = "user://test_save.json"
	RallyBook.path = "user://test_rally.json"
	for method: Dictionary in get_method_list():
		if String(method["name"]).begins_with("test_"):
			_fresh()
			@warning_ignore("redundant_await")
			await call(method["name"])
	check(_errors.errors.is_empty(), "no script errors: " + "; ".join(_errors.errors))
	_clean()
	print("\n%d passed, %d failed" % [_passed, _failed])
	get_tree().quit(1 if _failed > 0 else 0)


func check(condition: bool, what: String) -> void:
	if condition:
		_passed += 1
	else:
		_failed += 1
		printerr("FAILED: " + what)


func _clean() -> void:
	for suffix: String in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(SaveSystem.path + suffix):
			DirAccess.remove_absolute(SaveSystem.path + suffix)


func _fresh() -> void:
	_clean()
	SaveSystem.forget_loaded_world()
	Ledger.start_new()
	Wardrobe.start_new()
	GameClock.hour = 8.5
	GameClock.day = 1


func _write(text: String, suffix := "") -> void:
	var file := FileAccess.open(SaveSystem.path + suffix, FileAccess.WRITE)
	file.store_string(text)
	file.close()


# ---- money and ownership ------------------------------------------------------

func test_buying_moves_money_and_goods_together() -> void:
	var before := Ledger.balance()
	check(Ledger.purchase("tee_sea") == Ledger.OK, "an affordable item can be bought")
	check(Ledger.balance() == before - int(Catalog.item("tee_sea")["price"]), "the price is taken once")
	check(Wardrobe.owns("tee_sea"), "the item arrives")


func test_buying_twice_is_refused_and_free() -> void:
	Ledger.purchase("tee_sea")
	var before := Ledger.balance()
	check(Ledger.purchase("tee_sea") == Ledger.ALREADY_OWNED, "a second purchase is refused")
	check(Ledger.balance() == before, "a refused purchase costs nothing")


func test_cannot_spend_more_than_you_have() -> void:
	Ledger.pay(Ledger.balance() - 10, "test")
	check(Ledger.purchase("jacket_race") == Ledger.NOT_ENOUGH, "too expensive is refused")
	check(Ledger.balance() == 10 and not Wardrobe.owns("jacket_race"), "nothing changes on refusal")


func test_bad_amounts_are_refused() -> void:
	var before := Ledger.balance()
	check(Ledger.pay(-500, "cheat") == Ledger.INVALID_AMOUNT, "a negative payment cannot create money")
	check(Ledger.earn(-5, "cheat") == Ledger.INVALID_AMOUNT, "negative earnings are refused")
	check(Ledger.earn(0, "nothing") == Ledger.INVALID_AMOUNT, "zero earnings are refused")
	check(Ledger.earn(Ledger.MAX_BALANCE, "overflow") == Ledger.INVALID_AMOUNT, "the balance cannot overflow")
	check(Ledger.purchase("no_such_item") == Ledger.UNKNOWN_ITEM, "unknown items are refused")
	check(Ledger.balance() == before, "the balance never moved")


func test_every_transaction_is_recorded() -> void:
	Ledger.purchase("tee_sea")
	Ledger.earn(50, "Tip")
	var log := Ledger.history()
	check(log.size() == 2 and int(log[1]["change"]) == 50 and int(log[1]["balance"]) == Ledger.balance(), "the log matches the balance")
	log.clear()
	check(Ledger.history().size() == 2, "callers cannot edit the log")


func test_can_only_wear_what_you_own() -> void:
	check(not Wardrobe.equip("top", "jacket_race"), "an unowned item cannot be worn")
	check(not Wardrobe.equip("shoes", "tee_sun"), "a top cannot go on your feet")
	check(not Wardrobe.equip("top", ""), "a top cannot be removed")
	check(Wardrobe.equip("accessory", "glasses_ink") and Wardrobe.equip("accessory", ""), "accessories go on and off")
	check(not Wardrobe.set_body("skin", "#00ff00"), "only offered body colours are accepted")


# ---- saving ------------------------------------------------------------------------

func test_save_and_load_round_trip() -> void:
	Ledger.purchase("kurta_peacock")
	Wardrobe.equip("top", "kurta_peacock")
	Wardrobe.set_body("skin", Wardrobe.SKINS[7])
	GameClock.hour = 22.25
	GameClock.day = 4
	var sols := Ledger.balance()
	check(SaveSystem.save_game(), "saving works")
	_scramble()
	check(SaveSystem.load_game(), "loading works")
	check(Ledger.balance() == sols, "sols survive")
	check(Wardrobe.worn("top") == "kurta_peacock" and Wardrobe.body("skin") == Wardrobe.SKINS[7], "the outfit survives")
	check(absf(GameClock.hour - 22.25) < 0.01 and GameClock.day == 4, "the time survives")


func _scramble() -> void:
	Ledger.start_new()
	Wardrobe.start_new()
	GameClock.hour = 1.0
	GameClock.day = 1


func test_damaged_save_uses_the_backup() -> void:
	Ledger.pay(200, "test")
	SaveSystem.save_game()
	SaveSystem.save_game()
	_write("{ this is not json")
	Ledger.start_new()
	check(SaveSystem.load_game(), "the backup loads")
	check(Ledger.balance() == 1000, "the backup has the right balance")


func test_no_save_is_not_a_crash() -> void:
	check(not SaveSystem.has_save(), "no save is reported as no save")
	check(not SaveSystem.load_game(), "loading nothing fails politely")
	_write("")
	check(not SaveSystem.load_game(), "an empty file fails politely")
	_write("[1, 2, 3]")
	check(not SaveSystem.load_game(), "the wrong shape fails politely")


func test_hostile_values_fall_back() -> void:
	_write(JSON.stringify({"version": 1, "ledger": {"balance": -900, "log": "x"}, "clock": {"hour": 99, "day": "tuesday", "weather": "lava"},
		"wardrobe": {"owned": ["nope", 5, "tee_sea"], "worn": {"top": "jacket_race", "hair": 3}, "body": {"skin": "javascript"}}, "world": 7}))
	check(SaveSystem.load_game(), "a strange save still loads")
	check(Ledger.balance() == 0, "a negative balance becomes zero")
	check(GameClock.hour < 24.0 and GameClock.day == 1 and GameClock.weather == "clear", "time and weather fall back")
	check(Wardrobe.owns("tee_sea") and not Wardrobe.owns("nope"), "only real items are kept")
	check(Wardrobe.worn("top") == Wardrobe.START["top"], "an unowned outfit is not worn")


func test_newer_saves_are_left_alone() -> void:
	_write(JSON.stringify({"version": 999}))
	check(not SaveSystem.load_game(), "a save from a newer version is not guessed at")


# ---- content -------------------------------------------------------------------------

func test_catalog_is_complete() -> void:
	check(Catalog.items.size() > 30, "there is a catalogue")
	var hex := RegEx.create_from_string("^#[0-9a-fA-F]{6}$")
	for item: Dictionary in Catalog.items.values():
		var id := String(item["id"])
		check(item["slot"] in Wardrobe.SLOTS, id + " has a known slot")
		check(Avatar.has_mesh(item["mesh"]), id + " uses a mesh that exists")
		check(String(item["mesh"]).begins_with({"accessory": "acc"}.get(item["slot"], item["slot"])), id + " is in the right slot")
		check(String(item.get("print", "")) in Avatar.PRINTS, id + " uses a print that exists")
		check(int(item["price"]) >= 0 and (int(item["price"]) > 0 or item.get("starter", false)), id + " has a fair price")
		check((item["colors"] as Array).all(func(c: String) -> bool: return c.is_empty() or hex.search(c) != null), id + " has valid colours")
	for slot: String in Wardrobe.START:
		var id := String(Wardrobe.START[slot])
		check(id.is_empty() or Wardrobe.owns(id), "a new player owns their starting " + slot)


func test_citizens_are_complete() -> void:
	var seen := {}
	for person: Dictionary in Catalog.citizens:
		var id := String(person["id"])
		check(not seen.has(id), id + " is unique")
		seen[id] = true
		for slot in Wardrobe.SLOTS:
			var item_id := String(person["look"].get(slot, ""))
			check((item_id.is_empty() and slot in Wardrobe.OPTIONAL) or Catalog.item(item_id).get("slot", "") == slot, "%s wears a real %s" % [id, slot])
		check((person["day"] as Array).size() > 0, id + " has a day")
		for step: Array in person["day"]:
			check(Catalog.places.has(step[1]), "%s goes to a real place: %s" % [id, step[1]])
			check(float(step[0]) >= 0.0 and float(step[0]) < 24.0, id + " keeps real hours")
		for line: String in person["lines"]:
			check(line.length() <= 90, id + " keeps it short")


func test_city_layout_is_complete() -> void:
	for entry: Array in Catalog.city["buildings"]:
		check(ResourceLoader.exists(City.MODELS % entry[0]), "building exists: " + String(entry[0]))
	for model: String in Catalog.city["props"]:
		check(ResourceLoader.exists(City.MODELS % model), "prop exists: " + model)
	var nodes := Catalog.nodes.size()
	for link: Array in Catalog.links:
		check(int(link[0]) < nodes and int(link[1]) < nodes, "walkway links point at real nodes")
	for place: String in Catalog.places:
		check((Catalog.places[place] as Array).all(func(n: float) -> bool: return int(n) < nodes), place + " points at real nodes")


func test_planet_wrap_keeps_the_player_still() -> void:
	Planet.set_origin(Vector3(12, 0, -40))
	Planet.set_radius(Planet.PLAY_RADIUS)
	check(Planet.wrap(Vector3(12, 1.7, -40)).is_equal_approx(Vector3(12, 1.7, -40)), "nothing moves at the origin")
	check(Planet.wrap(Vector3(13, 0, -40)).distance_to(Vector3(13, 0, -40)) < 0.01, "a step away is still where physics says")
	check(Planet.wrap(Vector3(162, 0, -40)).y < -10.0, "the far end of the street dips")
	Planet.set_origin(Vector3.ZERO)


# ---- the real game, played by script ------------------------------------------------------

var _main: Node3D


func _start_world() -> void:
	if _main:
		return
	Engine.time_scale = 1.0
	_main = (load("res://main.tscn") as PackedScene).instantiate()
	add_child(_main)
	while _main.state != _main.State.MENU:
		await get_tree().process_frame
	Ledger.start_new()
	Wardrobe.start_new()
	_main._show(null)
	_main._begin_play(false)
	await _wait(0.3)


func _wait(seconds: float) -> void:
	for i in int(seconds * Engine.physics_ticks_per_second):
		await get_tree().physics_frame


func _put(at: Vector3, yaw := 0.0) -> void:
	var player: Player = _main.player
	if player.mode == Player.Mode.RIDING:
		player.vehicle.pace = 0.0
		player.vehicle.leave()
	elif player.mode == Player.Mode.SEATED:
		player.stand_up()
	player.place(at, yaw)
	_main.rig.yaw = yaw
	_main.rig.snap()
	await _wait(0.2)


func _press(actions: Array, seconds: float) -> void:
	for a: String in actions:
		Input.action_press(a)
	await _wait(seconds)
	for a: String in actions:
		Input.action_release(a)


func test_there_is_no_evening() -> void:
	GameClock.running = true
	for nights: bool in [true, false]:
		Settings.nights = nights
		GameClock.day = 1
		GameClock.hour = 9.0
		var evening := 0
		var dark := 0
		for i in 60 * 60:
			GameClock._process(1.0)
			evening += 1 if GameClock.hour >= GameClock.EVENING and GameClock.hour < GameClock.NIGHT else 0
			dark += 1 if GameClock.is_night() else 0
		check(evening == 0, "the clock is never in the evening")
		check(GameClock.day >= 4, "days still pass, got day %d" % GameClock.day)
		check((dark > 0) == nights, "nights come only when switched on, %d dark seconds" % dark)
	Settings.nights = true
	GameClock.running = false
	for wanted: float in [16.0, 17.5, 18.4, 19.0, 20.9]:
		GameClock.hour = wanted
		check(GameClock.hour < GameClock.EVENING or GameClock.hour >= GameClock.NIGHT, "asking for %.1f gives %.1f" % [wanted, GameClock.hour])
	for key: Array in Atmosphere.DAY:
		var top := Color(key[1])
		var horizon := Color(key[2])
		check(top.b > top.r + 0.15 and top.g > top.r, "the sky at %.1f is teal above" % key[0])
		check(horizon.s < 0.25 and horizon.v > 0.88 and horizon.r - horizon.g < 0.08, "and pale cream below, never orange or pink")


func test_the_planet_beyond_the_city() -> void:
	var wilds := Wilds.new(0.5)
	add_child(wilds)
	for land: Array in Wilds.LANDS:
		var name: String = land[0]
		var centre := Vector3(land[1], 0, land[2])
		check(wilds.height_at(name, centre) > 20.0, "%s rises out of the sea" % name)
		check(wilds.height_at(name, centre + Vector3(land[3] * 1.05, 0, 0)) < 0.0, "and its shore ends before its edge")
		check(centre.z > 140.0, "%s lies out to sea, where the beach looks" % name)
		check(centre.distance_to(Rally.FAR_FROM_TOWN) > 2000.0, "and well away from the rally")
		var ground := (wilds.lands[name]["node"] as Node3D).get_node("Ground") as MeshInstance3D
		check(ground and ground.mesh.get_surface_count() == 1, "%s has its ground" % name)
		for other: Array in Wilds.LANDS:
			if other != land:
				check(centre.distance_to(Vector3(other[1], 0, other[2])) > 0.6 * (land[3] + other[3]), "%s and %s keep apart" % [name, other[0]])
	for spot: Vector3 in [Vector3(0, 0, 162), Vector3(-75, 0, 102), Vector3(75, 0, 102), Vector3(0, 0, 220)]:
		var dry := false
		for land: Array in Wilds.LANDS:
			dry = dry or wilds.height_at(land[0], spot) > -1.0
		check(not dry, "the sea off the beach stays open at %s" % spot)
	wilds.queue_free()


func test_animals_keep_to_their_places() -> void:
	var animals := Wildlife.new()
	add_child(animals)
	for i in 600:
		animals._physics_process(1.0 / 30.0)
		animals._process(1.0 / 30.0)
	var grazers := 0
	for w: Wildlife.Walker in animals._walkers:
		check(is_finite(w.at.x) and is_finite(w.at.z), "a %s stays somewhere real" % w.kind)
		if w.kind == "dog":
			var nearest := 1e9
			for node: Vector3 in animals._nodes:
				nearest = minf(nearest, Vector2(node.x - w.at.x, node.z - w.at.z).length())
			check(nearest < 12.0, "a dog keeps to the streets, %.1f m from one" % nearest)
		else:
			grazers += 1
			check(Vector2(w.at.x - w.home.x, w.at.z - w.home.z).length() < w.roam + 3.0, "a %s stays in its field" % w.kind)
	check(grazers >= 8, "there are cows and goats, %d of them" % grazers)
	var kinds: Array = animals._kinds.keys()
	for wanted: String in ["cow", "dog", "goat", "gull", "butterfly", "eagle", "parrot"]:
		check(wanted in kinds, "%s are drawn" % wanted)
	animals.queue_free()


func test_shift_rules_and_pay() -> void:
	check(Catalog.shift_rules.size() >= 4, "there are shift rules to choose from")
	var every: Array = []
	for roof in Shift.ROOFS:
		for color: String in Shift.COLORS:
			for floors in Shift.FLOORS:
				every.append({"roof": roof, "color": color, "floors": floors})
	for rule: Dictionary in Catalog.shift_rules:
		var yes := every.filter(func(permit: Dictionary) -> bool: return Shift.allowed(rule, permit)).size()
		check(yes >= 4 and every.size() - yes >= 4, "rule %s allows some permits and refuses others, %d of %d" % [rule["id"], yes, every.size()])
	check(Shift.allowed({"yes": [{"roof": ["flat"]}], "no": [{"color": ["rose"]}]}, {"roof": "flat", "color": "teal", "floors": 2}), "a flat teal roof passes")
	check(not Shift.allowed({"yes": [{"roof": ["flat"]}], "no": [{"color": ["rose"]}]}, {"roof": "flat", "color": "rose", "floors": 2}), "a flat rose roof does not")
	check(Shift.pay_for(-5) == 0 and Shift.pay_for(9999) == Shift.pay_for(Shift.CARDS), "pay cannot leave its limits")


func test_sharpness_follows_the_computer() -> void:
	var settings: Node = (load("res://autoload/settings.gd") as GDScript).new()
	add_child(settings)
	var scale := func() -> float: return get_viewport().scaling_3d_scale
	settings.quality = "low"
	settings.apply()
	var start: float = scale.call()
	for i in 3:
		settings._judge(33.0 - i * 6.0)
	check(scale.call() < start, "a slow computer gets fewer pixels")
	settings.apply()
	settings._tried = 0.0
	settings._judge(33.0)
	settings._judge(33.0)
	check(is_equal_approx(scale.call(), start), "pixels come back when taking them away did not help")
	settings._hold = 0
	settings._patience = 3
	for i in 20:
		settings._judge(16.7)
	check(is_equal_approx(scale.call(), 1.0), "a fast computer gets the full picture")
	settings.free()
	Settings.apply()


func test_buildings_have_light_twins() -> void:
	for entry: Array in Catalog.city["buildings"]:
		var twin := City.MODELS % (String(entry[0]) + "_far")
		check(ResourceLoader.exists(twin), "%s has a light version" % entry[0])
		if ResourceLoader.exists(twin):
			var a := City.mesh(entry[0]).get_aabb()
			var b := City.mesh(String(entry[0]) + "_far").get_aabb()
			check(a.size.distance_to(b.size) < 2.5, "%s keeps its outline from a distance: %s, %s" % [entry[0], a.size, b.size])


# ---- jugaad rally ------------------------------------------------------------------

func test_rally_levels_are_well_formed() -> void:
	var ids := {}
	var track := RallyTrack.new()
	for level: Dictionary in Rally.levels():
		var id := String(level["id"])
		check(not ids.has(id), "rally level %s appears once" % id)
		ids[id] = true
		check(Catalog.rally["vehicles"].has(level["car"]), "%s uses a known vehicle" % id)
		check(level.has("drive"), "%s has a drive that proves it can be finished. Run tests/rally_solve.tscn" % id)
		for piece: Dictionary in level["pieces"]:
			check(track.has_method("_make_" + String(piece["t"])), "%s: piece %s exists" % [id, piece["t"]])
	track.free()


func test_rally_levels_can_be_finished() -> void:
	var lab := RallyLab.new()
	add_child(lab)
	await get_tree().physics_frame
	for level: Dictionary in Rally.levels():
		if not level.has("drive"):
			continue
		# The stored drive, and the same drive with a slightly clumsy foot, so that a tiny difference between computers does not matter.
		var drives: Array = [level["drive"]]
		for i in 11:
			drives.append(RallyLab.shaky(level["drive"], 0.03))
		var results: Array = await lab.run(level, drives, 60.0)
		var finished := results.filter(func(r: Dictionary) -> bool: return r["done"]).size()
		check(finished > 0, "%s can be finished, %d of %d got there" % [level["id"], finished, drives.size()])
	lab.queue_free()
	await get_tree().process_frame


## The solver works in a lab of its own. This drives the real game, and looks at what happens after the finish.
func test_rally_after_the_finish() -> void:
	RallyBook.path = "user://test_rally.json"
	RallyBook.load_book()
	var rally := Rally.new()
	add_child(rally)
	rally._hud._close_list()
	for level: int in [0, 1, 4, 9, 16, 20]:
		var data: Dictionary = Rally.levels()[level]
		for attempt in 3:
			rally.pedal = 0.0
			rally.load_level(level)
			var now := 0.0
			while now < 45.0 and rally.phase < Rally.Phase.FAILED:
				rally.pedal = RallyLab.pedal_at(data["drive"], now)
				await get_tree().physics_frame
				now += 1.0 / Rally.TICKS
			if rally.phase == Rally.Phase.WON:
				break
		check(rally.phase == Rally.Phase.WON, "%s can be won in the real game" % data["id"])
		for i in Rally.TICKS * 4:
			await get_tree().physics_frame
		var height := rally.car.place_now().y - float(data["finish"][1])
		check(height > 0.0 and height < 4.0, "%s: the car stops on the road after the finish, %.1f m above it" % [data["id"], height])
	rally.free()
	DirAccess.remove_absolute(RallyBook.path)
	RallyBook.load_book()


func test_rally_book_survives_bad_files() -> void:
	RallyBook.path = "user://test_rally.json"
	for text: String in ["", "not json", "[]", '{"best": 5, "skipped": [], "unpaid": "lots"}', '{"best": {"first_gear": -3, "made_up": 9}, "unpaid": 1e30}']:
		var file := FileAccess.open(RallyBook.path, FileAccess.WRITE)
		file.store_string(text)
		file.close()
		RallyBook.load_book()
		check(RallyBook.count() == 0, "a bad rally file gives no finished levels: " + text)
	DirAccess.remove_absolute(RallyBook.path)
	RallyBook.load_book()
	check(RallyBook.is_open(0) and not RallyBook.is_open(1), "only the first level is open at the start")
	var first := String(Rally.levels()[0]["id"])
	check(RallyBook.finished(first, 9.0) > 0 and RallyBook.finished(first, 8.0) == 0, "the prize is paid once")
	check(is_equal_approx(RallyBook.best(first), 8.0) and RallyBook.is_open(1), "the best time stays and the next level opens")
	RallyBook.load_book()
	check(RallyBook.done(first), "progress is still there after a restart")
	var before := Ledger.balance()
	var paid := RallyBook.collect()
	check(paid > 0 and Ledger.balance() == before + paid and RallyBook.collect() == 0, "prizes reach the ledger once")
	DirAccess.remove_absolute(RallyBook.path)
	RallyBook.load_book()


func test_world_rally_from_the_city() -> void:
	await _start_world()
	RallyBook.path = "user://test_rally.json"
	DirAccess.remove_absolute(RallyBook.path)
	RallyBook.load_book()
	await _put(CityLife.RALLY_GATE, 0.0)
	var sols := Ledger.balance()
	_main._open_rally()
	await _wait(0.3)
	var rally: Rally = _main.rally
	check(rally != null and not _main._world.visible and not _main.player.controllable, "the rally opens and the city steps aside")
	rally._hud._close_list()
	rally.load_level(0)
	for part: Array in Rally.levels()[0]["drive"]:
		if rally.phase == Rally.Phase.WON:
			break
		rally.pedal = float(part[0]) if float(part[0]) != 0.0 else 0.0001
		await _wait(minf(float(part[1]), 20.0))
	rally.pedal = 1.0
	for i in 20:
		if rally.phase == Rally.Phase.WON:
			break
		await _wait(1.0)
	check(rally.phase == Rally.Phase.WON, "level 1 can be won in the real game")
	rally.next()
	check(rally.level == 1 and rally.phase == Rally.Phase.READY, "then level 2 begins")
	rally.car.fall_apart("crash")
	check(rally.phase == Rally.Phase.FAILED, "a crash ends the run")
	await _wait(Rally.RETRY_AFTER + 0.3)
	check(rally.phase != Rally.Phase.FAILED and rally.tries == 2, "and the next try starts by itself")
	rally.leave()
	await _wait(0.3)
	check(_main.rally == null and _main._world.visible and _main.player.controllable and _main.state == _main.State.PLAYING, "leaving brings the city back")
	check(Ledger.balance() > sols, "with the prize money")
	check(Engine.physics_ticks_per_second == 60, "and the normal pace of physics")
	DirAccess.remove_absolute(RallyBook.path)


func test_world_office_shift() -> void:
	await _start_world()
	GameClock.day = 3
	GameClock.hour = 9.0
	await _put(CityLife.OFFICE_DOOR, PI)
	await _wait(0.5)
	check(absf(_main.player.global_position.y - 44.3) < 0.25, "Level 12 has a floor, player at %.2f" % _main.player.global_position.y)
	await _press(["move_forward"], 3.0)
	check(_main.player.global_position.z < -14.0 and _main.player.global_position.y > 44.0, "and glass that stops you")
	var before := Ledger.balance()
	_main.life._start_shift(_main.player)
	await _wait(0.2)
	var shift: Shift = _main._screen
	check(shift != null and _main.player.mode == Player.Mode.SEATED, "the desk starts a shift")
	for i in Shift.CARDS:
		shift._stamp(Shift.allowed(shift.current_rule(), shift.current_permit()))
		await _wait(0.4)
	shift.finished.emit(Shift.pay_for(shift._right_count))
	await _wait(0.3)
	check(Ledger.balance() == before + Shift.pay_for(Shift.CARDS), "a perfect shift pays in full, got %d" % (Ledger.balance() - before))
	check(GameClock.hour > 11.9 and _main.player.mode == Player.Mode.FOOT, "hours pass and the player stands up")
	check(_main.life._shifts_left() == 1, "one shift left today")
	_main.life.end_shift(0)
	check(_main.life._shifts_left() == 0 and _main.life._desk_prompt() == "Enough work for today", "then the desk closes")
	GameClock.day = 4
	GameClock.hour = 9.0
	check(_main.life._shifts_left() == 2, "and opens again the next day")


func test_world_streets_stay_busy() -> void:
	await _start_world()
	GameClock.hour = 12.0
	await _put(Vector3(48, 0.4, 5), 0.0)
	await _wait(30.0)
	var near := 0
	for person: Citizen in _main.crowd.people:
		check(person.global_position.is_finite() and person.global_position.length() < 260.0, "%s is still in the city" % person.name)
		if person.global_position.distance_to(_main.player.global_position) < 90.0:
			near += 1
	check(near >= 14, "there are people around the player, got %d" % near)


func test_world_every_walkway_has_ground() -> void:
	await _start_world()
	var space: PhysicsDirectSpaceState3D = _main.get_world_3d().direct_space_state
	var bad := 0
	for i in Catalog.nodes.size():
		var n: Array = Catalog.nodes[i]
		var at := Vector3(n[0], n[1], n[2])
		var ray := PhysicsRayQueryParameters3D.create(at + Vector3(0, 1.5, 0), at - Vector3(0, 1.0, 0), 1)
		var hit := space.intersect_ray(ray)
		if hit.is_empty() or absf(hit["position"].y - at.y) > 0.35:
			bad += 1
			printerr("  no floor at walkway node %d %s" % [i, at])
	check(bad == 0, "every walkway node stands on something (%d bad)" % bad)


func test_world_open_buildings_can_be_entered() -> void:
	await _start_world()
	await _put(Vector3(48, 0.3, 8.5), PI)
	await _press(["move_forward"], 3.2)
	check(_main.player.global_position.z > 19.0, "walk into Loom & Lane as far as the counter")
	check(_main.player.target != null and _main.player.target.text() == "Browse clothes", "the counter offers clothes")
	await _put(Vector3(51, 0.3, -7.5), 0.0)
	await _press(["move_forward"], 3.4)
	check(_main.player.global_position.z < -19.0, "walk into Zenith House as far as reception")
	await _put(CityLife.FLAT_DOOR, PI)
	check(_main.player.global_position.y > 7.5, "the flat has a floor")
	await _press(["move_forward"], 2.4)
	check(_main.player.global_position.y > 7.5 and _main.player.global_position.z > -17.0, "walk through the flat")
	await _put(Vector3(-50, 7.99, -11.0), PI)
	await _press(["move_forward", "sprint"], 2.0)
	check(_main.player.global_position.y > 7.5, "the balcony rail holds")


func test_world_running_and_jumping() -> void:
	await _start_world()
	await _put(Vector3(0, 0.3, 70), 0.0)
	await _press(["move_forward"], 2.0)
	check(absf(_main.player.speed() - Catalog.balance("player/run_speed")) < 0.3 or _main.player.global_position.z < 62.0, "running covers ground")
	var floor_y: float = _main.player.global_position.y
	Input.action_press("jump")
	var peak := floor_y
	for i in 45:
		await get_tree().physics_frame
		peak = maxf(peak, _main.player.global_position.y)
	Input.action_release("jump")
	check(peak - floor_y > 1.0 and peak - floor_y < 1.6, "a held jump is about 1.25 m, got %.2f" % (peak - floor_y))
	await _wait(0.6)
	check(_main.player.is_on_floor(), "and comes back down")


## Traffic is random. Tests about driving should not depend on who is in the way.
func _clear_traffic() -> void:
	for body: Node in _main.traffic.get_children():
		if body is AnimatableBody3D:
			(body as AnimatableBody3D).collision_layer = 0


func test_world_scooter_ride_and_fuel() -> void:
	await _start_world()
	var scooter: Scooter = _main.scooter
	scooter.global_position = Vector3(-3, 0.2, 72)
	scooter.rotation.y = 0.0
	scooter.fuel = 3.0
	await _put(Vector3(-4.0, 0.3, 72), 0.0)
	_clear_traffic()
	scooter.enter(_main.player)
	check(_main.player.mode == Player.Mode.RIDING, "getting on works")
	await _press(["move_forward"], 2.0)
	check(scooter.pace > 8.0 and scooter.global_position.z < 64.0, "the scooter goes forwards")
	check(scooter.fuel < 3.0, "riding uses fuel")
	await _press(["move_back"], 1.6)
	scooter.pace = 0.0
	scooter.leave()
	check(_main.player.mode == Player.Mode.FOOT and _main.player.avatar.get_parent() == _main.player, "getting off works")
	scooter.global_position = CityLife.PUMPS + Vector3(0, 0.2, 1.5)
	await _put(CityLife.PUMPS + Vector3(1.0, 0.2, 2.5))
	var sols := Ledger.balance()
	_main.life._refuel(_main.player)
	check(absf(scooter.fuel - scooter.tank) < 0.01 and Ledger.balance() < sols, "fuel is filled and paid for")
	scooter.fuel = 0.0
	Ledger.pay(Ledger.balance(), "test")
	_main.life._refuel(_main.player)
	check(scooter.fuel == 0.0 and Ledger.balance() == 0, "no sols means no fuel and no debt")
	Ledger.earn(500, "test")


func test_world_cars_can_be_driven_and_stop_at_walls() -> void:
	await _start_world()
	var car: CityCar = _main.life.get_children().filter(func(n: Node) -> bool: return n is CityCar)[0]
	await _put(car.global_position + Vector3(-1.8, 0.2, 0))
	car.enter(_main.player)
	await _press(["move_forward"], 1.2)
	check(car.pace > 5.0, "the car drives")
	car.global_position = Vector3(51, 0.2, 4.0)
	car.rotation.y = PI
	car.pace = 18.0
	await _press(["move_forward"], 2.0)
	check(car.global_position.z < 14.0, "the shop front stops a car")
	car.pace = 0.0
	car.leave()
	check(_main.player.mode == Player.Mode.FOOT and _main.player.avatar.visible, "getting out works, even beside a wall")
	car.global_position = Vector3(-5, 0.1, -47)


func test_world_traffic_stops_for_people() -> void:
	await _start_world()
	await _put(Vector3(-3.0, 0.1, -58), 0.0)
	var closest := INF
	for i in 60 * 14:
		await get_tree().physics_frame
		for lane: Traffic.Lane in _main.traffic._lanes:
			for car: Traffic.Car in lane.cars:
				var local: Vector3 = car.body.to_local(_main.player.global_position)
				if absf(local.x) < car.width * 0.5 and absf(local.z) < car.length * 0.5 + 0.3:
					closest = 0.0
	check(closest > 0.0, "standing in the road is safe")
	for lane: Traffic.Lane in _main.traffic._lanes:
		for i in lane.cars.size():
			var car: Traffic.Car = lane.cars[i]
			var next: Traffic.Car = lane.cars[(i + 1) % lane.cars.size()]
			var gap := fposmod(next.at - car.at, lane.length) - (car.length + next.length) * 0.5
			check(gap > 0.0, "cars do not drive through each other")


func test_world_citizens_get_on_with_their_day() -> void:
	await _start_world()
	await _put(Vector3(0, 0.3, 20))
	GameClock.hour = 8.9
	_main.crowd.settle_all()
	var before := {}
	for person: Citizen in _main.crowd.people:
		person._rest = 0.0
		before[person] = person.global_position
	GameClock.hour = 9.2
	await _wait(12.0)
	var moved := 0
	for person: Citizen in _main.crowd.people:
		if person.global_position.distance_to(before[person]) > 4.0:
			moved += 1
		check(absf(person.global_position.x) < 120.0 and person.global_position.z < 170.0 and person.global_position.y > -0.5, String(person.name) + " stays on the map")
	check(moved > _main.crowd.people.size() * 0.5, "most people are out and about (%d of %d)" % [moved, _main.crowd.people.size()])


func test_world_delivery_pays_once() -> void:
	await _start_world()
	await _put(Vector3(9.6, 0.3, -43.5))
	_main.life._take_parcel(_main.player)
	check(not _main.life.goal().is_empty(), "a parcel sets a goal")
	var sols := Ledger.balance()
	_main.life._deliver(_main.player)
	check(Ledger.balance() > sols and _main.life.goal().is_empty(), "delivering pays and clears the goal")


func test_world_sea_sends_you_back() -> void:
	await _start_world()
	await _put(Vector3(-48, 0.3, 112), PI)
	await _press(["move_forward", "sprint"], 9.0)
	check(_main.player.global_position.y > -2.0 and _main.player.global_position.z < 145.0, "nobody walks into the deep")


func test_world_save_and_continue() -> void:
	await _start_world()
	await _put(Vector3(44, 0.3, 41), 1.0)
	_main.scooter.fuel = 2.5
	check(SaveSystem.save_game(), "the world saves")
	await _put(Vector3(0, 0.3, 60))
	_main.scooter.fuel = 5.0
	check(SaveSystem.load_game(), "the world loads")
	check(_main.player.global_position.distance_to(Vector3(44, 0.2, 41)) < 0.6, "you wake up where you left")
	check(absf(_main.scooter.fuel - 2.5) < 0.01, "the scooter remembers its fuel")


func test_world_script_cost() -> void:
	await _start_world()
	await _put(Vector3(0, 0.3, 20))
	var total := 0.0
	for i in 120:
		await get_tree().process_frame
		total += Performance.get_monitor(Performance.TIME_PROCESS) + Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)
	print("  script and physics time per frame: %.2f ms with %d people" % [total / 120.0 * 1000.0, _main.crowd.people.size()])
