class_name RallyHud
extends CanvasLayer
## Everything drawn over the rally: title, hint, pedals for touch screens, results and the level list.

const PRAISE: Array[String] = ["Shabash!", "Ek number!", "Zabardast!", "Superu!", "Sakkath!", "Wah wah!"]
const OOPS: Array[String] = ["Ayyo!", "Arre!", "Oho!", "Aiyaiyo!", "Baap re!"]

var rally: Rally

var _root: Control
var _title: Label
var _count: Label
var _hint: Label
var _word: Label
var _skip: Button
var _card: Control
var _list: Control
var _pedals: Pedals


## Two big pedals. The left half of the screen goes back, the right half goes forward.
class Pedals:
	extends Control
	var rally: Rally
	var _fingers := {}

	func _ready() -> void:
		Ui.full(self)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		visible = DisplayServer.is_touchscreen_available()

	func _input(event: InputEvent) -> void:
		if event is InputEventScreenTouch:
			visible = true
			var touch := event as InputEventScreenTouch
			if touch.pressed and touch.position.y > size.y * 0.24:
				_fingers[touch.index] = touch.position.x
			else:
				_fingers.erase(touch.index)
			_steer()
		elif event is InputEventScreenDrag and _fingers.has((event as InputEventScreenDrag).index):
			_fingers[(event as InputEventScreenDrag).index] = (event as InputEventScreenDrag).position.x
			_steer()

	func _steer() -> void:
		var way := 0.0
		for x: float in _fingers.values():
			way = 1.0 if x > size.x * 0.5 else -1.0
		rally.pedal = way
		queue_redraw()

	func let_go() -> void:
		_fingers.clear()
		_steer()

	func _draw() -> void:
		for way: float in [-1.0, 1.0]:
			var pressed := rally.pedal == way
			var r := minf(size.x, size.y) * 0.13
			var at := Vector2(size.x * 0.5 + way * (size.x * 0.5 - r * 1.35), size.y - r * 1.35)
			draw_circle(at, r + 6, Color(Ui.INK, 0.9), true, -1.0, true)
			draw_circle(at, r, Ui.GOLD if pressed else Color(Ui.CREAM, 0.92), true, -1.0, true)
			var a := r * 0.42
			draw_colored_polygon(PackedVector2Array([at + Vector2(way * a * 1.15, 0), at + Vector2(-way * a * 0.7, -a), at + Vector2(-way * a * 0.7, a)]), Ui.INK)


func _ready() -> void:
	layer = 5
	_root = Control.new()
	_root.theme = Ui.theme()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(Ui.full(_root))
	_pedals = Pedals.new()
	_pedals.rally = rally
	_root.add_child(_pedals)

	var top := Ui.row(14)
	_root.add_child(top)
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 26
	top.offset_right = -26
	top.offset_top = 20
	var menu := Ui.button("Levels", show_levels)
	menu.focus_mode = Control.FOCUS_NONE
	top.add_child(menu)
	var names := Ui.column(-6)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title = Ui.outlined(Ui.label("", 38, Ui.CREAM, true), 14)
	_count = Ui.outlined(Ui.label("", 22, Ui.CREAM), 8)
	names.add_child(_title)
	names.add_child(_count)
	top.add_child(names)
	_skip = Ui.button("Skip this one", func() -> void:
		RallyBook.skip(String(Rally.levels()[rally.level]["id"]))
		rally.next())
	_skip.focus_mode = Control.FOCUS_NONE
	top.add_child(_skip)
	var again := Ui.button("Retry", func() -> void: rally.restart())
	again.focus_mode = Control.FOCUS_NONE
	top.add_child(again)

	_hint = Ui.outlined(Ui.label("", 34, Ui.CREAM), 12)
	_root.add_child(_hint)
	_hint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hint.anchor_top = 0.17
	_hint.anchor_bottom = 0.25
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_word = Ui.outlined(Ui.label("", 110, Ui.GOLD, true), 26)
	_root.add_child(_word)
	_word.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_word.anchor_top = 0.22
	_word.anchor_bottom = 0.52
	_word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_word.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	for words: Label in [_hint, _word]:
		words.mouse_filter = Control.MOUSE_FILTER_IGNORE


func menu_open() -> bool:
	return _list != null and is_instance_valid(_list)


func level_started() -> void:
	_drop_card()
	var data: Dictionary = Rally.levels()[rally.level]
	_title.text = "%d. %s" % [rally.level + 1, data["name"]]
	_count.text = "Try %d" % rally.tries
	_hint.text = String(data.get("hint", "")) if rally.tries <= 3 else ""
	_word.text = ""
	_skip.visible = rally.tries > Rally.SKIP_AFTER and not RallyBook.done(String(data["id"])) and rally.level + 1 < Rally.levels().size()


