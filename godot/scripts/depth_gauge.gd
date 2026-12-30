class_name DepthGauge
extends PanelContainer
## Top right: how deep you are, which layer you are in and what is in it, and
## how hot the rock is compared with what your clothing can take.

const ROWS := 5
const COOL := Color("6fc3e8")
const HOT := Color("ff5a36")

var _depth := UiTheme.label("", 30, UiTheme.ACCENT)
var _layer := UiTheme.label("", 17)
var _layer_icon := Icons.rect("", 48)
var _column := CrustColumn.new()
var _suit_icon := Icons.rect("", 34)
var _temperature := UiTheme.label("", 19)
var _limit := UiTheme.label("", 13, UiTheme.MUTED)
var _heat := ProgressBar.new()
var _makeup := GridContainer.new()
var _shown_layer := -1


func _init() -> void:
	custom_minimum_size.x = 292
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	add_child(box)

	var top := HBoxContainer.new()
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", -4)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_child(_depth)
	words.add_child(_layer)
	top.add_child(words)
	top.add_child(_layer_icon)
	box.add_child(top)
	box.add_child(_column)

	var warmth := HBoxContainer.new()
	warmth.add_theme_constant_override("separation", 10)
	warmth.add_child(_suit_icon)
	var degrees := VBoxContainer.new()
	degrees.add_theme_constant_override("separation", -3)
	degrees.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	degrees.add_child(_temperature)
	degrees.add_child(_limit)
	warmth.add_child(degrees)
	box.add_child(warmth)
	_heat.custom_minimum_size.y = 8
	_heat.show_percentage = false
	_heat.max_value = 1.0
	box.add_child(_heat)

	_makeup.columns = 2
	_makeup.add_theme_constant_override("h_separation", 6)
	_makeup.add_theme_constant_override("v_separation", 1)
	box.add_child(_makeup)


func refresh(depth: float, suit: Dictionary, heat: float) -> void:
	var layer := Geology.layer_index(depth)
	var degrees := Geology.temperature(depth)
	_depth.text = Hud.distance(depth)
	if layer != _shown_layer:
		_shown_layer = layer
		_layer.text = Geology.LAYERS[layer].name
		_layer_icon.texture = Icons.of("layer " + _layer.text)
		_show_makeup(layer)
	_column.show_at(layer, depth, Geology.depth_of_temperature(suit.limit))
	_suit_icon.texture = Icons.of(suit.name)
	_temperature.text = "%d °C" % roundi(degrees)
	_temperature.add_theme_color_override("font_color", HOT if degrees > suit.limit else (UiTheme.WARNING if degrees > suit.limit * 0.9 else UiTheme.TEXT))
	_limit.text = "%s, safe to %d °C" % [suit.name, suit.limit]
	# Fills with the rock's warmth, then with your own once it is too hot.
	_heat.value = heat if heat > 0.0 else clampf((degrees - 10.0) / (suit.limit - 10.0), 0.0, 1.0)
	_heat.modulate = HOT if heat > 0.0 else Color.WHITE.lerp(UiTheme.WARNING, smoothstep(0.7, 1.0, _heat.value))


## The main ingredients, always including the most valuable ones.
func _show_makeup(layer: int) -> void:
	for child in _makeup.get_children():
		child.queue_free()
	var parts := Geology.makeup(layer)
	var ores: Dictionary = Geology.LAYERS[layer].ores
	var room := ROWS * 2 - ores.size()
	for part: Array in parts:
		if not ores.has(part[0]):
			if room <= 0:
				continue
			room -= 1
		var row := HBoxContainer.new()
		row.custom_minimum_size.x = 125
		row.add_theme_constant_override("separation", 4)
		row.add_child(Icons.rect(part[0], 20))
		var item := UiTheme.label(part[0], 12, UiTheme.ACCENT if ores.has(part[0]) else UiTheme.TEXT)
		item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(item)
		row.add_child(UiTheme.label(percent(part[1]), 12, UiTheme.MUTED))
		_makeup.add_child(row)


static func percent(share: float) -> String:
	if share >= 9.95:
		return "%d%%" % roundi(share)
	return "%.1f%%" % share if share >= 0.95 else "%.2f%%" % share


