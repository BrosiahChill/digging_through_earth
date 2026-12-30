class_name SettingsMenu
extends CanvasLayer
## Builds a page of controls from the tables in GameSettings.

signal closed

var settings: GameSettings
var page := "Graphics"
var listening := ""  # the action waiting for a new key

var _message := ""
var _scroll: ScrollContainer


func _ready() -> void:
	layer = 4
	hide()


func open() -> void:
	_message = ""
	show_page(page)
	show()


func close() -> void:
	listening = ""
	settings.save()
	hide()
	closed.emit()


func show_page(name: String) -> void:
	var keep := _scroll.scroll_vertical if _scroll != null and name == page else 0
	page = name
	for child in get_children():
		child.queue_free()
	var column := UiTheme.dialog(self, 720)
	column.add_child(UiTheme.label("Settings", 30))

	var tabs := HBoxContainer.new()
	column.add_child(tabs)
	for tab: String in GameSettings.PAGES:
		var button := UiTheme.button(tab, _open_tab.bind(tab))
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if tab == page:
			UiTheme.highlight(button)
		tabs.add_child(button)

	_scroll = ScrollContainer.new()
	_scroll.custom_minimum_size.y = 400
	# Always reserve the scrollbar, so controls line up from page to page.
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(_scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_right", 14)
	_scroll.add_child(margin)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 8)
	margin.add_child(rows)
	if page == "Graphics":
		_add_row(rows, "Overall quality", _preset_control())
	for item: Dictionary in GameSettings.PAGES[page]:
		var usable: bool = not item.has("needs") or settings.value(item.needs[0]) == item.needs[1]
		_add_row(rows, item.name, _control(item), item.get("hint", ""), usable)
	if page == "Keybinds":
		for action: String in GameSettings.ACTIONS:
			_add_row(rows, GameSettings.ACTIONS[action], _key_control(action))
		_add_row(rows, "Menu", UiTheme.label("Esc (fixed)", 17, UiTheme.MUTED))
	_scroll.set_deferred("scroll_vertical", keep)

	column.add_child(UiTheme.label(_message, 15, UiTheme.ACCENT))
	var bottom := HBoxContainer.new()
	column.add_child(bottom)
	var reset := UiTheme.button("Reset this page", _reset)
	var back := UiTheme.highlight(UiTheme.button("Done  (Esc)", close))
	for button: Button in [reset, back]:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bottom.add_child(button)


func listen(action: String) -> void:
	listening = action
	_message = "Press a key or mouse button for \"%s\". Esc cancels." % GameSettings.ACTIONS[action]
	show_page(page)


func _input(event: InputEvent) -> void:
	if not visible or listening.is_empty():
		return
	if not (event is InputEventKey or event is InputEventMouseButton):
		return
	get_viewport().set_input_as_handled()
	if not event.pressed or event.is_echo():
		return
	if event is InputEventKey and event.physical_keycode == KEY_ESCAPE:
		_message = "Nothing changed."
	elif GameSettings._to_text(event).is_empty():
		return  # the wheel and unknown keys: keep waiting
	else:
		var action := listening
		var other := settings.bind(action, event)
		_message = "%s is now %s." % [GameSettings.ACTIONS[action], settings.key_name(action)]
		if other:
			_message += " %s moved to %s." % [GameSettings.ACTIONS[other], settings.key_name(other)]
		settings.save()
	listening = ""
	show_page(page)


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func _open_tab(tab: String) -> void:
	_message = ""
	listening = ""
	show_page(tab)


func _reset() -> void:
	listening = ""
	settings.reset_page(page)
	_message = "%s settings are back to their defaults." % page
	show_page(page)


func _add_row(rows: VBoxContainer, title: String, control: Control, hint := "", usable := true) -> void:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = 38
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", -3)
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_child(UiTheme.label(title))
	if hint:
		words.add_child(UiTheme.label(hint, 13, UiTheme.MUTED))
	row.add_child(words)
	if not usable:
		row.modulate.a = 0.4
		for part: Control in [control] + control.get_children():
			part.mouse_filter = Control.MOUSE_FILTER_IGNORE
			if part is Slider:
				part.editable = false
	control.custom_minimum_size.x = 330
	control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	control.focus_mode = Control.FOCUS_NONE
	row.add_child(control)
	rows.add_child(row)


func _control(item: Dictionary) -> Control:
	if item.has("choices"):
		return _choice(item.choices, settings.value(item.key), func(to: String) -> void:
			settings.change(item.key, to)
			if page == "Graphics":
				show_page(page))
	if item.has("min"):
		return _slider(item)
	var toggle := CheckButton.new()
	toggle.button_pressed = settings.value(item.key)
	toggle.text = "On" if toggle.button_pressed else "Off"
	toggle.toggled.connect(func(on: bool) -> void:
		settings.change(item.key, on)
		show_page(page))
	return toggle


func _preset_control() -> Control:
	var names: Array = GameSettings.PRESETS.keys()
	var current := settings.preset()
	if current == "Custom":
		names.append("Custom")
	return _choice(names, current, func(to: String) -> void:
		settings.use_preset(to)
		show_page(page))


func _choice(names: Array, current: String, action: Callable) -> OptionButton:
	var list := OptionButton.new()
	for name: String in names:
		list.add_item(name)
	list.selected = names.find(current)
	list.item_selected.connect(func(i: int) -> void: action.call(names[i]))
	return list


func _slider(item: Dictionary) -> Control:
	var box := HBoxContainer.new()
	var slider := HSlider.new()
	slider.min_value = item.min
	slider.max_value = item.max
	slider.step = item.step
	slider.value = settings.value(item.key)
	slider.focus_mode = Control.FOCUS_NONE
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var number := UiTheme.label("%d%s" % [slider.value, item.unit])
	number.custom_minimum_size.x = 64
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	slider.value_changed.connect(func(to: float) -> void:
		number.text = "%d%s" % [to, item.unit]
		# Resizing the interface under the mouse would make the slider run away.
		if item.key != "ui_scale":
			settings.change(item.key, to))
	slider.drag_ended.connect(func(_moved: bool) -> void: settings.change(item.key, slider.value))
	box.add_child(slider)
	box.add_child(number)
	return box


func _key_control(action: String) -> Control:
	var waiting := listening == action
	var button := UiTheme.button("Press a key..." if waiting else settings.key_name(action), listen.bind(action))
	if waiting:
		button.add_theme_color_override("font_color", UiTheme.ACCENT)
	return button
