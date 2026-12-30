class_name Hud
extends CanvasLayer

const CARRIED := 7  # rows in the backpack list

var _player: Player
var _progress: Progress
var _settings: GameSettings
var _root := Control.new()
var _cash := UiTheme.label("", 26, UiTheme.ACCENT)
var _gear := UiTheme.label("", 14, UiTheme.MUTED)
var _bar := ProgressBar.new()
var _pack := UiTheme.label("")
var _hoist := UiTheme.label("", 15, UiTheme.MUTED)
var _contents := VBoxContainer.new()
var _more := UiTheme.label("", 13, UiTheme.MUTED)
var _gear_icons := HBoxContainer.new()
var _gauge := DepthGauge.new()
var _haze := ColorRect.new()
var _notice_icon := Icons.rect("", 44)
var _status := UiTheme.label("", 14, UiTheme.MUTED)
var _message := Label.new()
var _notice := Label.new()
var _notice_left := 0.0
var _help := Label.new()
var _crosshair := Label.new()


func setup(player: Player, progress: Progress, settings: GameSettings) -> void:
	_player = player
	_settings = settings
	_progress = progress
	_root.theme = UiTheme.make()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_haze.set_anchors_preset(Control.PRESET_FULL_RECT)
	_haze.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var haze := ShaderMaterial.new()
	haze.shader = preload("res://shaders/heat.gdshader")
	_haze.material = haze
	_root.add_child(_haze)
	_root.add_child(_gauge)
	_gauge.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 20)
	_gauge.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	var panel := PanelContainer.new()
	panel.position = Vector2(20, 20)
	_root.add_child(panel)
	var column := VBoxContainer.new()
	panel.add_child(column)
	_bar.custom_minimum_size = Vector2(260, 10)
	_bar.show_percentage = false
	for i in 4:
		_gear_icons.add_child(Icons.rect("", 40))
	_contents.add_theme_constant_override("separation", 0)
	for i in CARRIED:
		var row := HBoxContainer.new()
		row.add_child(Icons.rect("", 24))
		var item := UiTheme.label("", 14, UiTheme.MUTED)
		item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(item)
		row.add_child(UiTheme.label("", 14))
		_contents.add_child(row)
	_contents.add_child(_more)
	for node: Control in [_cash, _gear_icons, _gear, _pack, _bar, _contents, _hoist, _status]:
		column.add_child(node)

	_crosshair.text = "+"
	_center(_crosshair, Control.PRESET_CENTER, 28)
	_center(_notice, Control.PRESET_CENTER, 22)
	_notice.position.y += 60
	_root.add_child(_notice_icon)
	_notice_icon.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	_notice_icon.position.y += 102
	_center(_message, Control.PRESET_CENTER_BOTTOM, 24)
	_message.position.y -= 90
	_center(_help, Control.PRESET_CENTER_BOTTOM, 15)
	_help.position.y -= 24
	for strip: Label in [_help, _message]:
		strip.add_theme_stylebox_override("normal", UiTheme.box(Color(0.055, 0.1, 0.085, 0.6), 6, 8))

	progress.backpack.changed.connect(_show_progress)
	progress.changed.connect(_show_progress)
	_show_progress()


func apply(settings: GameSettings) -> void:
	_help.visible = settings.value("show_help")
	var moves := PackedStringArray()
	for action: String in ["move_forward", "move_left", "move_back", "move_right"]:
		moves.append(settings.key_name(action))
	var letters := "".join(moves)
	var parts := PackedStringArray(["%s move" % (letters if letters.length() == 4 else "/".join(moves))])
	for item: Array in [["sprint", "sprint"], ["jump", "jump"], ["dig", "dig"], ["headlamp", "headlamp"],
			["interact", "workbench"], ["return_surface", "surface / back down"]]:
		parts.append("%s %s" % [settings.key_name(item[0]), item[1]])
	parts.append("Esc menu")
	_help.text = "   ".join(parts)


func notice(text: String, color := UiTheme.TEXT, icon := "", seconds := 1.4) -> void:
	# Keep something important up while smaller news comes in.
	if _notice_left > 1.4 and seconds <= 1.4:
		return
	_notice_icon.texture = Icons.of(icon) if icon else null
	_notice.text = text
	_notice.add_theme_color_override("font_color", color)
	_notice_left = seconds