## A cut through the crust. Every layer gets the same height, however thick it
## is, or the soil would be thinner than a hair.
class CrustColumn extends Control:
	const BAND := 17.0
	const LEFT := 16.0
	const WIDE := 54.0

	var _layer := 0
	var _marker := 0.0
	var _safe := 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(256, BAND * Geology.LAYERS.size() + 4)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func show_at(layer: int, depth: float, safe_depth: float) -> void:
		var marker := roundf(_height_of(depth) * 2.0) / 2.0
		var safe := _height_of(safe_depth)
		if marker != _marker or safe != _safe or layer != _layer:
			_marker = marker
			_safe = safe
			_layer = layer
			queue_redraw()

	static func _height_of(depth: float) -> float:
		var layer := Geology.layer_index(depth)
		var top: float = Geology.LAYERS[layer].top
		return 2.0 + BAND * (layer + clampf((depth - top) / (Geology.bottom_of(layer) - top), 0.0, 1.0))

	func _draw() -> void:
		var font := get_theme_default_font()
		var count := Geology.LAYERS.size()
		var height := BAND * count
		draw_style_box(UiTheme.box(Color(0, 0, 0, 0.55), 5, 0), Rect2(LEFT - 2, 0, WIDE + 4, height + 4))
		for i in count:
			var color := Color(Geology.LAYERS[i].color)
			var y := 2.0 + i * BAND
			var band := Rect2(LEFT, y, WIDE, BAND)
			draw_rect(band, color)
			_draw_grain(Geology.LAYERS[i].look, band, color, i)
			draw_line(Vector2(LEFT, y), Vector2(LEFT + WIDE, y), Color(0, 0, 0, 0.35), 1.0)
			var here := i == _layer
			var ink := UiTheme.ACCENT if here else Color(UiTheme.MUTED, 0.5 if y > _safe else 0.9)
			if here:
				draw_style_box(UiTheme.box(Color(1, 1, 1, 0.1), 3, 0), Rect2(LEFT + WIDE + 5, y, size.x - LEFT - WIDE - 5, BAND))
			draw_string(font, Vector2(LEFT + WIDE + 11, y + 13), Geology.LAYERS[i].name, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ink)
			draw_string(font, Vector2(size.x - 58, y + 13), _short(Geology.LAYERS[i].top), HORIZONTAL_ALIGNMENT_RIGHT, 53, 11, ink)
		# The dug shaft, then everything that is still too hot, then where you are.
		draw_rect(Rect2(LEFT + WIDE * 0.5 - 3, 2, 6, _marker - 2.0), Color(0.04, 0.05, 0.05, 0.85))
		if _safe < height + 1.0:
			draw_rect(Rect2(LEFT, _safe, WIDE, height + 2.0 - _safe), Color(1.0, 0.2, 0.05, 0.38))
			for x in range(0, int(WIDE), 8):
				draw_line(Vector2(LEFT + x, _safe), Vector2(LEFT + x + 5, _safe), HOT, 2.0)
		draw_colored_polygon(PackedVector2Array([Vector2(1, _marker - 7), Vector2(LEFT - 3, _marker), Vector2(1, _marker + 7)]), UiTheme.ACCENT)
		draw_line(Vector2(LEFT - 2, _marker), Vector2(LEFT + WIDE + 2, _marker), UiTheme.ACCENT, 2.0)

	## A hint of each rock's texture.
	func _draw_grain(look: String, band: Rect2, color: Color, index: int) -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = index + 3
		if look in ["banded", "laminated"]:
			for i in 3:
				var y := band.position.y + 4.0 + i * 5.0
				var bend := 1.5 if look == "banded" else 0.0
				draw_polyline(PackedVector2Array([Vector2(band.position.x, y), Vector2(band.position.x + WIDE * 0.35, y - bend),
					Vector2(band.position.x + WIDE * 0.7, y + bend), Vector2(band.end.x, y)]), color.lightened(0.2) if i % 2 else color.darkened(0.3), 1.5)
			return
		for i in 26:
			var at := band.position + Vector2(rng.randf_range(2, WIDE - 2), rng.randf_range(2, BAND - 2))
			var spot := color.lightened(0.28) if i % 2 else color.darkened(0.32)
			if look == "speckled":
				draw_rect(Rect2(at - Vector2(1.5, 1), Vector2(3, 2)), spot)
			else:
				draw_circle(at, rng.randf_range(0.6, 2.4 if look == "pebbles" else 1.3), spot)

	static func _short(metres: float) -> String:
		if metres < 1.0:
			return "%d cm" % roundi(metres * 100.0) if metres > 0.0 else "0 m"
		return "%d m" % metres if metres < 1000.0 else "%s km" % String.num(metres / 1000.0, 1).trim_suffix(".0")
