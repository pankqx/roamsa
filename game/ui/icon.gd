class_name Icon
extends Control
## Small vector icons, so the interface needs no image files.

var kind := "coin":
	set(value):
		kind = value
		queue_redraw()


static func make(name_: String, size_ := 34.0) -> Icon:
	var node := Icon.new()
	node.kind = name_
	node.custom_minimum_size = Vector2(size_, size_)
	node.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node


func _draw() -> void:
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.5
	match kind:
		"coin":
			draw_circle(c + Vector2(0, r * 0.10), r * 0.92, Color("#c97a00"), true, -1, true)
			draw_circle(c, r * 0.92, Ui.GOLD, true, -1, true)
			draw_circle(c, r * 0.66, Color("#ffd75e"), true, -1, true)
			for i in 8:
				var a := TAU * i / 8.0
				draw_line(c + Vector2.from_angle(a) * r * 0.32, c + Vector2.from_angle(a) * r * 0.56, Color("#c97a00"), r * 0.12, true)
			draw_circle(c, r * 0.22, Color("#c97a00"), true, -1, true)
		"clear":
			for i in 8:
				var a := TAU * i / 8.0
				draw_line(c + Vector2.from_angle(a) * r * 0.66, c + Vector2.from_angle(a) * r * 0.95, Ui.GOLD, r * 0.17, true)
			draw_circle(c, r * 0.50, Ui.GOLD, true, -1, true)
		"night":
			draw_circle(c, r * 0.78, Color("#ffe9a8"), true, -1, true)
			draw_circle(c + Vector2(r * 0.36, -r * 0.20), r * 0.66, Ui.INK, true, -1, true)
		"cloudy", "rain":
			var tone := Color("#dfe8f5")
			draw_circle(c + Vector2(-r * 0.38, r * 0.05), r * 0.36, tone, true, -1, true)
			draw_circle(c + Vector2(r * 0.36, r * 0.06), r * 0.34, tone, true, -1, true)
			draw_circle(c + Vector2(0, -r * 0.20), r * 0.46, tone, true, -1, true)
			draw_rect(Rect2(c + Vector2(-r * 0.40, 0), Vector2(r * 0.78, r * 0.40)), tone)
			if kind == "rain":
				for i in 3:
					var x := (i - 1) * r * 0.42
					draw_line(c + Vector2(x + r * 0.08, r * 0.55), c + Vector2(x - r * 0.08, r * 0.92), Color("#4aa8ea"), r * 0.14, true)
		"fuel":
			draw_rect(Rect2(c + Vector2(-r * 0.62, -r * 0.80), Vector2(r * 0.86, r * 1.60)), Ui.CORAL)
			draw_rect(Rect2(c + Vector2(-r * 0.45, -r * 0.60), Vector2(r * 0.52, r * 0.44)), Ui.CREAM)
			draw_polyline(PackedVector2Array([c + Vector2(r * 0.24, -r * 0.1), c + Vector2(r * 0.52, r * 0.05), c + Vector2(r * 0.52, r * 0.5), c + Vector2(r * 0.76, r * 0.5), c + Vector2(r * 0.76, -r * 0.35), c + Vector2(r * 0.5, -r * 0.62)]), Ui.CORAL, r * 0.14, true)
		"pin":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.46, 0), c + Vector2(r * 0.46, 0), c + Vector2(0, r * 0.95)]), Ui.ROSE)
			draw_circle(c + Vector2(0, -r * 0.22), r * 0.56, Ui.ROSE, true, -1, true)
			draw_circle(c + Vector2(0, -r * 0.22), r * 0.24, Ui.CREAM, true, -1, true)
		"check":
			draw_circle(c, r * 0.92, Ui.TEAL, true, -1, true)
			draw_polyline(PackedVector2Array([c + Vector2(-r * 0.42, 0), c + Vector2(-r * 0.10, r * 0.34), c + Vector2(r * 0.46, -r * 0.32)]), Color.WHITE, r * 0.22, true)
