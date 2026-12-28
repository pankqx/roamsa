class_name Logo
extends Control
## The ROAMSA wordmark. Flat, like the name on a travel poster. The O is a small sun.

const LETTERS := "ROAMSA"

var size_px := 150.0
var ink := Ui.CORAL


func _init(height := 150.0, color := Ui.CORAL) -> void:
	ink = color
	size_px = height
	custom_minimum_size = Vector2(height * 3.9, height * 1.14)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var font := Ui.display_font()
	var px := int(size_px)
	var now := Time.get_ticks_msec() / 1000.0
	var x := 0.0
	for i in LETTERS.length():
		var wide := font.get_string_size(LETTERS[i], HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		if LETTERS[i] == "O":
			_sun(Vector2(x + wide * 0.5, size_px * 0.62), size_px * 0.345, now)
		else:
			draw_string(font, Vector2(x, size_px * 0.96), LETTERS[i], HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)
		x += wide * 1.02


## A ring with a rising sun in it. The rays turn very slowly.
func _sun(centre: Vector2, r: float, now: float) -> void:
	draw_set_transform(centre)
	draw_circle(Vector2.ZERO, r, ink, true, -1, true)
	draw_circle(Vector2.ZERO, r * 0.66, Ui.GOLD, true, -1, true)
	for i in 12:
		var way := Vector2.from_angle(TAU * i / 12.0 + now * 0.08)
		draw_line(way * r * 0.34, way * r * 0.60, Ui.CREAM, r * 0.075, true)
	draw_circle(Vector2.ZERO, r * 0.27, Ui.CREAM, true, -1, true)
	draw_set_transform(Vector2.ZERO)
