class_name Shift
extends Control
## A shift at the permit desk in Zenith House. Building permits slide in, today's rule decides, you stamp them.
## Rules are data, in data/shifts.json. The rule changes halfway through.

signal finished(earned: int)

const COLORS := {"teal": Ui.TEAL, "gold": Ui.GOLD, "rose": Ui.ROSE, "violet": Color("#7a63e0")}
const ROOFS: Array[String] = ["dome", "flat", "spire"]
const FLOORS: Array[int] = [2, 3, 4, 5]
const CARDS := 14
const SLOW := 5.0  ## Seconds for the first permit.
const FAST := 2.4  ## Seconds for the last one.

var _rules: Array = []
var _permits: Array = []
var _index := -1
var _left := 0.0
var _right_count := 0
var _busy := false
var _done := false
var _card: PermitCard
var _rule: Label
var _bar: ProgressBar
var _count: Label
var _result: Label
var _buttons: Array[Button] = []


## Draws one permit: a building with a roof, a colour and some floors.
class PermitCard:
	extends Control
	var permit := {}

	func _draw() -> void:
		var paper := Rect2(Vector2.ZERO, size)
		draw_style_box(Ui.box(Ui.CREAM, 22, 0, 8, Ui.SAND.darkened(0.2)), paper)
		if permit.is_empty():
			return
		var color: Color = COLORS[permit["color"]]
		var floors := int(permit["floors"])
		var wide := size.x * 0.50
		var tall := size.y * 0.115
		var base := Vector2((size.x - wide) * 0.5, size.y * 0.86)
		draw_line(Vector2(size.x * 0.12, base.y), Vector2(size.x * 0.88, base.y), Ui.INK, 5.0, true)
		var body := Rect2(base.x, base.y - tall * floors, wide, tall * floors)
		draw_rect(body.grow(4), Ui.INK)
		draw_rect(body, color)
		draw_rect(Rect2(body.position + Vector2(wide * 0.72, 0), Vector2(wide * 0.28, body.size.y)), color.darkened(0.24))
		for f in floors:
			for i in 3:
				var at := body.position + Vector2(wide * (0.14 + i * 0.28), tall * (f + 0.26))
				draw_rect(Rect2(at, Vector2(wide * 0.15, tall * 0.52)).grow(2.5), Ui.INK)
				draw_rect(Rect2(at, Vector2(wide * 0.15, tall * 0.52)), Color("#fff0b8"))
		var top := body.position + Vector2(wide * 0.5, 0)
		match String(permit["roof"]):
			"dome":
				var points := PackedVector2Array()
				for i in 25:
					var a := PI + PI * i / 24.0
					points.append(top + Vector2(cos(a) * wide * 0.40, sin(a) * wide * 0.40))
				_shape(points, Ui.CREAM.darkened(0.06))
				draw_line(top + Vector2(0, -wide * 0.40), top + Vector2(0, -wide * 0.56), Ui.INK, 5.0, true)
			"flat":
				var slab := Rect2(top.x - wide * 0.57, top.y - size.y * 0.045, wide * 1.14, size.y * 0.05)
				draw_rect(slab.grow(4), Ui.INK)
				draw_rect(slab, Ui.CREAM.darkened(0.06))
			"spire":
				_shape(PackedVector2Array([top + Vector2(-wide * 0.34, 0), top + Vector2(0, -wide * 0.80), top + Vector2(wide * 0.34, 0)]), Ui.CREAM.darkened(0.06))

	func _shape(points: PackedVector2Array, color: Color) -> void:
		draw_colored_polygon(points, color)
		var outline := points.duplicate()
		outline.append(points[0])
		draw_polyline(outline, Ui.INK, 5.0, true)


## Does a permit pass a rule? It must match something in "yes" and nothing in "no".
static func allowed(rule: Dictionary, permit: Dictionary) -> bool:
	return _matches_any(rule.get("yes", []), permit) and not _matches_any(rule.get("no", []), permit)


static func _matches_any(options: Array, permit: Dictionary) -> bool:
	return options.any(func(option: Dictionary) -> bool:
		return option.keys().all(func(key: String) -> bool:
			return (option[key] as Array).any(func(value: Variant) -> bool: return str(value) == str(permit[key]) or (value is float and permit[key] is int and int(value) == permit[key]))))


## What a shift pays. Only this function decides, so the screen cannot invent money.
static func pay_for(right: int) -> int:
	var clean := clampi(right, 0, CARDS)
	return clean * int(Catalog.balance("economy/shift_per_permit", 12)) + (int(Catalog.balance("economy/shift_perfect_bonus", 40)) if clean == CARDS else 0)


## Permits for one shift, about half of them allowed, so guessing one way does not pay.
static func deal(rules: Array) -> Array:
	var result: Array = []
	for i in CARDS:
		var rule: Dictionary = rules[0 if i < CARDS / 2 else 1]
		var want := randf() < 0.5
		var permit := {}
		for attempt in 40:
			permit = {"roof": ROOFS.pick_random(), "color": COLORS.keys().pick_random(), "floors": FLOORS.pick_random()}
			if allowed(rule, permit) == want:
				break
		result.append(permit)
	return result


