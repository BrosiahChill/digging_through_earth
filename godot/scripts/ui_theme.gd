class_name UiTheme
extends RefCounted
## One look for every panel and button.

const ACCENT := Color("ffca58")
const TEXT := Color("fff9ea")
const MUTED := Color("b9c4b8")
const WARNING := Color("ff8650")
const DARK := Color("14211c")


static func make() -> Theme:
	var theme := Theme.new()
	theme.default_font_size = 17
	theme.set_color("font_color", "Label", TEXT)
	theme.set_stylebox("panel", "PanelContainer", box(Color(0.055, 0.1, 0.085, 0.94), 8, 18))
	theme.set_stylebox("background", "ProgressBar", box(Color(1, 1, 1, 0.12), 4, 0))
	theme.set_stylebox("fill", "ProgressBar", box(ACCENT, 4, 0))
	theme.set_stylebox("normal", "Button", box(Color(1, 1, 1, 0.08), 6, 12))
	theme.set_stylebox("hover", "Button", box(Color(1, 1, 1, 0.17), 6, 12))
	theme.set_stylebox("pressed", "Button", box(Color(1, 1, 1, 0.25), 6, 12))
	theme.set_stylebox("disabled", "Button", box(Color(1, 1, 1, 0.03), 6, 12))
	# Switches look the same on or off apart from the switch and its label.
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		theme.set_stylebox(state, "CheckButton", box(Color(1, 1, 1, 0.16 if "hover" in state else 0.08), 6, 7))
	theme.set_color("font_pressed_color", "CheckButton", ACCENT)
	theme.set_color("font_hover_pressed_color", "CheckButton", ACCENT)
	theme.set_color("button_checked_color", "CheckButton", ACCENT)
	for state in ["normal", "hover", "pressed", "disabled"]:
		theme.set_stylebox(state, "OptionButton", theme.get_stylebox(state, "Button").duplicate())
		(theme.get_stylebox(state, "OptionButton") as StyleBoxFlat).set_content_margin_all(7)
	theme.set_stylebox("panel", "PopupMenu", box(Color(0.09, 0.15, 0.13), 6, 8))
	theme.set_stylebox("hover", "PopupMenu", box(Color(1, 1, 1, 0.15), 4, 4))
	theme.set_stylebox("slider", "HSlider", box(Color(1, 1, 1, 0.15), 3, 3))
	theme.set_stylebox("grabber_area", "HSlider", box(ACCENT, 3, 3))
	theme.set_stylebox("grabber_area_highlight", "HSlider", box(ACCENT, 3, 3))
	theme.set_color("font_color", "Button", TEXT)
	theme.set_color("font_disabled_color", "Button", Color(1, 1, 1, 0.6))
	return theme


static func box(color: Color, radius: int, padding: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	style.set_content_margin_all(padding)
	return style


static func label(text: String, size := 17, color := TEXT) -> Label:
	var node := Label.new()
	node.text = text
	node.add_theme_font_size_override("font_size", size)
	node.add_theme_color_override("font_color", color)
	return node


## Fills a button with the accent colour: the main action, or the open tab.
static func highlight(node: Button) -> Button:
	node.add_theme_stylebox_override("normal", box(ACCENT, 6, 12))
	node.add_theme_stylebox_override("hover", box(ACCENT.lightened(0.25), 6, 12))
	node.add_theme_stylebox_override("pressed", box(ACCENT.darkened(0.15), 6, 12))
	for state in ["font_color", "font_hover_color", "font_pressed_color"]:
		node.add_theme_color_override(state, DARK)
	return node


## 3642 becomes "$3,642".
static func money(amount: int) -> String:
	var digits := str(amount)
	for i in range(digits.length() - 3, 0, -3):
		digits = digits.insert(i, ",")
	return "$" + digits


static func button(text: String, action: Callable) -> Button:
	var node := Button.new()
	node.text = text
	node.focus_mode = Control.FOCUS_NONE
	node.pressed.connect(action)
	return node


## A centred panel over a dimmed screen. Returns the column to put things in.
static func dialog(parent: CanvasLayer, width: float) -> VBoxContainer:
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.55)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.theme = make()
	parent.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = width
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	panel.add_child(column)
	return column
