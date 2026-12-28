class_name Menus
## The main menu, the pause menu and the settings panel.


class MainMenu:
	extends Control
	signal new_game
	signal carry_on
	signal open_settings
	signal rally

	## Phones: the rally is what plays best there, so it comes first.
	var rally_first := false

	func _ready() -> void:
		theme = Ui.theme()
		Ui.full(self)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var side := Ui.column(14)
		add_child(side)
		side.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
		side.offset_left = 84
		side.offset_right = 640
		side.alignment = BoxContainer.ALIGNMENT_CENTER
		side.add_child(Logo.new(156))
		var line := Ui.outlined(Ui.label("A world that never stops living.", 30, Ui.CREAM), 10)
		side.add_child(line)
		var space := Control.new()
		space.custom_minimum_size = Vector2(0, 26)
		side.add_child(space)
		var buttons := Ui.column(14)
		buttons.custom_minimum_size = Vector2(340, 0)
		buttons.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		side.add_child(buttons)
		var first: Button
		if rally_first:
			first = Ui.button("Jugaad Rally", func() -> void: rally.emit(), true)
			buttons.add_child(first)
			buttons.add_child(Ui.button("City life (needs a keyboard)", func() -> void: (carry_on if SaveSystem.has_save() else new_game).emit()))
		elif SaveSystem.has_save():
			first = Ui.button("Continue", func() -> void: carry_on.emit(), true)
			buttons.add_child(first)
			buttons.add_child(Ui.button("New game", _ask_new))
		else:
			first = Ui.button("New game", func() -> void: new_game.emit(), true)
			buttons.add_child(first)
		if not rally_first:
			buttons.add_child(Ui.button("Jugaad Rally", func() -> void: rally.emit()))
		buttons.add_child(Ui.button("Settings", func() -> void: open_settings.emit()))
		if not OS.has_feature("web"):
			buttons.add_child(Ui.button("Exit", func() -> void: get_tree().quit()))
		first.grab_focus.call_deferred()
		var version := Ui.outlined(Ui.label("Version %s · © 2026 K S Pankaj. All rights reserved." % ProjectSettings.get_setting("application/config/version"), 18, Ui.CREAM), 6)
		add_child(version)
		version.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
		version.offset_left = 86
		version.offset_top = -50

	func _ask_new() -> void:
		var ask := Question.new("Start a new life?", "Your current save is replaced the next time the game saves.", "Start new", func() -> void: new_game.emit())
		add_child(ask)


class Question:
	extends Control
	var _parts: Array

	func _init(title: String, text: String, yes: String, action: Callable) -> void:
		_parts = [title, text, yes, action]

	func _ready() -> void:
		theme = Ui.theme()
		Ui.full(self)
		var shade := ColorRect.new()
		shade.color = Color(Ui.INK, 0.7)
		add_child(Ui.full(shade))
		var centre := CenterContainer.new()
		add_child(Ui.full(centre))
		var card := PanelContainer.new()
		centre.add_child(card)
		var stack := Ui.column(14)
		stack.custom_minimum_size = Vector2(520, 0)
		card.add_child(stack)
		stack.add_child(Ui.label(_parts[0], 36, Ui.INK, true))
		var words := Ui.label(_parts[1], 23)
		words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		stack.add_child(words)
		var line := Ui.row(12)
		line.alignment = BoxContainer.ALIGNMENT_END
		stack.add_child(line)
		var no := Ui.button("Cancel", queue_free)
		line.add_child(no)
		line.add_child(Ui.button(_parts[2], func() -> void:
			queue_free()
			(_parts[3] as Callable).call(), true))
		no.grab_focus.call_deferred()


class PauseMenu:
	extends Control
	signal resume
	signal open_settings
	signal leave

	var _status: Label

	func _ready() -> void:
		theme = Ui.theme()
		Ui.full(self)
		var shade := ColorRect.new()
		shade.color = Color(Ui.INK, 0.55)
		add_child(Ui.full(shade))
		var centre := CenterContainer.new()
		add_child(Ui.full(centre))
		var card := PanelContainer.new()
		centre.add_child(card)
		var stack := Ui.column(14)
		stack.custom_minimum_size = Vector2(400, 0)
		card.add_child(stack)
		stack.add_child(Ui.label("Paused", 44, Ui.INK, true))
		var back := Ui.button("Resume", func() -> void: resume.emit(), true)
		stack.add_child(back)
		stack.add_child(Ui.button("Save game", func() -> void: _status.text = "Saved." if SaveSystem.save_game() else "Could not save. Is the disk full?"))
		stack.add_child(Ui.button("Settings", func() -> void: open_settings.emit()))
		stack.add_child(Ui.button("Save and quit to menu", func() -> void: leave.emit()))
		_status = Ui.label("", 21, Ui.TEAL.darkened(0.25))
		stack.add_child(_status)
		back.grab_focus.call_deferred()


