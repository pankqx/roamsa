class_name CityLife
extends Node3D
## Everything in Central City that a player can use: shop, lift, bed, benches, stalls, fuel, the big wheel and a first job.

signal shop_requested
signal wardrobe_requested
signal shift_requested
signal rally_requested
signal fade_requested(action: Callable)

const FLAT_DOOR := Vector3(-47.6, 7.99, -23.9)
const STREET_DOOR := Vector3(-50.0, 0.2, -10.2)
const OFFICE_DOOR := Vector3(51.0, 44.36, -24.6)
const LOBBY_DOOR := Vector3(51.0, 0.4, -20.4)
const DESK_CHAIR := Vector3(51.0, 44.35, -16.92)
const OFFICE_OPENS := 8.0
const OFFICE_CLOSES := 16.0
const RALLY_GATE := Vector3(-34.0, 0.3, 101.0)
const PUMPS := Vector3(-61.5, 0.14, 64.0)
const DROPS := [
	["Sun Gate", Vector3(9.0, 0.14, -92.0)], ["the pier", Vector3(-11.0, 0.17, 156.0)], ["Lotus Park pavilion", Vector3(-28.0, 0.16, 55.0)],
	["Zenith House", Vector3(51.0, 0.14, -9.4)], ["Rang Mahal cinema", Vector3(9.4, 0.14, 52.0)], ["the west terrace", Vector3(-91.9, 0.14, 9.0)],
	["the east terrace", Vector3(91.9, 0.14, -44.0)], ["Marigold garden", Vector3(-38.5, 0.16, -41.0)], ["the beach steps", Vector3(-48.0, 0.15, 103.0)],
]

var player: Player
var city: City

var _parcel := {}
var _beacon: MeshInstance3D
var _drop: Interactable
var _shifts := {"day": 0, "count": 0}
var _staff: Array[Avatar] = []


func _ready() -> void:
	# Loom & Lane
	Interactable.make(self, Vector3(48, 0.3, 20.9), "Browse clothes", func(_p: Player) -> void: shop_requested.emit(), 2.4)
	Interactable.make(self, Vector3(54, 0.3, 21.6), "Look in the mirror", func(_p: Player) -> void: wardrobe_requested.emit(), 1.7)
	# The flat
	Interactable.make(self, Vector3(-50, 0.2, -11.0), "Go up to your flat", func(p: Player) -> void: _travel(p, FLAT_DOOR, PI), 2.2)
	Interactable.make(self, Vector3(-47.6, 7.95, -24.7), "Take the lift down", func(p: Player) -> void: _travel(p, STREET_DOOR, PI), 1.6)
	Interactable.make(self, Vector3(-44.1, 7.95, -22.0), "Sleep until morning", _sleep, 1.7)
	Interactable.make(self, Vector3(-42.7, 7.95, -15.8), "Open the wardrobe", func(_p: Player) -> void: wardrobe_requested.emit(), 1.7)
	_seat(Vector3(-51.0, 7.98, -19.35), 0.0, "Sit on the sofa", Vector3(-48.9, 7.99, -18.0))
	Interactable.make(self, RALLY_GATE, "Enter the Jugaad Rally", func(_p: Player) -> void: rally_requested.emit(), 3.2)
	# Zenith House: the lobby, two lifts, and Level 12
	for x: float in [46.8, 55.2]:
		Interactable.make(self, Vector3(x, 0.3, -25.6), "Take the lift to Level 12", func(p: Player) -> void: _travel(p, OFFICE_DOOR, PI), 1.8)
	for x: float in [49.75, 52.25]:
		Interactable.make(self, Vector3(x, 44.3, -26.1), "Take the lift down", func(p: Player) -> void: _travel(p, LOBBY_DOOR, PI), 1.3)
	Interactable.make(self, DESK_CHAIR + Vector3(0, 0, -0.3), _desk_prompt, _start_shift, 1.7)
	_hire_staff()
	Interactable.make(self, Vector3(51, 0.3, -22.6), "Ask at reception", func(_p: Player) -> void:
		Events.dialogue_requested.emit("Reception", "Zenith House", "The lifts are behind me. Level 12 needs someone at the permit desk, eight till four."), 2.2)
	for bench: Array in Catalog.city["props"]["bench"]:
		_seat(Vector3(bench[0], bench[1], bench[2]), deg_to_rad(bench[3]), "Sit", Vector3.INF)
	for stall: Array in Catalog.city["props"]["chai_stall"]:
		_buy(stall, "Chai", 15, "Hot, sweet and gone too soon.")
	for cart: Array in Catalog.city["props"]["cart_fruit"]:
		_buy(cart, "Mango", 10, "The good kind. It is running down your arm.")
	for cart: Array in Catalog.city["props"]["cart_flowers"]:
		_buy(cart, "Marigolds", 8, "The whole street smells better now.")
	Interactable.make(self, PUMPS, _fuel_prompt, _refuel, 6.0).while_driving = true
	Interactable.make(self, Vector3(0, 0.2, 147.4), "Ride the big wheel for 30", _ride_wheel, 2.6)
	# Courier work, from the red postboxes
	for box: Array in Catalog.city["props"]["postbox"]:
		Interactable.make(self, Vector3(box[0], box[1], box[2]), func() -> String: return "" if not _parcel.is_empty() else "Deliver a parcel", _take_parcel, 1.9)
	for spot: Array in Catalog.city["parked"]:
		CityCar.make(self, spot[0], Vector3(spot[1], 0.1, spot[2]), deg_to_rad(spot[3]))
	_beacon = _make_beacon()
	add_child(_beacon)
	SaveSystem.register("courier", self)


