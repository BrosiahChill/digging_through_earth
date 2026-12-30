class_name Shop
extends CanvasLayer
## The workbench: shows what was sold and offers the next upgrades.

signal closed
signal bought

var progress: Progress
var settings: GameSettings

var _column: VBoxContainer
var _offers: GridContainer


func _ready() -> void:
	layer = 2
	hide()


func open(receipt: Dictionary) -> void:
	_show(receipt, "")
	show()


func close() -> void:
	hide()
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not event.is_pressed() or event.is_echo():
		return
	if event is InputEventKey and event.physical_keycode == KEY_1:
		buy_shovel()
	elif event is InputEventKey and event.physical_keycode == KEY_2:
		buy_pack()
	elif event is InputEventKey and event.physical_keycode == KEY_3:
		buy_hoist()
	elif event is InputEventKey and event.physical_keycode == KEY_4:
		buy_suit()
	elif event.is_action("interact") or event.is_action("ui_cancel"):
		close()
	get_viewport().set_input_as_handled()


func buy_shovel() -> void:
	if progress.buy_shovel():
		bought.emit()
		_show({}, "%s equipped." % progress.shovel().name)


func buy_pack() -> void:
	if progress.buy_pack():
		bought.emit()
		_show({}, "%s equipped." % progress.pack().name)


func buy_hoist() -> void:
	if progress.buy_hoist():
		bought.emit()
		_show({}, "%s installed." % progress.hoist().name)


func buy_suit() -> void:
	if progress.buy_suit():
		bought.emit()
		_show({}, "%s on." % progress.suit().name)


func _show(receipt: Dictionary, message: String) -> void:
	for child in get_children():
		child.queue_free()
	_column = UiTheme.dialog(self, 900)
	var top := HBoxContainer.new()
	_column.add_child(top)
	var title := UiTheme.label("Workbench", 30)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	top.add_child(UiTheme.label(UiTheme.money(progress.cash), 30, UiTheme.ACCENT))

	if receipt:
		# The ones that brought in the most, so a mixed load still fits on screen.
		var items: Array = receipt.items.keys().filter(func(item: String) -> bool: return receipt.items[item] >= 0.05)
		items.sort_custom(func(a: String, b: String) -> bool:
			return receipt.items[a] * Gear.rate(a) > receipt.items[b] * Gear.rate(b))
		var sold := GridContainer.new()
		sold.columns = 3
		sold.add_theme_constant_override("h_separation", 26)
		_column.add_child(sold)
		for item: String in items.slice(0, 9):
			_sold(sold, item, receipt.items[item])
		if items.size() > 9:
			_column.add_child(UiTheme.label("and %d more" % (items.size() - 9), 14, UiTheme.MUTED))
		_row("Sold for", "+" + UiTheme.money(receipt.earnings), UiTheme.ACCENT)
	elif message:
		_column.add_child(UiTheme.label(message, 17, UiTheme.ACCENT))
	else:
		_column.add_child(UiTheme.label("Bring back what you dig up and sell it here.", 15, UiTheme.MUTED))
	_column.add_child(HSeparator.new())

	_offers = GridContainer.new()
	_offers.columns = 2
	_offers.add_theme_constant_override("h_separation", 10)
	_offers.add_theme_constant_override("v_separation", 10)
	_column.add_child(_offers)
	var shovel := progress.next_shovel()
	var better := ""
	if shovel:
		better = "%d%% wider, %d%% faster" % [roundi((shovel.radius / progress.shovel().radius - 1.0) * 100.0),
			roundi((progress.shovel().seconds / shovel.seconds - 1.0) * 100.0)]
	_offer("1", "Digging tool, level %d of %d" % [progress.shovel_level + 1, Gear.SHOVELS.size()], progress.shovel(), shovel, better, buy_shovel)
	var pack := progress.next_pack()
	_offer("2", "Backpack, level %d of %d" % [progress.pack_level + 1, Gear.PACKS.size()], progress.pack(), pack,
		"Holds %d, up from %d" % [pack.get("capacity", 0), progress.pack().capacity], buy_pack)
	var hoist := progress.next_hoist()
	var does := ""
	if hoist.get("belt", false):
		does = "Sells things as you dig them"
	elif hoist.get("auto", false):
		does = "Sends full loads up by itself"
	elif hoist:
		does = "Press %s to sell from anywhere" % settings.key_name("hoist")
	_offer("3", "Hoist, level %d of %d" % [progress.hoist_level, Gear.HOISTS.size() - 1], progress.hoist(), hoist, does, buy_hoist)
	var suit := progress.next_suit()
	var safe := ""
	if suit:
		safe = "Safe to %d °C (%s)" % [suit.limit, Hud.distance(Geology.depth_of_temperature(suit.limit), true)]
	_offer("4", "Clothing, level %d of %d" % [progress.suit_level + 1, Gear.SUITS.size()], progress.suit(), suit, safe, buy_suit)
	_column.add_child(UiTheme.highlight(UiTheme.button("Back to digging  (%s)" % settings.key_name("interact"), close)))


## One upgrade: its key, what it is, what it does, and the price on the right.
func _offer(key: String, kind: String, current: Dictionary, next: Dictionary, detail: String, action: Callable) -> void:
	var short: int = next.get("price", 0) - progress.cash
	var button := UiTheme.button("", action)
	button.custom_minimum_size = Vector2(427, 100)
	button.disabled = next.is_empty() or short > 0
	_offers.add_child(button)
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 14)
	row.add_theme_constant_override("separation", 16)
	button.add_child(row)

	var icon := Icons.rect(next.get("name", current.name), 58)
	icon.modulate.a = 0.55 if short > 0 else 1.0
	row.add_child(icon)
	var words := VBoxContainer.new()
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", -2)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_child(UiTheme.label(kind, 13, UiTheme.MUTED))
	words.add_child(UiTheme.label(next.get("name", current.name), 19))
	var what := UiTheme.label(detail if next else "Fully upgraded", 14, UiTheme.MUTED)
	what.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.add_child(what)
	var price := VBoxContainer.new()
	price.alignment = BoxContainer.ALIGNMENT_CENTER
	if next:
		price.add_child(UiTheme.label(UiTheme.money(next.price), 22, UiTheme.MUTED if short > 0 else UiTheme.ACCENT))
		price.add_child(UiTheme.label("Need %s more" % UiTheme.money(short) if short > 0 else "Press %s" % key, 13,
			UiTheme.WARNING if short > 0 else UiTheme.TEXT))
	for label: Label in price.get_children():
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(words)
	row.add_child(price)
	for node: Control in [row, words, price]:
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _sold(grid: GridContainer, item: String, units: float) -> void:
	var row := HBoxContainer.new()
	row.custom_minimum_size.x = 270
	row.add_child(Icons.rect(item, 26))
	var what := UiTheme.label("%s  %.1f" % [item, units], 15)
	what.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(what)
	row.add_child(UiTheme.label("$%.2f" % (units * Gear.rate(item)), 15))
	grid.add_child(row)


func _row(left: String, right: String, color := UiTheme.TEXT) -> void:
	var row := HBoxContainer.new()
	var name_label := UiTheme.label(left)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_label)
	row.add_child(UiTheme.label(right, 17, color))
	_column.add_child(row)
