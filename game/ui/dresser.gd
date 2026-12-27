class_name Dresser
extends Control
## One screen for three jobs: making a character, the wardrobe at home, and the clothes shop.

signal closed
signal confirmed

enum Kind { CREATE, WARDROBE, SHOP }

const TABS := [["body", "Body"], ["hair", "Hair"], ["beard", "Beard"], ["top", "Tops"], ["bottom", "Bottoms"], ["shoes", "Shoes"], ["accessory", "Extras"]]

var kind := Kind.CREATE

var _stage: Stage
var _grid: GridContainer
var _tabs: HBoxContainer
var _tab := "body"
var _buy: Button
var _note: Label
var _sols: Label
var _trying := {}
var _shots: Thumbnails


func _init(purpose: Kind) -> void:
	kind = purpose
	_tab = "body" if kind == Kind.CREATE else "top"


func _ready() -> void:
	theme = Ui.theme()
	Ui.full(self)
	_shots = Thumbnails.new()
	add_child(_shots)
	var shade := ColorRect.new()
	shade.color = Color(Ui.INK, 0.62 if kind != Kind.CREATE else 0.35)
	add_child(Ui.full(shade))
	var layout := Ui.row(28)
	add_child(Ui.full(Ui.margin(layout, 44)))

	var left := Ui.column(6)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 0.8
	layout.add_child(left)
	var title: String = {Kind.CREATE: "Who are you today?", Kind.WARDROBE: "Wardrobe", Kind.SHOP: "Loom & Lane"}[kind]
	left.add_child(Ui.outlined(Ui.label(title, 52, Ui.CREAM, true), 14))
	_stage = Stage.new()
	_stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_child(_stage)
	var hint := Ui.outlined(Ui.label("Drag to turn", 20, Ui.CREAM), 8)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	left.add_child(hint)

	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_stretch_ratio = 1.15
	layout.add_child(card)
	var right := Ui.column(14)
	card.add_child(right)
	var head := Ui.row(10)
	right.add_child(head)
	_tabs = Ui.row(8)
	_tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_tabs)
	for tab: Array in TABS:
		if tab[0] in ["body", "beard"] and kind == Kind.SHOP:
			continue
		var b := Ui.button(tab[1], _open_tab.bind(tab[0]))
		b.name = tab[0]
		b.add_theme_font_size_override("font_size", 21)
		b.custom_minimum_size = Vector2(0, 50)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_tabs.add_child(b)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(scroll)
	_grid = GridContainer.new()
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 12)
	_grid.add_theme_constant_override("v_separation", 12)
	scroll.add_child(_grid)

	var foot := Ui.row(14)
	right.add_child(foot)
	if kind == Kind.SHOP:
		foot.add_child(Icon.make("coin", 36))
		_sols = Ui.label("", 28, Ui.INK, true)
		foot.add_child(_sols)
	_note = Ui.label("", 21, Ui.MUTED)
	_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	foot.add_child(_note)
	match kind:
		Kind.CREATE:
			foot.add_child(Ui.button("Surprise me", _shuffle))
			foot.add_child(Ui.button("Step into the city", func() -> void: confirmed.emit(), true))
		Kind.WARDROBE:
			foot.add_child(Ui.button("Done", close, true))
		Kind.SHOP:
			foot.add_child(Ui.button("Leave", close))
			_buy = Ui.button("Buy", _buy_now, true)
			foot.add_child(_buy)
	_open_tab(_tab)
	_refresh()
	_stage.avatar.smile(3.0)
	(_tabs.get_child(0) as Control).grab_focus.call_deferred()


func close() -> void:
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if kind != Kind.CREATE and (event.is_action_pressed("pause") or event.is_action_pressed("wardrobe")):
		get_viewport().set_input_as_handled()
		close()