func refresh(delta: float, near_bench: bool, ready_to_play: bool, heat := 0.0) -> void:
	_notice_left -= delta
	_notice.modulate.a = clampf(_notice_left * 3.0, 0.0, 1.0)
	_notice_icon.modulate.a = _notice.modulate.a
	var depth := _player.depth()
	_gauge.refresh(depth, _progress.suit(), heat)
	_haze.visible = heat > 0.0
	(_haze.material as ShaderMaterial).set_shader_parameter("heat", heat)
	_status.text = "%d fps" % Engine.get_frames_per_second() if _settings.value("show_fps") else ""
	_status.visible = not _status.text.is_empty()
	var use := _settings.key_name("interact")
	var pack := _progress.backpack
	# Bright in reach of ground, orange when there is no room, faint otherwise.
	_crosshair.modulate = Color(1, 1, 1, 0.45)
	if _player.in_reach:
		_crosshair.modulate = UiTheme.WARNING if pack.is_full() else UiTheme.ACCENT
	_hoist.visible = _progress.hoist_level > 0
	if _progress.hoist().get("belt", false):
		_hoist.text = "Conveyor running"
	elif _progress.load_value > 0:
		_hoist.text = "Hoist: %s arriving in %d s" % [UiTheme.money(_progress.load_value), ceili(_progress.load_seconds)]
	else:
		_hoist.text = "Hoist ready   (%s sends your load)" % _settings.key_name("hoist")
	if not ready_to_play:
		_message.text = "Building ground..."
	elif _player.too_hot():
		_message.text = "Too hot! Your %s only protects you to %d °C. Go back up, or press %s" % [
			_progress.suit().name.to_lower(), _progress.suit().limit, _settings.key_name("return_surface")]
		if _progress.suit_level == 0:
			_message.text = _message.text.replace("protects", "protect")
	elif near_bench and pack.used() > 0.0:
		_message.text = "%s   Sell everything for %s" % [use, UiTheme.money(pack.value())]
	elif near_bench:
		_message.text = "%s   Upgrade your gear" % use
		if _player.dig_spot:
			_message.text += "      %s   Back down to %s" % [_settings.key_name("return_surface"), distance(_player.dig_spot.depth)]
	elif pack.is_full() and _progress.load_value > 0:
		_message.text = "Backpack full. The hoist is still on its way"
	elif pack.is_full() and _progress.hoist_level > 0:
		_message.text = "Backpack full. Press %s to send it up the hoist" % _settings.key_name("hoist")
	elif pack.is_full():
		_message.text = "Backpack full. Sell it at the workbench (%s returns to the surface)" % _settings.key_name("return_surface")
	elif _progress.earned == 0 and pack.used() <= 0.0:
		_message.text = "Look down at the grass and hold %s to dig" % _settings.key_name("dig")
	else:
		_message.text = ""
	_message.visible = not _message.text.is_empty()


## 14.2 m, then 12.345 km once it is far.
static func distance(metres: float, rough := false) -> String:
	if rough and metres >= 1000.0:
		return "%.1f km" % (metres / 1000.0)
	return "%.1f m" % metres if metres < 1000.0 else "%.3f km" % (metres / 1000.0)


func _show_progress() -> void:
	var pack := _progress.backpack
	_cash.text = UiTheme.money(_progress.cash)
	var gear := [_progress.shovel(), _progress.pack(), _progress.suit(), _progress.hoist()]
	for i in gear.size():
		(_gear_icons.get_child(i) as TextureRect).texture = Icons.of(gear[i].name)
	_gear.text = "%s  /  %s" % [_progress.shovel().name, _progress.pack().name]
	_pack.text = "Backpack  %d / %d" % [roundi(pack.used()), roundi(pack.capacity)]
	if pack.used() > 0.0:
		_pack.text += "   worth %s" % UiTheme.money(pack.value())
	_bar.max_value = pack.capacity
	_bar.value = pack.used()
	_bar.modulate = UiTheme.WARNING if pack.is_full() else Color.WHITE
	# The most valuable things first.
	var carried: Array = pack.contents.keys().filter(func(item: String) -> bool: return pack.contents[item] >= 0.05)
	carried.sort_custom(func(a: String, b: String) -> bool:
		return pack.contents[a] * Gear.rate(a) > pack.contents[b] * Gear.rate(b))
	for i in CARRIED:
		var row := _contents.get_child(i) as HBoxContainer
		row.visible = i < carried.size()
		if row.visible:
			(row.get_child(0) as TextureRect).texture = Icons.of(carried[i])
			(row.get_child(1) as Label).text = "%s  %.1f" % [carried[i], pack.contents[carried[i]]]
			(row.get_child(2) as Label).text = UiTheme.money(roundi(pack.contents[carried[i]] * Gear.rate(carried[i])))
	_more.visible = carried.size() > CARRIED
	_more.text = "and %d more" % (carried.size() - CARRIED)
	# A conveyor empties the pack as it fills, so a list would only flicker.
	_contents.visible = not carried.is_empty() and not _progress.hoist().get("belt", false)


func _center(label: Label, preset: Control.LayoutPreset, font_size: int) -> void:
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_constant_override("outline_size", 6)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	label.grow_vertical = Control.GROW_DIRECTION_BOTH
	_root.add_child(label)
	label.set_anchors_and_offsets_preset(preset)
