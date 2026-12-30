class_name PauseMenu
extends CanvasLayer

signal resumed
signal settings_requested
signal restart_confirmed
signal quit_requested

var _title: Label
var _resume: Button
var _restart: Button
var _sure := false


func _ready() -> void:
	layer = 3
	var column := UiTheme.dialog(self, 380)
	_title = UiTheme.label("Paused", 30)
	column.add_child(_title)
	_resume = UiTheme.highlight(UiTheme.button("Resume  (Esc)", close))
	column.add_child(_resume)
	column.add_child(UiTheme.button("Settings", func() -> void: settings_requested.emit()))
	_restart = UiTheme.button("", _on_restart)
	column.add_child(_restart)
	column.add_child(UiTheme.button("Save and quit", func() -> void: quit_requested.emit()))
	column.add_child(UiTheme.label("The game also saves as you play.\nSound effects by elevenlabs.io", 14, UiTheme.MUTED))
	hide()


## The same menu greets you when the game starts.
func open(starting := false) -> void:
	_title.text = "Digging test" if starting else "Paused"
	_resume.text = "Play" if starting else "Resume  (Esc)"
	_sure = false
	_restart.text = "Start over"
	_restart.remove_theme_color_override("font_color")
	show()


func close() -> void:
	hide()
	resumed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func _on_restart() -> void:
	if _sure:
		restart_confirmed.emit()
	else:
		_sure = true
		_restart.text = "Erase yard, money and gear? Click again"
		_restart.add_theme_color_override("font_color", UiTheme.WARNING)
		_restart.add_theme_color_override("font_hover_color", UiTheme.WARNING)