func _open_tab(tab: String) -> void:
	_tab = tab
	_shots.clear_queue()
	for b: Button in _tabs.get_children():
		for state: String in ["normal", "focus"]:
			b.add_theme_stylebox_override(state, Ui.box(Ui.GOLD if b.name == tab else Ui.CREAM, 18, 12, 6, Ui.GOLD.darkened(0.25) if b.name == tab else Ui.SAND.darkened(0.18)))
	for child in _grid.get_children():
		child.queue_free()
	var focus: Array = {"hair": [Vector3(0, 1.50, 0), 2.9], "beard": [Vector3(0, 1.50, 0), 2.3], "body": [Vector3(0, 1.44, 0), 2.9], "shoes": [Vector3(0, 0.45, 0), 3.4], "accessory": [Vector3(0, 1.32, 0), 3.6]}.get(tab, [Vector3(0, 0.98, 0), 5.0])
	_stage.frame(focus[0], focus[1])
	if tab == "body":
		_grid.columns = 1
		_faces()
		_swatches("Skin", "skin", Wardrobe.SKINS)
		_swatches("Eyes", "eyes", Wardrobe.EYES)
		_swatches("Hair colour", "hair_color", Wardrobe.HAIR_COLORS)
		return
	_grid.columns = 4
	if tab in Wardrobe.OPTIONAL and kind != Kind.SHOP:
		_grid.add_child(_card({"id": "", "name": "Clean" if tab == "beard" else "Nothing", "slot": tab, "colors": []}))
	var list := Catalog.items_in_slot(tab)
	if kind == Kind.CREATE:
		list = list.filter(func(item: Dictionary) -> bool: return item.get("starter", false))
	elif kind == Kind.WARDROBE:
		list = Wardrobe.owned_in_slot(tab)
	for item: Dictionary in list:
		_grid.add_child(_card(item))


func _faces() -> void:
	var group := Ui.column(8)
	group.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	group.add_child(Ui.label("Face", 26, Ui.INK, true))
	var line := Ui.row(10)
	group.add_child(line)
	for face in Wardrobe.FACES:
		var chosen := Wardrobe.body("face") == face
		var b := Ui.button(face.capitalize(), func() -> void:
			Wardrobe.set_body("face", face)
			_open_tab("body")
			_refresh())
		b.custom_minimum_size = Vector2(130, 52)
		b.add_theme_font_size_override("font_size", 22)
		if chosen:
			b.add_theme_stylebox_override("normal", Ui.box(Ui.GOLD, 18, 12, 6, Ui.GOLD.darkened(0.25)))
		line.add_child(b)
	_grid.add_child(group)


func _swatches(title: String, part: String, colors: Array[String]) -> void:
	var group := Ui.column(8)
	group.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	group.add_child(Ui.label(title, 26, Ui.INK, true))
	var line := HFlowContainer.new()
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_theme_constant_override("h_separation", 10)
	line.add_theme_constant_override("v_separation", 10)
	group.add_child(line)
	for color in colors:
		var chosen := Wardrobe.body(part) == color
		var b := Button.new()
		b.custom_minimum_size = Vector2(62, 62)
		b.tooltip_text = "%s %d" % [title, colors.find(color) + 1]
		for state: String in ["normal", "hover", "focus", "pressed"]:
			var style := Ui.box(Color(color), 31, 0)
			style.set_border_width_all(6 if chosen else (4 if state != "normal" else 0))
			style.border_color = Ui.INK if chosen else Ui.GOLD
			b.add_theme_stylebox_override(state, style)
		b.pressed.connect(func() -> void:
			Sfx.play("click", -10.0, 1.1)
			Wardrobe.set_body(part, color)
			_open_tab("body")
			_refresh())
		line.add_child(b)
	_grid.add_child(group)