class SettingsPanel:
	extends Control
	signal done

	func _ready() -> void:
		theme = Ui.theme()
		Ui.full(self)
		var shade := ColorRect.new()
		shade.color = Color(Ui.INK, 0.6)
		add_child(Ui.full(shade))
		var centre := CenterContainer.new()
		add_child(Ui.full(centre))
		var card := PanelContainer.new()
		centre.add_child(card)
		var stack := Ui.column(12)
		stack.custom_minimum_size = Vector2(760, 0)
		card.add_child(stack)
		stack.add_child(Ui.label("Settings", 44, Ui.INK, true))
		var group: Array[Button] = []
		var quality := Ui.row(8)
		for profile in Settings.PROFILES:
			var b := Ui.button(profile.capitalize(), func() -> void: pass)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.custom_minimum_size.y = 48
			b.pressed.connect(func() -> void:
				Settings.quality = profile
				Settings.apply()
				_mark(group))
			b.set_meta("profile", profile)
			group.append(b)
			quality.add_child(b)
		_line(stack, "Graphics", quality)
		_mark(group)
		if not OS.has_feature("web"):
			_line(stack, "Full screen", _switch(Settings.fullscreen, func(on: bool) -> void:
				Settings.fullscreen = on
				Settings.apply()))
		_line(stack, "Nights", _switch(Settings.nights, func(on: bool) -> void:
			Settings.nights = on
			if not on:
				GameClock.skip_night()))
		_line(stack, "Look speed", _slider(Settings.look_sensitivity, 0.2, 3.0, func(v: float) -> void: Settings.look_sensitivity = v))
		_line(stack, "Invert up and down", _switch(Settings.invert_y, func(on: bool) -> void: Settings.invert_y = on))
		_line(stack, "Camera movement effects", _switch(Settings.camera_effects, func(on: bool) -> void: Settings.camera_effects = on))
		for bus: Array in [["Master", "All sound"], ["Music", "Music"], ["Ambience", "City sounds"], ["Effects", "Effects"]]:
			_line(stack, bus[1], _slider(Settings.volume[bus[0]], 0.0, 1.0, func(v: float) -> void:
				Settings.volume[bus[0]] = v
				Settings.apply()))
		var close := Ui.button("Done", _close, true)
		close.size_flags_horizontal = Control.SIZE_SHRINK_END
		close.custom_minimum_size.x = 160
		stack.add_child(close)
		close.grab_focus.call_deferred()

	func _close() -> void:
		Settings.store()
		done.emit()

	func _unhandled_input(event: InputEvent) -> void:
		if event.is_action_pressed("pause"):
			get_viewport().set_input_as_handled()
			_close()

	func _mark(group: Array[Button]) -> void:
		for b in group:
			var on: bool = b.get_meta("profile") == Settings.quality
			b.add_theme_stylebox_override("normal", Ui.box(Ui.GOLD if on else Ui.CREAM, 18, 10, 5, Ui.GOLD.darkened(0.25) if on else Ui.SAND.darkened(0.18)))

	func _line(stack: VBoxContainer, title: String, control: Control) -> void:
		var line := Ui.row(18)
		var name_label := Ui.label(title, 24)
		name_label.custom_minimum_size = Vector2(290, 48)
		name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		line.add_child(name_label)
		control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(control)
		stack.add_child(line)

	func _slider(value: float, low: float, high: float, on_change: Callable) -> HSlider:
		var s := HSlider.new()
		s.min_value = low
		s.max_value = high
		s.step = 0.01
		s.value = value
		s.custom_minimum_size = Vector2(0, 34)
		s.value_changed.connect(on_change)
		return s

	func _switch(value: bool, on_change: Callable) -> Button:
		var b := Ui.button("On" if value else "Off", func() -> void: pass)
		b.toggle_mode = true
		b.button_pressed = value
		b.custom_minimum_size.y = 48
		b.toggled.connect(func(on: bool) -> void:
			b.text = "On" if on else "Off"
			on_change.call(on))
		return b
