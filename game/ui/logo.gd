class_name Logo
extends Control
## The ROAMSA wordmark. The O is a small sun.

const LETTERS := "ROAMSA"

var size_px := 150.0


func _init(height := 150.0) -> void:
	size_px = height
	custom_minimum_size = Vector2(height * 3.45, height * 1.18)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var font := Ui.display_font()
	var px := int(size_px)
	var now := Time.get_ticks_msec() / 1000.0
	var tilt := [-0.05, 0.0, 0.035, -0.02, 0.045, -0.03]
	var lift := [0.0, -0.02, 0.03, -0.01, 0.025, 0.0]
	var spots: Array[Vector2] = []
	var x := size_px * 0.10
	for i in LETTERS.length():
		spots.append(Vector2(x, size_px * (0.92 + lift[i]) + sin(now * 1.4 + i * 0.7) * size_px * 0.008))
		x += font.get_string_size(LETTERS[i], HORIZONTAL_ALIGNMENT_LEFT, -1, px).x * 0.985
	# Outline first for all letters, then depth, then faces, so neighbours overlap cleanly.
	for layer in 3:
		for i in LETTERS.length():
			if LETTERS[i] == "O":
				_sun(spots[i], font, px, now, layer)
				continue
			draw_set_transform(spots[i], tilt[i])
			match layer:
				0:
					draw_string_outline(font, Vector2(0, size_px * 0.055), LETTERS[i], HORIZONTAL_ALIGNMENT_LEFT, -1, px, int(size_px * 0.20), Ui.INK)
				1:
					draw_string(font, Vector2(0, size_px * 0.055), LETTERS[i], HORIZONTAL_ALIGNMENT_LEFT, -1, px, Ui.CORAL)
				2:
					draw_string(font, Vector2.ZERO, LETTERS[i], HORIZONTAL_ALIGNMENT_LEFT, -1, px, Ui.CREAM)
	draw_set_transform(Vector2.ZERO)


func _sun(at: Vector2, font: Font, px: int, now: float, layer: int) -> void:
	var width := font.get_string_size("O", HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var centre := at + Vector2(width * 0.5, -size_px * 0.345)
	var r := size_px * 0.355
	draw_set_transform(centre, now * 0.25)
	match layer:
		0:
			draw_circle(Vector2.ZERO, r * 1.20, Ui.INK, true, -1, true)
			for i in 12:
				draw_line(Vector2.ZERO, Vector2.from_angle(TAU * i / 12.0) * r * 1.27, Ui.INK, r * 0.36, true)
		1:
			for i in 12:
				draw_line(Vector2.from_angle(TAU * i / 12.0) * r * 0.8, Vector2.from_angle(TAU * i / 12.0) * r * 1.16, Ui.CORAL if i % 2 else Ui.GOLD, r * 0.20, true)
		2:
			draw_circle(Vector2.ZERO, r * 0.90, Ui.GOLD, true, -1, true)
			draw_circle(Vector2.ZERO, r * 0.46, Ui.INK, true, -1, true)
			draw_circle(Vector2.ZERO, r * 0.30, Color("#4fd0c4"), true, -1, true)
