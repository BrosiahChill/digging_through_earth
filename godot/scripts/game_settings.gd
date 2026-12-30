class_name GameSettings
extends RefCounted
## Every option in the game: its page, name, range and default. The settings
## screen is built from these tables, so adding a line here adds a control.

signal changed(key: String)

const PAGES := {
	"Graphics": [
		{"key": "window_mode", "name": "Display mode", "choices": ["Windowed", "Borderless fullscreen", "Exclusive fullscreen"], "default": "Windowed"},
		{"key": "window_size", "name": "Window size", "needs": ["window_mode", "Windowed"], "choices": ["1280 x 720", "1600 x 900", "1920 x 1080", "2560 x 1440"], "default": "1600 x 900"},
		{"key": "vsync", "name": "VSync", "hint": "Prevents tearing by matching your monitor", "choices": ["Off", "On", "Adaptive"], "default": "On"},
		{"key": "max_fps", "name": "Frame rate limit", "choices": ["30", "60", "90", "120", "144", "165", "240", "Unlimited"], "default": "Unlimited"},
		{"key": "fov", "name": "Field of view", "min": 60, "max": 110, "step": 1, "default": 70, "unit": "°"},
		{"key": "brightness", "name": "Brightness", "min": 50, "max": 200, "step": 5, "default": 100, "unit": "%"},
		{"key": "render_scale", "name": "Render resolution", "min": 50, "max": 150, "step": 5, "default": 100, "unit": "%", "hint": "Lower is faster, higher is sharper"},
		{"key": "antialiasing", "name": "Anti-aliasing", "hint": "Smooths jagged edges", "choices": ["Off", "FXAA", "MSAA 2x", "MSAA 4x", "MSAA 8x", "TAA"], "default": "MSAA 4x"},
		{"key": "shadows", "name": "Shadows", "choices": ["Off", "Low", "Medium", "High"], "default": "High"},
		{"key": "grass", "name": "Grass", "choices": ["Off", "Low", "Medium", "High"], "default": "High"},
		{"key": "textures", "name": "Texture sharpness", "hint": "Keeps ground detail crisp at an angle", "choices": ["Off", "2x", "4x", "8x", "16x"], "default": "8x"},
		{"key": "ssao", "name": "Ambient occlusion", "hint": "Soft shading in corners and tunnels", "default": true},
	],
	"Sound": [
		{"key": "sound_on", "name": "Sound", "default": true},
		{"key": "volume_master", "needs": ["sound_on", true], "name": "Master volume", "min": 0, "max": 100, "step": 5, "default": 100, "unit": "%"},
		{"key": "volume_ambience", "needs": ["sound_on", true], "name": "Birdsong", "min": 0, "max": 200, "step": 5, "default": 100, "unit": "%"},
		{"key": "volume_effects", "needs": ["sound_on", true], "name": "Digging and effects", "min": 0, "max": 200, "step": 5, "default": 100, "unit": "%"},
		{"key": "volume_steps", "needs": ["sound_on", true], "name": "Footsteps", "min": 0, "max": 200, "step": 5, "default": 100, "unit": "%"},
		{"key": "mute_in_background", "name": "Mute when in the background", "default": true},
	],
	"Mouse": [
		{"key": "sensitivity", "name": "Sensitivity", "min": 10, "max": 400, "step": 5, "default": 100, "unit": "%"},
		{"key": "sensitivity_vertical", "name": "Vertical sensitivity", "min": 25, "max": 200, "step": 5, "default": 100, "unit": "%"},
		{"key": "invert_y", "name": "Invert up and down", "default": false},
		{"key": "mouse_type", "name": "Mouse type", "hint": "Remote desktop keeps turning at the screen edge", "choices": ["Automatic", "Normal", "Remote desktop"], "default": "Automatic"},
	],
	"Keybinds": [],
	"Game": [
		{"key": "show_circle", "name": "Digging circle", "hint": "Shows what the next scoop takes", "default": true},
		{"key": "toggle_dig", "name": "Click once to keep digging", "default": false},
		{"key": "toggle_sprint", "name": "Press once to keep sprinting", "default": false},
		{"key": "head_bob", "name": "Camera sway while walking", "hint": "Turn off if it makes you feel sick", "default": true},
		{"key": "ui_scale", "name": "Interface size", "min": 80, "max": 130, "step": 5, "default": 100, "unit": "%"},
		{"key": "show_help", "name": "Show controls on screen", "default": true},
		{"key": "show_fps", "name": "Show frame rate", "default": true},
	],
}
const PRESETS := {
	"Low": {"render_scale": 75, "antialiasing": "FXAA", "shadows": "Low", "grass": "Low", "textures": "2x", "ssao": false},
	"Medium": {"render_scale": 100, "antialiasing": "MSAA 2x", "shadows": "Medium", "grass": "Medium", "textures": "4x", "ssao": false},
	"High": {"render_scale": 100, "antialiasing": "MSAA 4x", "shadows": "High", "grass": "High", "textures": "8x", "ssao": true},
	"Ultra": {"render_scale": 125, "antialiasing": "MSAA 8x", "shadows": "High", "grass": "High", "textures": "16x", "ssao": true},
}
const ACTIONS := {
	"move_forward": "Move forward", "move_back": "Move back", "move_left": "Move left", "move_right": "Move right",
	"sprint": "Sprint", "jump": "Jump", "dig": "Dig", "interact": "Use workbench",
	"headlamp": "Headlamp", "hoist": "Send load up the hoist", "return_surface": "Surface / back down",
}

