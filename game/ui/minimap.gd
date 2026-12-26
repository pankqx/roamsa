class_name Minimap
extends Control
## The map in the corner. Turns with the camera. Drawn from the same layout data as the city.

const SCALE := 1.55  ## Pixels per metre.
const ROAD := Color("#fff4e2")
const LAND := Color("#e9c994")
const GRASS := Color("#8fcf6a")
const PAVE := Color("#d9c3a0")
const BLOCK := Color("#b89f80")
const SEA := Color("#3ab5c6")

var player: Player
var goal := Callable()
var places: Array = []  ## [Vector3, Color, letter]

var _footprints: Array = []


func _ready() -> void:
	custom_minimum_size = Vector2(290, 190)
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for entry: Array in Catalog.city["buildings"]:
		if entry[0] == "sun_gate":
			continue
		var tall := String(entry[0]).begins_with("shops")
		var half := Vector2(8.6, 5.4) if tall else Vector2(7.6, 6.8)
		var turn := deg_to_rad(entry[3])
		var middle := Vector2(entry[1], entry[2])
		var outline := PackedVector2Array()
		for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			outline.append(middle + (corner * half).rotated(-turn))
		_footprints.append(outline)


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if player == null or player.camera == null:
		return
	var at := player.vehicle.global_position if player.vehicle else player.global_position
	var zoom := SCALE * (0.72 if player.vehicle else 1.0)
	var view := Transform2D(player.camera.yaw, Vector2(zoom, zoom), 0.0, size * Vector2(0.5, 0.62)) * Transform2D(0.0, -Vector2(at.x, at.z))
	draw_rect(Rect2(Vector2.ZERO, size), SEA)
	draw_set_transform_matrix(view)
	draw_circle(Vector2(0, -30), 150.0, GRASS)
	draw_rect(Rect2(-118, -122, 236, 231), PAVE)
	draw_rect(Rect2(-118, 109, 236, 14), LAND)
	draw_rect(Rect2(-5, 108, 10, 33), LAND)
	draw_rect(Rect2(-15, 140, 30, 24), LAND)
	draw_rect(Rect2(-90, -90, 180, 180), ROAD)
	for corner: Vector2 in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1)]:
		draw_rect(Rect2(Vector2(minf(corner.x * 6, corner.x * 78), minf(corner.y * 6, corner.y * 78)), Vector2(72, 72)), GRASS if corner.x < 0 else PAVE)
	draw_circle(Vector2.ZERO, 37.0, ROAD)
	draw_circle(Vector2.ZERO, 26.0, PAVE)
	draw_circle(Vector2.ZERO, 9.0, SEA)
	draw_circle(Vector2(-60, 28), 8.7, SEA)
	draw_rect(Rect2(-6, -122, 12, 33), ROAD)
	for outline: PackedVector2Array in _footprints:
		draw_colored_polygon(outline, BLOCK)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	for place: Array in places:
		_blip(view * Vector2(place[0].x, place[0].z), place[1], place[2])
	for vehicle: Vehicle in get_tree().get_nodes_in_group("vehicle"):
		if vehicle != player.vehicle:
			var spot := view * Vector2(vehicle.global_position.x, vehicle.global_position.z)
			if vehicle is Scooter:
				_blip(spot, Ui.CORAL, "S")
			elif Rect2(Vector2.ZERO, size).has_point(spot):
				draw_circle(spot, 5.0, Ui.INK, true, -1, true)
				draw_circle(spot, 3.4, Color("#4aa8ea"), true, -1, true)
	var target: Array = goal.call() if goal.is_valid() else []
	if not target.is_empty():
		_blip(view * Vector2(target[1].x, target[1].z), Ui.ROSE, "!", 13.0)
	# The player's arrow points where they face, relative to the camera.
	var facing := (player.vehicle.rotation.y if player.vehicle else player.heading()) - player.camera.yaw
	var middle := size * Vector2(0.5, 0.62)
	var arrow := PackedVector2Array()
	for p: Vector2 in [Vector2(0, -13), Vector2(9, 10), Vector2(0, 5), Vector2(-9, 10)]:
		arrow.append(middle + p.rotated(-facing))
	draw_colored_polygon(arrow, Ui.INK)
	var inner := PackedVector2Array()
	for p: Vector2 in [Vector2(0, -8), Vector2(5.5, 6.5), Vector2(0, 3), Vector2(-5.5, 6.5)]:
		inner.append(middle + p.rotated(-facing))
	draw_colored_polygon(inner, Ui.GOLD)


## A marker that sticks to the edge when its place is off the map.
func _blip(spot: Vector2, color: Color, letter: String, radius := 11.0) -> void:
	var p := spot.clamp(Vector2(17, 17), size - Vector2(17, 17))
	draw_circle(p, radius + 2.5, Ui.INK, true, -1, true)
	draw_circle(p, radius, color, true, -1, true)
	var font := Ui.display_font()
	var width := font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	draw_string(font, p + Vector2(-width * 0.5, 5.5), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color.WHITE)