func _exit_tree() -> void:
	SaveSystem.unregister("courier")


func _travel(who: Player, to: Vector3, yaw: float) -> void:
	fade_requested.emit(func() -> void:
		Sfx.play("lift", -8.0)
		who.place(to, yaw)
		who.camera.yaw = yaw
		who.camera.snap())


func _sleep(who: Player) -> void:
	fade_requested.emit(func() -> void:
		if GameClock.hour >= 7.0:
			GameClock.day += 1
		GameClock.hour = 7.0
		get_tree().call_group("citizen", "settle")
		SaveSystem.save_game()
		who.avatar.smile(3.0)
		Events.toast_requested.emit("Good morning. Your game is saved.", "good"))


## Seats face the way their model faces (+Z), people face -Z, so turn them round.
func _seat(at: Vector3, yaw: float, text: String, exit: Vector3) -> void:
	var front := Vector3(sin(yaw), 0, cos(yaw))
	var place := Transform3D(Basis(Vector3.UP, yaw + PI), at + front * 0.02 + Vector3(0, -0.32, 0))
	var leave := at + front * 0.85 + Vector3(0, 0.05, 0) if exit == Vector3.INF else exit
	Interactable.make(self, at + front * 0.35, text, func(p: Player) -> void: p.sit(func() -> Transform3D: return place, leave), 1.35)


func _buy(entry: Array, thing: String, price: int, line: String) -> void:
	Interactable.make(self, Vector3(entry[0], entry[1], entry[2]), "%s for %d" % [thing, price], func(p: Player) -> void:
		if Ledger.pay(price, thing) == Ledger.OK:
			Sfx.play("coins", -8.0, 1.1)
			p.avatar.smile(2.5)
			Events.toast_requested.emit(line, "good")
		else:
			Events.toast_requested.emit("You need %d sols for that." % price, "warn"), 2.5)


# ---- work ----------------------------------------------------------------------

func _shifts_left() -> int:
	return int(Catalog.balance("economy/shifts_per_day", 2)) - (int(_shifts["count"]) if int(_shifts["day"]) == GameClock.day else 0)


func _desk_prompt() -> String:
	if GameClock.hour < OFFICE_OPENS or GameClock.hour >= OFFICE_CLOSES:
		return "The desk opens at %d" % int(OFFICE_OPENS)
	return "Start a shift" if _shifts_left() > 0 else "Enough work for today"


