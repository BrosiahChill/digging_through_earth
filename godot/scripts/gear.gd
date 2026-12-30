class_name Gear
extends RefCounted
## Every price and upgrade in the game. Change numbers here to rebalance it.
## Based on the original game's tables, scaled up for this version's bigger scoops.

## "strength" is how much of the hard rock (quartzite) each scoop wears away;
## 2 cuts it like anything else.
const SHOVELS := [
	{"name": "Garden spade", "radius": 0.65, "seconds": 0.58, "strength": 0.25, "price": 0},
	{"name": "Steel digging shovel", "radius": 0.75, "seconds": 0.49, "strength": 0.32, "price": 68},
	{"name": "Reinforced shovel", "radius": 0.85, "seconds": 0.405, "strength": 0.4, "price": 205},
	{"name": "Wide scoop shovel", "radius": 0.95, "seconds": 0.34, "strength": 0.5, "price": 505},
	# "power" picks the model and the sound.
	{"name": "Jackhammer", "radius": 1.1, "seconds": 0.24, "strength": 0.8, "price": 6000, "power": "jackhammer"},
	{"name": "Rock drill", "radius": 1.35, "seconds": 0.17, "strength": 1.2, "price": 75000, "power": "drill"},
	{"name": "Boring machine", "radius": 2.3, "seconds": 0.1, "strength": 2.0, "price": 1000000, "power": "borer"},
]
const PACKS := [
	{"name": "Canvas pack", "capacity": 60.0, "price": 0},
	{"name": "Trail pack", "capacity": 105.0, "price": 54},
	{"name": "Frame pack", "capacity": 180.0, "price": 160},
	{"name": "Expedition pack", "capacity": 300.0, "price": 420},
]
## Sells your load without a trip up. "seconds" is how long each load takes to
## get to the top. "auto" sends a full backpack by itself, "belt" never stops.
const HOISTS := [
	{"name": "No hoist", "price": 0},
	{"name": "Bucket hoist", "seconds": 8.0, "price": 1200},
	{"name": "Powered hoist", "seconds": 3.0, "price": 15000, "auto": true},
	{"name": "Conveyor belt", "seconds": 0.0, "price": 150000, "auto": true, "belt": true},
]
## What everything sells for per backpack unit, its colour, and the shape of its
## icon (drawn by tools/make_icons.mjs).
const ITEMS := {
	"Topsoil": [1.0, "6b4529", "pile"], "Humus": [2.0, "3a2a1d", "pile"], "Subsoil": [1.0, "a5643f", "pile"],
	"Clay": [1.2, "b98a68", "pile"], "Sand": [1.2, "dcbf86", "pile"], "Gravel": [1.5, "9b958c", "stones"],
	"Goethite": [3.0, "b0702a", "lump"], "Quartz": [2.5, "e6e8ea", "crystals"], "Orthoclase": [3.0, "e0a48c", "block"],
	"Plagioclase": [3.0, "d5d8d2", "block"], "Muscovite": [5.0, "dccfa8", "sheets"], "Biotite": [4.0, "4a3a32", "sheets"],
	"Hornblende": [5.0, "35493f", "crystals"], "Pyroxene": [8.0, "56663c", "lump"], "Calcite": [3.0, "f1e6c4", "block"],
	"Dolomite": [4.0, "e8c3bb", "block"], "Hematite": [5.0, "8e3b34", "lump"], "Magnetite": [10.0, "4b5058", "octahedron"],
	"Ilmenite": [15.0, "5b5166", "lump"], "Graphite": [40.0, "6b7178", "sheets"], "Coal": [10.0, "2c2d31", "lump"],
	"Pyrite": [8.0, "d9bf62", "cubes"], "Malachite": [45.0, "2fa36b", "nugget"], "Turquoise": [110.0, "45c4bd", "nugget"],
	"Copper": [60.0, "e07f48", "nugget"], "Galena": [50.0, "8d97a5", "cubes"], "Sphalerite": [45.0, "a8662c", "lump"],
	"Fluorite": [40.0, "9a6be0", "cubes"], "Chalcopyrite": [70.0, "c9a03a", "lump"], "Cassiterite": [160.0, "7a5236", "octahedron"],
	"Molybdenite": [200.0, "8fa3bd", "sheets"], "Tourmaline": [120.0, "e0619b", "crystals"], "Topaz": [400.0, "f5b54a", "gem"],
	"Emerald": [1500.0, "2fc977", "gem"], "Garnet": [45.0, "c22f3e", "gem"], "Kyanite": [60.0, "4f8fe0", "crystals"],
	"Ruby": [3500.0, "f0305c", "gem"], "Sapphire": [3000.0, "3a66f0", "gem"], "Gold": [4000.0, "ffc93c", "nugget"],
}
## Clothing. "limit" is the hottest rock, in degrees C, you can stand next to.
const SUITS := [
	{"name": "Work clothes", "limit": 40.0, "price": 0},
	{"name": "Cooling vest", "limit": 75.0, "price": 1500},
	{"name": "Liquid-cooled suit", "limit": 150.0, "price": 7500},
	{"name": "Aluminised suit", "limit": 265.0, "price": 40000},
	{"name": "Volcano suit", "limit": 400.0, "price": 160000},
	{"name": "Ceramic suit", "limit": 500.0, "price": 500000},
	{"name": "Deep crust suit", "limit": 650.0, "price": 1500000},
]
## What a load was worth before the real minerals went in, for older saves.
const OLD_RATES := {
	"Soil": 1.0, "Clay": 1.0, "Stone": 2.0,
	"Sandstone": 2.5, "Shale": 3.0, "Limestone": 3.5, "Granite": 4.0, "Gneiss": 6.0, "Granulite": 8.0,
	"Quartz": 9.0, "Copper": 16.0, "Turquoise": 36.0, "Gold": 85.0,
}


static func rate(item: String) -> float:
	return ITEMS[item][0]


static func color(item: String) -> Color:
	return Color(ITEMS[item][1])


## The first suit that is safe at a temperature.
static func suit_for(degrees: float) -> int:
	for level in SUITS.size():
		if SUITS[level].limit >= degrees:
			return level
	return SUITS.size() - 1