func _card(item: Dictionary) -> Button:
	var id := String(item["id"])
	var worn := Wardrobe.worn(_tab) == id
	var trying: bool = _trying.get(_tab, "") == id and not id.is_empty()
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, 196)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.clip_contents = true
	var base := Color("#fffaf0") if not trying else Color("#ffe6a3")
	var edge := Ui.TEAL if worn else (Ui.GOLD if trying else Ui.SAND.darkened(0.14))
	for state: String in ["normal", "hover", "focus", "pressed"]:
		var style := Ui.box(base if state == "normal" else base.lightened(0.4), 20, 8, 6, edge)
		if worn or trying or state != "normal":
			style.set_border_width_all(4)
			style.border_width_bottom = 7
			style.border_color = edge if (worn or trying) else Ui.GOLD
		b.add_theme_stylebox_override(state, style)
	var stack := Ui.column(0)
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(Ui.full(Ui.margin(stack, 8)))
	(stack.get_parent() as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	var picture := TextureRect.new()
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.size_flags_vertical = Control.SIZE_EXPAND_FILL
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(picture)
	if not id.is_empty():
		_shots.request(item, func(texture: Texture2D) -> void:
			if is_instance_valid(picture):
				picture.texture = texture)
	var name_label := Ui.label(String(item["name"]), 18)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.clip_text = true
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(name_label)
	if kind == Kind.SHOP:
		var owned := Wardrobe.owns(id)
		var price := Ui.label("Owned" if owned else "%d sols" % int(item["price"]), 19, Ui.TEAL.darkened(0.3) if owned else Ui.CORAL.darkened(0.25), true)
		price.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		price.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stack.add_child(price)
	b.tooltip_text = String(item["name"])
	b.pressed.connect(_choose.bind(item))
	return b


func _choose(item: Dictionary) -> void:
	var id := String(item["id"])
	Sfx.play("cloth", -8.0, 1.0, 0.1)
	if id.is_empty() or Wardrobe.owns(id):
		_trying.erase(_tab)
		Wardrobe.equip(_tab, id)
	else:
		_trying[_tab] = id
		_stage.avatar.smile(1.2)
	_open_tab(_tab)
	_refresh()


func _refresh() -> void:
	_stage.avatar.dress(Wardrobe.look(_trying))
	if kind != Kind.SHOP:
		_note.text = "You can change all of this later." if kind == Kind.CREATE else ""
		return
	_sols.text = str(Ledger.balance())
	var total := 0
	for id: String in _trying.values():
		total += int(Catalog.item(id)["price"])
	_buy.disabled = _trying.is_empty() or total > Ledger.balance()
	_buy.text = "Buy for %d" % total if total > 0 else "Buy"
	if _trying.is_empty():
		_note.text = "Pick something to try it on."
	elif total > Ledger.balance():
		_note.text = "You are %d sols short." % (total - Ledger.balance())
	else:
		_note.text = "%d to buy." % _trying.size() if _trying.size() > 1 else String(Catalog.item(_trying.values()[0])["name"])


func _buy_now() -> void:
	var bought := 0
	for slot: String in _trying.keys():
		var id := String(_trying[slot])
		if Ledger.purchase(id) == Ledger.OK:
			Wardrobe.equip(slot, id)
			_trying.erase(slot)
			bought += 1
	if bought > 0:
		Sfx.play("coins", -4.0)
		_stage.avatar.wave()
	_open_tab(_tab)
	_refresh()
	if bought > 0:
		_note.text = "Yours. It suits you."


func _shuffle() -> void:
	for slot in Wardrobe.SLOTS:
		var list := Wardrobe.owned_in_slot(slot)
		if slot in Wardrobe.OPTIONAL and randf() < 0.6:
			Wardrobe.equip(slot, "")
		elif not list.is_empty():
			Wardrobe.equip(slot, String(list.pick_random()["id"]))
	Wardrobe.set_body("face", Wardrobe.FACES.pick_random())
	Wardrobe.set_body("skin", Wardrobe.SKINS.pick_random())
	Wardrobe.set_body("eyes", Wardrobe.EYES.pick_random())
	Wardrobe.set_body("hair_color", Wardrobe.HAIR_COLORS.pick_random())
	_open_tab(_tab)
	_refresh()
	_stage.avatar.smile(1.5)