func _start_shift(who: Player) -> void:
	if GameClock.hour < OFFICE_OPENS or GameClock.hour >= OFFICE_CLOSES or _shifts_left() <= 0:
		Events.toast_requested.emit("Come back tomorrow morning.", "info")
		return
	var place := Transform3D(Basis(Vector3.UP, PI), DESK_CHAIR + Vector3(0, -0.30, 0))
	who.sit(func() -> Transform3D: return place, DESK_CHAIR + Vector3(0.9, 0.05, -0.5))
	shift_requested.emit()


## The shift is over: the money, the hours, and one shift fewer today.
func end_shift(pay: int) -> void:
	_shifts = {"day": GameClock.day, "count": (int(_shifts["count"]) if int(_shifts["day"]) == GameClock.day else 0) + 1}
	GameClock.pass_hours(float(Catalog.balance("economy/shift_hours", 3)))
	get_tree().call_group("citizen", "settle")
	if pay > 0 and Ledger.earn(pay, "Shift at Zenith House") == Ledger.OK:
		Sfx.play("coins", -3.0)
		Events.toast_requested.emit("%d sols for a morning's work." % pay if GameClock.hour < 14.0 else "%d sols for an afternoon's work." % pay, "good")


## People at the other desks. They only exist for someone who is up there with them.
func _hire_staff() -> void:
	for spot: Vector2 in [Vector2(-1, -3.1), Vector2(-1, 2.1), Vector2(1, -0.5), Vector2(1, 2.1)]:
		var worker := Avatar.new()
		add_child(worker)
		worker.dress(Citizen.outfit(Crowd.random_look()))
		worker.set_state("sit")
		worker.position = Vector3(51.0 + spot.x * 4.98, 44.05, -21.0 + spot.y)
		worker.rotation.y = -spot.x * PI / 2
		_staff.append(worker)


func _run_office() -> void:
	var here := player != null and player.global_position.y > 40.0 and player.global_position.distance_to(DESK_CHAIR) < 30.0
	var open := GameClock.hour >= OFFICE_OPENS - 0.5 and GameClock.hour < OFFICE_CLOSES + 0.7
	for worker in _staff:
		worker.visible = here and open
		worker.tree.active = worker.visible
		worker.set_process(worker.visible)


# ---- fuel -----------------------------------------------------------------------

## The nearest vehicle standing at the pumps.
func _thirsty() -> Vehicle:
	var best: Vehicle = null
	for vehicle: Vehicle in get_tree().get_nodes_in_group("vehicle"):
		var distance := vehicle.global_position.distance_to(PUMPS)
		if distance < 8.0 and vehicle.tank - vehicle.fuel > 0.05 and (best == null or distance < best.global_position.distance_to(PUMPS)):
			best = vehicle
	return best


func _fuel_price(vehicle: Vehicle) -> int:
	return ceili((vehicle.tank - vehicle.fuel) * float(Catalog.balance("economy/fuel_price_per_litre", 12)))


func _fuel_prompt() -> String:
	var vehicle := _thirsty()
	return "Fill the tank for %d" % _fuel_price(vehicle) if vehicle else ""


func _refuel(_player: Player) -> void:
	var vehicle := _thirsty()
	if vehicle == null:
		return
	var price := _fuel_price(vehicle)
	var litres := vehicle.tank - vehicle.fuel
	if price > Ledger.balance():
		# Put in what the player can afford rather than refusing.
		price = Ledger.balance()
		litres = price / float(Catalog.balance("economy/fuel_price_per_litre", 12))
	if price > 0 and Ledger.pay(price, "Fuel") == Ledger.OK:
		vehicle.refuel(litres)
		Sfx.play("fuel", -6.0)
		Events.toast_requested.emit("%.1f litres. Ready to go." % litres, "good")
	else:
		Events.toast_requested.emit("No sols, no fuel. Try a delivery from a red postbox.", "warn")


# ---- the big wheel -----------------------------------------------------------------

