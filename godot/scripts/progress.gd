class_name Progress
extends RefCounted
## Money and equipment.

signal changed

var cash := 0
var earned := 0
var trips := 0
var shovel_level := 0
var pack_level := 0
var hoist_level := 0
var suit_level := 0
var load_value := 0     # what the load on the hoist sells for
var load_seconds := 0.0  # until it reaches the top
var backpack := Backpack.new()


func _init() -> void:
	backpack.capacity = pack()["capacity"]


func shovel() -> Dictionary:
	return Gear.SHOVELS[shovel_level]


func pack() -> Dictionary:
	return Gear.PACKS[pack_level]


func hoist() -> Dictionary:
	return Gear.HOISTS[hoist_level]


func suit() -> Dictionary:
	return Gear.SUITS[suit_level]


## The upgrade after the current one, or an empty Dictionary at the top level.
func next_shovel() -> Dictionary:
	return Gear.SHOVELS[shovel_level + 1] if shovel_level + 1 < Gear.SHOVELS.size() else {}


func next_pack() -> Dictionary:
	return Gear.PACKS[pack_level + 1] if pack_level + 1 < Gear.PACKS.size() else {}


func next_hoist() -> Dictionary:
	return Gear.HOISTS[hoist_level + 1] if hoist_level + 1 < Gear.HOISTS.size() else {}


func next_suit() -> Dictionary:
	return Gear.SUITS[suit_level + 1] if suit_level + 1 < Gear.SUITS.size() else {}


## Sends the backpack's contents up. The money comes when it arrives.
func send_load() -> bool:
	if hoist_level == 0 or load_value > 0 or backpack.used() <= 0.0:
		return false
	load_value = maxi(1, backpack.value())
	load_seconds = hoist().seconds
	backpack.empty()
	changed.emit()
	return true


## Runs the hoist. Returns the money a load brought in, if one just arrived.
func run_hoist(delta: float) -> int:
	if hoist().get("auto", false) and (backpack.is_full() or hoist().get("belt", false)):
		send_load()
	if load_value <= 0:
		return 0
	load_seconds -= delta
	if load_seconds > 0.0:
		return 0
	var paid := load_value
	load_value = 0
	cash += paid
	earned += paid
	changed.emit()
	return paid


## Sells everything carried. Returns what was sold and for how much.
func sell() -> Dictionary:
	if backpack.used() <= 0.0:
		return {}
	var receipt := {"items": backpack.contents.duplicate(), "earnings": backpack.value()}
	cash += receipt.earnings
	earned += receipt.earnings
	trips += 1
	backpack.empty()
	changed.emit()
	return receipt


func buy_shovel() -> bool:
	if not _pay(next_shovel()):
		return false
	shovel_level += 1
	changed.emit()
	return true


func buy_pack() -> bool:
	if not _pay(next_pack()):
		return false
	pack_level += 1
	backpack.capacity = pack()["capacity"]
	changed.emit()
	return true


func buy_hoist() -> bool:
	if not _pay(next_hoist()):
		return false
	hoist_level += 1
	changed.emit()
	return true


func buy_suit() -> bool:
	if not _pay(next_suit()):
		return false
	suit_level += 1
	changed.emit()
	return true


func to_dict() -> Dictionary:
	return {
		"cash": cash, "earned": earned, "trips": trips, "shovel_level": shovel_level,
		"pack_level": pack_level, "contents": backpack.contents.duplicate(),
		"hoist_level": hoist_level, "suit_level": suit_level, "load_value": load_value, "load_seconds": load_seconds,
	}


func from_dict(data: Dictionary) -> void:
	cash = maxi(0, int(data.get("cash", 0)))
	earned = maxi(cash, int(data.get("earned", 0)))
	trips = maxi(0, int(data.get("trips", 0)))
	shovel_level = clampi(int(data.get("shovel_level", 0)), 0, Gear.SHOVELS.size() - 1)
	pack_level = clampi(int(data.get("pack_level", 0)), 0, Gear.PACKS.size() - 1)
	hoist_level = clampi(int(data.get("hoist_level", 0)), 0, Gear.HOISTS.size() - 1)
	suit_level = clampi(int(data.get("suit_level", 0)), 0, Gear.SUITS.size() - 1)
	load_value = maxi(0, int(data.get("load_value", 0)))
	load_seconds = float(data.get("load_seconds", 0.0))
	backpack.capacity = pack()["capacity"]
	backpack.contents.clear()
	var saved: Dictionary = data.get("contents", {})
	if data.has("suit_level"):
		for key: String in Gear.ITEMS:
			if saved.has(key):
				backpack.contents[key] = maxf(0.0, float(saved[key]))
	else:
		# From before the real minerals: sell the old load for what it was worth.
		var worth := 0.0
		for key: String in Gear.OLD_RATES:
			worth += maxf(0.0, float(saved.get(key, 0.0))) * Gear.OLD_RATES[key]
		cash += roundi(worth)
		earned += roundi(worth)
	backpack.changed.emit()
	changed.emit()


func _pay(item: Dictionary) -> bool:
	if item.is_empty() or cash < item["price"]:
		return false
	cash -= item["price"]
	return true
