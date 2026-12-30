class_name Geology
extends RefCounted
## What lies under the yard, at real scale: a typical stretch of continental
## crust, 35 km thick, with every layer a continent can have stacked in order.
##
## "body" is what the ground itself is made of, in percent by volume, from
## typical published rock compositions. "ores" are the crystals you can see in
## the walls. Each ore is in the rock it really forms in, but there is far more
## of it than in average rock: at the real average of a few parts per billion
## you would never see any gold.

const CRUST_DEPTH := 35000.0  # metres down to the mantle

## "top" is the depth in metres where the layer starts.
## "color" and "look" are also read by tools/make_icons.mjs.
const LAYERS := [
	{"name": "Topsoil", "top": 0.0, "color": "5a3c27", "look": "soil",
		"body": {"Topsoil": 95.0, "Humus": 5.0}, "ores": {}},
	{"name": "Subsoil", "top": 0.25, "color": "935a3c", "look": "soil",
		"body": {"Subsoil": 96.0, "Goethite": 4.0}, "ores": {}},
	{"name": "Clay", "top": 1.0, "color": "8e7158", "look": "soil",
		"body": {"Clay": 70.0, "Sand": 25.0, "Goethite": 5.0}, "ores": {}},
	{"name": "Sand and gravel", "top": 3.0, "color": "b09570", "look": "pebbles",
		"body": {"Sand": 55.0, "Gravel": 44.0}, "ores": {"Gold": 0.02, "Magnetite": 1.0}},
	{"name": "Weathered rock", "top": 5.0, "color": "81756e", "look": "pebbles",
		"body": {"Clay": 36.0, "Quartz": 32.0, "Orthoclase": 15.0, "Muscovite": 8.0, "Goethite": 7.0},
		"ores": {"Turquoise": 0.4, "Copper": 0.5, "Malachite": 1.0}},
	{"name": "Sandstone", "top": 60.0, "color": "a28465", "look": "grains",
		"body": {"Quartz": 75.0, "Orthoclase": 8.0, "Calcite": 6.0, "Clay": 5.0, "Plagioclase": 4.0},
		"ores": {"Copper": 0.2, "Hematite": 1.8}},
	{"name": "Shale", "top": 600.0, "color": "595b61", "look": "laminated",
		"body": {"Clay": 59.0, "Quartz": 20.0, "Plagioclase": 8.0, "Calcite": 7.0, "Hematite": 3.0},
		"ores": {"Pyrite": 1.2, "Coal": 1.8}},
	{"name": "Limestone", "top": 1300.0, "color": "a6a093", "look": "fossils",
		"body": {"Calcite": 86.0, "Dolomite": 7.0, "Clay": 3.0, "Quartz": 2.5},
		"ores": {"Galena": 0.4, "Fluorite": 0.5, "Sphalerite": 0.6}},
	{"name": "Granite", "top": 2200.0, "color": "95847e", "look": "speckled",
		"body": {"Orthoclase": 35.0, "Quartz": 28.0, "Plagioclase": 28.0, "Biotite": 5.0, "Muscovite": 3.0},
		"ores": {"Gold": 0.02, "Emerald": 0.03, "Topaz": 0.08, "Cassiterite": 0.15, "Tourmaline": 0.4}},
	{"name": "Granodiorite", "top": 6000.0, "color": "85827f", "look": "speckled",
		"body": {"Plagioclase": 46.0, "Quartz": 23.0, "Orthoclase": 15.0, "Biotite": 8.0, "Hornblende": 7.0},
		"ores": {"Gold": 0.04, "Molybdenite": 0.2, "Chalcopyrite": 0.7}},
	{"name": "Gneiss", "top": 12000.0, "color": "6c6c71", "look": "banded",
		"body": {"Plagioclase": 36.0, "Quartz": 28.0, "Orthoclase": 17.0, "Biotite": 13.0, "Muscovite": 2.0},
		"ores": {"Gold": 0.03, "Kyanite": 1.0, "Garnet": 2.8}},
	{"name": "Amphibolite", "top": 17000.0, "color": "464e4b", "look": "banded",
		"body": {"Hornblende": 56.0, "Plagioclase": 34.0, "Quartz": 4.0, "Biotite": 2.0},
		"ores": {"Ruby": 0.05, "Magnetite": 0.8, "Garnet": 3.0}},
	{"name": "Granulite", "top": 22000.0, "color": "615250", "look": "speckled",
		"body": {"Plagioclase": 43.0, "Pyroxene": 20.0, "Quartz": 18.0, "Orthoclase": 14.0},
		"ores": {"Sapphire": 0.08, "Graphite": 0.5, "Garnet": 4.0}},
	{"name": "Mafic granulite", "top": 28000.0, "color": "4a4044", "look": "speckled",
		"body": {"Plagioclase": 44.0, "Pyroxene": 36.0, "Garnet": 6.0, "Hornblende": 5.0, "Magnetite": 1.0},
		"ores": {"Sapphire": 0.1, "Ilmenite": 2.0, "Garnet": 5.0}},
]
## The first layer whose colour the shader takes from here. It draws the ones above itself.
const FIRST_DEEP := 5
const ORE_SHARE := 0.2  # how much of a pocket is ore; the rest is the rock around it