func _ride_wheel(who: Player) -> void:
	if Ledger.pay(30, "Big wheel") != Ledger.OK:
		Events.toast_requested.emit("A ride costs 30 sols.", "warn")
		return
	var cabin := city.lowest_cabin()
	who.sit(func() -> Transform3D: return Transform3D(Basis(Vector3.UP, 0.0), cabin.global_position + Vector3(0, -2.86, 0.42)), Vector3(0, 0.25, 145.5))
	who.camera.yaw = 0.0
	Events.toast_requested.emit("Hold on. The best view is at the top.", "info")


# ---- a first job ----------------------------------------------------------------------

func _take_parcel(who: Player) -> void:
	var options := DROPS.filter(func(d: Array) -> bool: return who.global_position.distance_to(d[1]) > 45.0)
	_start_delivery(options.pick_random(), who.global_position)


func _start_delivery(drop: Array, from: Vector3) -> void:
	var distance := from.distance_to(drop[1])
	_parcel = {"name": drop[0], "at": drop[1], "pay": 40 + int(distance * 0.75), "tip": 30, "left": distance / 5.0 + 12.0}
	_set_goal()
	Sfx.play("pickup", -6.0)
	Events.toast_requested.emit("Parcel for %s. %d sols, and a tip if you are quick." % [_parcel["name"], _parcel["pay"]], "info")


func _set_goal() -> void:
	if _drop:
		_drop.queue_free()
		_drop = null
	_beacon.visible = not _parcel.is_empty()
	if _parcel.is_empty():
		return
	_beacon.position = _parcel["at"]
	_drop = Interactable.make(self, _parcel["at"], "Hand over the parcel", _deliver, 2.8)


func _deliver(who: Player) -> void:
	var quick: bool = _parcel["left"] > 0.0
	var pay: int = int(_parcel["pay"]) + (int(_parcel["tip"]) if quick else 0)
	if Ledger.earn(pay, "Delivery to " + String(_parcel["name"])) == Ledger.OK:
		Sfx.play("coins", -3.0)
		who.avatar.smile(2.5)
		Events.toast_requested.emit("Delivered! %d sols%s." % [pay, ", tip included" if quick else ""], "good")
	_parcel = {}
	_set_goal()


## For the HUD: [text, position], or nothing.
func goal() -> Array:
	return [] if _parcel.is_empty() else [_parcel["name"], _parcel["at"]]


func _process(delta: float) -> void:
	_run_office()
	if not _parcel.is_empty():
		_parcel["left"] = float(_parcel["left"]) - delta


func _make_beacon() -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var tube := CylinderMesh.new()
	tube.top_radius = 1.3
	tube.bottom_radius = 1.3
	tube.height = 26.0
	tube.cap_top = false
	tube.cap_bottom = false
	tube.rings = 6
	node.mesh = tube
	var material := ShaderMaterial.new()
	material.shader = preload("res://world/shaders/beacon.gdshader")
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.extra_cull_margin = 30.0
	node.visible = false
	return node


func to_save() -> Dictionary:
	var data := {"shifts": _shifts}
	if not _parcel.is_empty():
		data.merge({"name": _parcel["name"], "left": _parcel["left"]})
	return data


## Only the destination's name is trusted. Pay is worked out again.
func from_save(data: Dictionary) -> void:
	var shifts: Dictionary = data["shifts"] if data.get("shifts") is Dictionary else {}
	_shifts = {"day": int(SaveSystem.number(shifts, "day", 0.0)), "count": maxi(0, int(SaveSystem.number(shifts, "count", 0.0)))}
	_parcel = {}
	for drop: Array in DROPS:
		if str(data.get("name", "")) == drop[0]:
			var from: Vector3 = player.global_position if player else Vector3.ZERO
			_parcel = {"name": drop[0], "at": drop[1], "pay": 40 + int(from.distance_to(drop[1]) * 0.75), "tip": 30, "left": SaveSystem.number(data, "left", 0.0)}
	_set_goal()
