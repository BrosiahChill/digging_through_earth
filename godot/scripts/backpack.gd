class_name Backpack
extends RefCounted
## What the player is carrying. One unit is 100 litres of ground.

signal changed

const UNITS_PER_M3 := 10.0

var capacity := 60.0
var contents := {}  # material name -> units


func used() -> float:
	var total := 0.0
	for units: float in contents.values():
		total += units
	return total


## What everything inside sells for.
func value() -> int:
	var total := 0.0
	for key: String in contents:
		total += contents[key] * Gear.rate(key)
	return roundi(total)


func is_full() -> bool:
	return used() >= capacity - 0.01


## Adds dug volumes (name -> m3). The last scoop only adds what still fits,
## unless a conveyor is carrying it away.
func add(volumes: Dictionary, limited := true) -> void:
	var incoming := 0.0
	for v: float in volumes.values():
		incoming += v * UNITS_PER_M3
	if incoming <= 0.0:
		return
	var fit := minf(1.0, (capacity - used()) / incoming) if limited else 1.0
	for key: String in volumes:
		contents[key] = contents.get(key, 0.0) + volumes[key] * UNITS_PER_M3 * fit
	changed.emit()


func empty() -> void:
	contents.clear()
	changed.emit()