## Share of the ground where the noise is stronger than a value (measured).
const NOISE_SHARES := [0.0003, 0.0006, 0.001, 0.002, 0.005, 0.01, 0.02, 0.05, 0.1, 0.15, 0.2, 0.3, 0.4]
const NOISE_VALUES := [0.957, 0.944, 0.931, 0.9025, 0.856, 0.8005, 0.7243, 0.6176, 0.5177, 0.441, 0.3717, 0.2404, 0.118]

static var ore_names := PackedStringArray()
static var _pockets := []  # layer -> [ore index, offset into the noise field, how strong it must be]


## Works out the ore pockets. Call once before anything else, on the main thread.
static func prepare() -> void:
	if not _pockets.is_empty():
		return
	for layer: Dictionary in LAYERS:
		var pockets := []
		# Rarest first, so a common mineral never hides a rare one.
		var ores: Array = layer.ores.keys()
		ores.sort_custom(func(a: String, b: String) -> bool: return layer.ores[a] < layer.ores[b])
		for ore: String in ores:
			if not ore in ore_names:
				ore_names.append(ore)
			var index := ore_names.find(ore)
			pockets.append([index, index * 100.0, _noise_above(layer.ores[ore] / 100.0 / ORE_SHARE)])
		_pockets.append(pockets)


static func _noise_above(share: float) -> float:
	for i in range(1, NOISE_SHARES.size()):
		if share <= NOISE_SHARES[i]:
			var t := inverse_lerp(log(NOISE_SHARES[i - 1]), log(NOISE_SHARES[i]), log(share))
			return lerpf(NOISE_VALUES[i - 1], NOISE_VALUES[i], maxf(t, 0.0))
	return NOISE_VALUES[-1]


static func layer_index(depth: float) -> int:
	for i in range(LAYERS.size() - 1, 0, -1):
		if depth >= LAYERS[i].top:
			return i
	return 0


static func layer_at(depth: float) -> String:
	return LAYERS[layer_index(depth)].name


static func bottom_of(layer: int) -> float:
	return LAYERS[layer + 1].top if layer + 1 < LAYERS.size() else CRUST_DEPTH


## Index into ore_names, or -1 for plain ground.
static func vein_at(noise: FastNoiseLite, layer: int, x: float, y: float, z: float) -> int:
	for pocket: Array in _pockets[layer]:
		if noise.get_noise_3d(x + pocket[1], y, z) > pocket[2]:
			return pocket[0]
	return -1


## Adds a volume of a layer's plain ground to "into", split into what it is made of.
static func split(layer: int, volume: float, into: Dictionary) -> void:
	var body: Dictionary = LAYERS[layer].body
	var total := 0.0
	for share: float in body.values():
		total += share
	for item: String in body:
		into[item] = into.get(item, 0.0) + volume * body[item] / total


## Everything in a layer and how much of it there is, in percent, most first.
static func makeup(layer: int) -> Array:
	var body: Dictionary = LAYERS[layer].body
	var ores: Dictionary = LAYERS[layer].ores
	var parts := {}
	var left := 100.0
	for item: String in ores:
		left -= ores[item]
	split(layer, left, parts)
	for item: String in ores:
		parts[item] = parts.get(item, 0.0) + ores[item]
	var list := []
	for item: String in parts:
		list.append([item, parts[item]])
	list.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1])
	return list


## Rock temperature. It warms by about 25 degrees a kilometre near the surface
## and slower below, reaching roughly 600 at the bottom of the crust.
static func temperature(depth: float) -> float:
	return 15.0 + 0.025 * minf(depth, 10000.0) + 0.014 * maxf(depth - 10000.0, 0.0)


## The depth where the rock reaches a temperature.
static func depth_of_temperature(degrees: float) -> float:
	var depth := (degrees - 15.0) / 0.025
	if depth > 10000.0:
		depth = 10000.0 + (degrees - 265.0) / 0.014
	return clampf(depth, 0.0, CRUST_DEPTH)