func _ready() -> void:
	theme = Ui.theme()
	Ui.full(self)
	var shade := ColorRect.new()
	shade.color = Color(Ui.INK, 0.55)
	add_child(Ui.full(shade))
	var all: Array = Catalog.shift_rules.duplicate()
	all.shuffle()
	_rules = all.slice(0, 2)
	_permits = deal(_rules)
	var middle := CenterContainer.new()
	add_child(Ui.full(middle))
	var stack := Ui.column(16)
	stack.custom_minimum_size = Vector2(760, 0)
	middle.add_child(stack)
	_rule = Ui.outlined(Ui.label("", 44, Ui.CREAM, true), 14)
	_rule.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rule.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stack.add_child(_rule)
	var desk := Ui.row(22)
	desk.alignment = BoxContainer.ALIGNMENT_CENTER
	stack.add_child(desk)
	var back := Ui.button("Send back\n%s" % Ui.key_name("move_left"), _stamp.bind(false))
	var yes := Ui.button("Approve\n%s" % Ui.key_name("move_right"), _stamp.bind(true), true)
	for b: Button in [back, yes]:
		b.custom_minimum_size = Vector2(190, 110)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.focus_mode = Control.FOCUS_NONE
		_buttons.append(b)
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(320, 380)
	_card = PermitCard.new()
	_card.size = Vector2(320, 380)
	_card.pivot_offset = _card.size * 0.5
	holder.add_child(_card)
	desk.add_child(back)
	desk.add_child(holder)
	desk.add_child(yes)
	_bar = ProgressBar.new()
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(0, 16)
	_bar.add_theme_stylebox_override("background", Ui.box(Ui.DEEP, 8, 0))
	_bar.add_theme_stylebox_override("fill", Ui.box(Ui.GOLD, 8, 0))
	stack.add_child(_bar)
	_count = Ui.outlined(Ui.label("", 26, Ui.CREAM, true), 10)
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stack.add_child(_count)
	_result = Ui.outlined(Ui.label("", 34, Ui.CREAM, true), 12)
	_result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stack.add_child(_result)
	_next()


func current_rule() -> Dictionary:
	return _rules[0 if _index < CARDS / 2 else 1]


func current_permit() -> Dictionary:
	return _permits[_index]


func _next() -> void:
	_index += 1
	if _index >= CARDS:
		_finish()
		return
	if _index == CARDS / 2:
		Sfx.play("pickup", -8.0, 0.8)
		_say("New rule!", Ui.GOLD)
	_rule.text = current_rule()["text"]
	_count.text = "Permit %d of %d" % [_index + 1, CARDS]
	_left = lerpf(SLOW, FAST, float(_index) / (CARDS - 1)) + (1.2 if _index in [0, CARDS / 2] else 0.0)
	_bar.max_value = _left
	_card.permit = current_permit()
	_card.queue_redraw()
	_card.modulate.a = 1.0
	_card.position = Vector2(0, -60)
	_card.rotation = randf_range(-0.05, 0.05)
	_card.scale = Vector2.ONE * 0.9
	var tween := _card.create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_card, "position", Vector2.ZERO, 0.22)
	tween.tween_property(_card, "scale", Vector2.ONE, 0.22)
	_busy = false


func _process(delta: float) -> void:
	if _busy or _done:
		return
	_left -= delta
	_bar.value = _left
	if _left <= 0.0:
		_judge(false, 0.0, "Too slow")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("move_left"):
		_stamp(false)
	elif event.is_action_pressed("move_right"):
		_stamp(true)
	elif event.is_action_pressed("pause"):
		if not _done:
			_finish()
	else:
		return
	get_viewport().set_input_as_handled()


func _stamp(approve: bool) -> void:
	if _busy or _done:
		return
	_judge(approve == allowed(current_rule(), current_permit()), 1.0 if approve else -1.0, "")


func _judge(right: bool, way: float, words: String) -> void:
	_busy = true
	if right:
		_right_count += 1
	Sfx.play("pickup" if right else "bonk", -9.0, 1.0 + 0.03 * _right_count if right else 0.8)
	_say(words if not words.is_empty() else ("Right" if right else "Wrong one"), Color("#8ff0c0") if right else Color("#ff9d8a"))
	var tween := _card.create_tween().set_parallel()
	tween.tween_property(_card, "position", Vector2(way * 420.0, 40.0 if way != 0.0 else 220.0), 0.26).set_ease(Tween.EASE_IN)
	tween.tween_property(_card, "rotation", way * 0.35, 0.26)
	tween.tween_property(_card, "modulate:a", 0.0, 0.26)
	tween.chain().tween_callback(_next)


func _say(text: String, color: Color) -> void:
	_result.text = text
	_result.add_theme_color_override("font_color", color)


func _finish() -> void:
	if _done:
		return
	_done = true
	var pay := pay_for(_right_count)
	_rule.text = "Shift over"
	_count.text = "%d of %d right" % [_right_count, CARDS]
	_say("You earned %d sols" % pay if pay > 0 else "Nothing to pay today", Ui.GOLD)
	_card.permit = {}
	_card.visible = false
	_bar.visible = false
	for b in _buttons:
		b.visible = false
	var leave := Ui.button("Back to the office", func() -> void: finished.emit(pay), true)
	leave.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	leave.custom_minimum_size.x = 320
	_result.get_parent().add_child(leave)
	leave.grab_focus.call_deferred()
