class_name Ui
## Shared look for every screen: chunky, bright, solid. No glass, no thin grey text.

const INK := Color("#1c1746")
const DEEP := Color("#2b2463")
const CREAM := Color("#fff4e2")
const SAND := Color("#f3dfc1")
const GOLD := Color("#ffb703")
const CORAL := Color("#ff5d3b")
const TEAL := Color("#12a39b")
const ROSE := Color("#f2416b")
const MUTED := Color("#6a628f")

static var _theme: Theme
static var _body: FontVariation


static func display_font() -> Font:
	return preload("res://assets/fonts/LilitaOne-Regular.ttf")


static func body_font(weight := 600) -> Font:
	if _body == null:
		_body = FontVariation.new()
		_body.base_font = preload("res://assets/fonts/Baloo2.ttf")
		_body.variation_opentype = {"wght": weight}
	return _body


static func box(color: Color, radius := 20, pad := 16, lip := 0, lip_color := Color.TRANSPARENT) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	style.corner_detail = 8
	style.set_content_margin_all(pad)
	if lip > 0:
		style.border_width_bottom = lip
		style.border_color = lip_color
		style.content_margin_bottom = pad + lip * 0.5
	return style


static func theme() -> Theme:
	if _theme:
		return _theme
	_theme = Theme.new()
	_theme.default_font = body_font()
	_theme.default_font_size = 22
	_theme.set_color("font_color", "Label", INK)
	for state: Array in [["normal", CREAM, SAND.darkened(0.18)], ["hover", Color.WHITE, GOLD], ["focus", Color.WHITE, GOLD], ["pressed", GOLD, GOLD.darkened(0.25)], ["disabled", SAND.darkened(0.05), SAND.darkened(0.15)]]:
		_theme.set_stylebox(state[0], "Button", box(state[1], 18, 14, 6, state[2]))
	for state: String in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		_theme.set_color(state, "Button", INK)
	_theme.set_color("font_disabled_color", "Button", MUTED)
	_theme.set_font("font", "Button", display_font())
	_theme.set_font_size("font_size", "Button", 26)
	_theme.set_stylebox("panel", "PanelContainer", box(CREAM, 28, 22, 8, SAND.darkened(0.16)))
	var track := box(SAND.darkened(0.12), 8, 0)
	track.content_margin_top = 7
	track.content_margin_bottom = 7
	_theme.set_stylebox("slider", "HSlider", track)
	var filled := box(CORAL, 8, 0)
	_theme.set_stylebox("grabber_area", "HSlider", filled)
	_theme.set_stylebox("grabber_area_highlight", "HSlider", filled)
	var knob := _knob()
	for icon: String in ["grabber", "grabber_highlight", "grabber_disabled"]:
		_theme.set_icon(icon, "HSlider", knob)
	var bar := box(SAND.darkened(0.10), 6, 0)
	bar.content_margin_left = 6
	bar.content_margin_right = 6
	_theme.set_stylebox("scroll", "VScrollBar", bar)
	for state: String in ["grabber", "grabber_highlight", "grabber_pressed"]:
		_theme.set_stylebox(state, "VScrollBar", box(MUTED, 6, 0))
	return _theme


static func _knob() -> ImageTexture:
	var image := Image.create(30, 30, false, Image.FORMAT_RGBA8)
	for y in 30:
		for x in 30:
			var d := Vector2(x - 14.5, y - 14.5).length()
			var color := CREAM.lerp(INK, clampf(d - 10.0, 0.0, 1.0))
			color.a = clampf(14.5 - d, 0.0, 1.0)
			image.set_pixel(x, y, color)
	return ImageTexture.create_from_image(image)


static func label(text: String, size := 22, color := INK, display := false) -> Label:
	var node := Label.new()
	node.text = text
	node.add_theme_font_size_override("font_size", size)
	node.add_theme_color_override("font_color", color)
	if display:
		node.add_theme_font_override("font", display_font())
	return node


## Text drawn over the world needs an outline to stay readable at any hour.
static func outlined(node: Label, width := 10, color := INK) -> Label:
	node.add_theme_constant_override("outline_size", width)
	node.add_theme_color_override("font_outline_color", color)
	return node


static func button(text: String, on_press: Callable, accent := false) -> Button:
	var node := Button.new()
	node.text = text
	node.custom_minimum_size = Vector2(0, 58)
	if accent:
		node.add_theme_stylebox_override("normal", box(CORAL, 18, 14, 6, CORAL.darkened(0.28)))
		for state: String in ["hover", "focus"]:
			node.add_theme_stylebox_override(state, box(CORAL.lightened(0.12), 18, 14, 6, GOLD))
		node.add_theme_stylebox_override("pressed", box(CORAL.darkened(0.1), 18, 14, 6, CORAL.darkened(0.35)))
		for state: String in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
			node.add_theme_color_override(state, Color.WHITE)
	node.pressed.connect(func() -> void:
		Sfx.play("click", -8.0, 1.0, 0.04)
		on_press.call())
	node.mouse_entered.connect(func() -> void:
		if not node.disabled:
			Sfx.play("hover", -20.0, 1.0, 0.05))
	return node


static func column(gap := 12) -> VBoxContainer:
	var node := VBoxContainer.new()
	node.add_theme_constant_override("separation", gap)
	return node


static func row(gap := 12) -> HBoxContainer:
	var node := HBoxContainer.new()
	node.add_theme_constant_override("separation", gap)
	return node


static func full(node: Control) -> Control:
	node.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return node


static func margin(child: Control, all: int) -> MarginContainer:
	var node := MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		node.add_theme_constant_override("margin_" + side, all)
	node.add_child(child)
	return node


## The key or button to show for an action, for whatever the player used last.
static func key_name(action: String) -> String:
	for event in InputMap.action_get_events(action):
		if event is InputEventKey:
			var code := (event as InputEventKey).physical_keycode
			if DisplayServer.get_name() != "headless":
				code = DisplayServer.keyboard_get_keycode_from_physical(code)
			return OS.get_keycode_string(code)
	return "?"