var path := ""
var existed := false  # whether a settings file was found

var _values := {}
var _bindings := {}  # action -> "key:<physical code>" or "mouse:<button>"


func _init(file_path: String) -> void:
	path = file_path
	for page: String in PAGES:
		for item: Dictionary in PAGES[page]:
			_values[item.key] = item.default
	for action: String in ACTIONS:
		_bindings[action] = default_binding(action)
	var file := ConfigFile.new()
	existed = file.load(path) == OK
	if existed:
		for page: String in PAGES:
			for item: Dictionary in PAGES[page]:
				_values[item.key] = _valid(item, file.get_value("settings", item.key, item.default))
		for action: String in ACTIONS:
			var saved: Variant = file.get_value("keys", action, "")
			if saved is String and _to_event(saved) != null:
				_bindings[action] = saved
	for action: String in ACTIONS:
		_apply_binding(action)


func save() -> bool:
	var file := ConfigFile.new()
	for key: String in _values:
		file.set_value("settings", key, _values[key])
	for action: String in _bindings:
		file.set_value("keys", action, _bindings[action])
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	return file.save(path) == OK


func value(key: String) -> Variant:
	return _values[key]


## Percent sliders as a factor: 100 becomes 1.0.
func factor(key: String) -> float:
	return _values[key] / 100.0


func change(key: String, to: Variant) -> void:
	for page: String in PAGES:
		for item: Dictionary in PAGES[page]:
			if item.key == key:
				to = _valid(item, to)
				if _values[key] != to:
					_values[key] = to
					changed.emit(key)
				return


func preset() -> String:
	for name: String in PRESETS:
		var matches := true
		for key: String in PRESETS[name]:
			matches = matches and _values[key] == PRESETS[name][key]
		if matches:
			return name
	return "Custom"


func use_preset(name: String) -> void:
	for key: String in PRESETS.get(name, {}):
		change(key, PRESETS[name][key])


func reset_page(page: String) -> void:
	for item: Dictionary in PAGES[page]:
		change(item.key, item.default)
	if page == "Keybinds":
		for action: String in ACTIONS:
			_bindings[action] = default_binding(action)
			_apply_binding(action)
		changed.emit("keys")


## Assigns a key or mouse button. If another action already uses it, the two
## swap, so nothing is ever left without a key. Returns that other action.
func bind(action: String, event: InputEvent) -> String:
	var wanted := _to_text(event)
	if wanted.is_empty():
		return ""
	var other := ""
	for name: String in ACTIONS:
		if name != action and _bindings[name] == wanted:
			other = name
			_bindings[name] = _bindings[action]
			_apply_binding(name)
	_bindings[action] = wanted
	_apply_binding(action)
	changed.emit("keys")
	return other


## What to call an action's key on screen, in the player's keyboard layout.
func key_name(action: String) -> String:
	var event := _to_event(_bindings[action])
	if event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				return "Left mouse"
			MOUSE_BUTTON_RIGHT:
				return "Right mouse"
			MOUSE_BUTTON_MIDDLE:
				return "Middle mouse"
		return "Mouse %d" % event.button_index
	var code: Key = event.physical_keycode
	if DisplayServer.get_name() != "headless":
		code = DisplayServer.keyboard_get_label_from_physical(code)
	return OS.get_keycode_string(code)


static func default_binding(action: String) -> String:
	return _to_text(ProjectSettings.get_setting("input/" + action).events[0])


func _apply_binding(action: String) -> void:
	InputMap.action_erase_events(action)
	InputMap.action_add_event(action, _to_event(_bindings[action]))


static func _to_text(event: InputEvent) -> String:
	if event is InputEventKey and event.physical_keycode not in [KEY_NONE, KEY_ESCAPE]:
		return "key:%d" % event.physical_keycode
	# The wheel can't be held down, so it can't be bound.
	if event is InputEventMouseButton and event.button_index not in [
			MOUSE_BUTTON_NONE, MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT]:
		return "mouse:%d" % event.button_index
	return ""


static func _to_event(text: String) -> InputEvent:
	var code := text.get_slice(":", 1).to_int()
	if code <= 0:
		return null
	if text.begins_with("key:"):
		var key := InputEventKey.new()
		key.physical_keycode = code as Key
		return key
	if text.begins_with("mouse:"):
		var mouse := InputEventMouseButton.new()
		mouse.button_index = code as MouseButton
		return mouse
	return null


static func _valid(item: Dictionary, to: Variant) -> Variant:
	if item.has("choices"):
		return to if to in item.choices else item.default
	if item.has("min"):
		if not (to is int or to is float):
			return item.default
		return clampi(roundi(to), item.min, item.max)
	return to if to is bool else item.default