func drive() -> void:
	var tween := _hint.create_tween()
	tween.tween_interval(2.0)
	tween.tween_property(_hint, "modulate:a", 0.0, 0.5)
	tween.tween_callback(func() -> void:
		_hint.text = ""
		_hint.modulate.a = 1.0)


func failed(_why: String) -> void:
	_shout(OOPS.pick_random(), Ui.CREAM)


func won(time: float, prize: int) -> void:
	_pedals.let_go()
	_shout(PRAISE.pick_random(), Ui.GOLD)
	_drop_card()
	var id := String(Rally.levels()[rally.level]["id"])
	var bottom := CenterContainer.new()
	_root.add_child(bottom)
	bottom.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bottom.anchor_top = 0.55
	_card = bottom
	var card := PanelContainer.new()
	bottom.add_child(card)
	var stack := Ui.column(12)
	card.add_child(stack)
	var line := "%.1f seconds" % time
	if RallyBook.best(id) < time - 0.05:
		line += "   Best %.1f" % RallyBook.best(id)
	var words := Ui.label(line, 28, Ui.INK, true)
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stack.add_child(words)
	if prize > 0:
		var money := Ui.label("Prize: %d sols for your life in the city" % prize, 22, Ui.TEAL.darkened(0.3))
		money.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		stack.add_child(money)
	var row := Ui.row(12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	stack.add_child(row)
	row.add_child(Ui.button("Again", func() -> void: rally.restart()))
	var go := Ui.button("Next level" if rally.level + 1 < Rally.levels().size() else "All levels", func() -> void: rally.next(), true)
	go.custom_minimum_size.x = 230
	row.add_child(go)
	go.grab_focus.call_deferred()


func _shout(text: String, color: Color) -> void:
	_word.text = text
	_word.add_theme_color_override("font_color", color)
	_word.pivot_offset = _word.size * 0.5
	_word.scale = Vector2.ONE * 0.4
	var tween := _word.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_word, "scale", Vector2.ONE, 0.25)


func _drop_card() -> void:
	if _card and is_instance_valid(_card):
		_card.queue_free()
	_card = null


func show_levels() -> void:
	if menu_open():
		return
	_drop_card()
	_pedals.let_go()
	_hint.visible = false
	_list = Control.new()
	_root.add_child(Ui.full(_list))
	var shade := ColorRect.new()
	shade.color = Color(Ui.INK, 0.62)
	_list.add_child(Ui.full(shade))
	var stack := Ui.column(18)
	_list.add_child(stack)
	stack.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 40)
	stack.alignment = BoxContainer.ALIGNMENT_CENTER
	var title := Ui.outlined(Ui.label("Jugaad Rally", 72, Ui.GOLD, true), 18)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stack.add_child(title)
	var line := Ui.outlined(Ui.label("Two pedals. No brakes worth the name. %d of %d finished." % [RallyBook.count(), Rally.levels().size()], 26, Ui.CREAM), 8)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stack.add_child(line)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var tall := _root.size.y > _root.size.x
	scroll.custom_minimum_size.y = minf(106.0 * ceilf(Rally.levels().size() / (4.0 if tall else 8.0)) + 8.0, _root.size.y * 0.55)
	stack.add_child(scroll)
	var middle := CenterContainer.new()
	middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(middle)
	var grid := GridContainer.new()
	grid.columns = 4 if tall else 8
	for gap: String in ["h_separation", "v_separation"]:
		grid.add_theme_constant_override(gap, 14)
	middle.add_child(grid)
	var first: Button = null
	for i in Rally.levels().size():
		var id := String(Rally.levels()[i]["id"])
		var tile := Ui.button(str(i + 1), func() -> void:
			_close_list()
			rally.load_level(i))
		tile.custom_minimum_size = Vector2(112, 92)
		tile.tooltip_text = Rally.levels()[i]["name"]
		tile.add_theme_font_size_override("font_size", 38)
		tile.disabled = not RallyBook.is_open(i)
		if RallyBook.done(id):
			tile.add_theme_stylebox_override("normal", Ui.box(Ui.GOLD, 18, 10, 6, Ui.GOLD.darkened(0.25)))
		if i == RallyBook.next_level():
			first = tile
		grid.add_child(tile)
	var foot := Ui.row(14)
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	stack.add_child(foot)
	foot.add_child(Ui.button("Leave the rally", func() -> void: rally.leave()))
	var go := Ui.button("Drive", func() -> void:
		_close_list()
		rally.load_level(RallyBook.next_level()), true)
	go.custom_minimum_size.x = 220
	foot.add_child(go)
	(first if first else go).grab_focus.call_deferred()


func _close_list() -> void:
	if menu_open():
		_list.queue_free()
	_list = null
	_hint.visible = true


func _unhandled_input(event: InputEvent) -> void:
	if menu_open() and event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		_close_list()
