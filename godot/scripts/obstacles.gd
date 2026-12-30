class_name Obstacles
extends RefCounted
## Rock that stops you digging straight down.
##
## Quartzite comes in lumps and has to be worn away, faster with better tools.
## Dolerite lies in sheets right across the site and can't be cut at all. Each
## sheet has one gap, never below the one before, and its cracks glow brighter
## towards it.

const HARD := 64      # material numbers below this are ores
const SOLID := 128    # plus 0 to 100 for how close the gap is
const FIRST := 12.0   # depth of the first sheet, in metres
const THICK := 2.0
const GAP := 1.75     # radius of the way through
const BEND := 0.4     # sheets are slightly wavy
const APART := 6.0    # least distance sideways between one gap and the next
const GLOW := 14.0    # how far from the gap the cracks start to glow
const HARD_FROM := 6.0
const HARD_NOISE := 0.5  # about a tenth of the ground

static var enabled := true  # tests that measure something else turn this off
static var tops := PackedFloat32Array()
static var gaps := PackedVector2Array()


## Places the sheets, always in the same spots. They get further apart with
## depth, because the tools that get you there are so much faster.
static func prepare() -> void:
	if not tops.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 35000
	var depth := FIRST
	var last := Vector2.ZERO  # you start digging in the middle
	while depth < Geology.CRUST_DEPTH - 30.0:
		var gap := last
		while gap.distance_to(last) < APART:
			gap = Vector2(rng.randf_range(-4.8, 4.8), rng.randf_range(-6.8, 6.8))
		tops.append(depth)
		gaps.append(gap)
		last = gap
		depth += minf(12.0 + depth * 0.05, 600.0) * rng.randf_range(0.85, 1.15)


## The sheet that may be at this depth, or -1.
static func sheet_at(depth: float) -> int:
	if not enabled:
		return -1
	var i := tops.bsearch(depth + BEND, false) - 1
	return i if i >= 0 and depth <= tops[i] + THICK + BEND else -1


## 0 for ordinary ground, HARD, or SOLID and up. "sheet" comes from sheet_at.
static func at(noise: FastNoiseLite, sheet: int, x: float, y: float, z: float) -> int:
	if sheet >= 0:
		var into := -y - tops[sheet] - BEND * sin(x * 0.5 + sheet) * cos(z * 0.4)
		if into >= 0.0 and into <= THICK:
			var away := Vector2(x, z).distance_to(gaps[sheet]) - GAP
			if away > 0.0:
				return SOLID + roundi(100.0 * clampf(1.0 - away / GLOW, 0.0, 1.0))
	if enabled and y < -HARD_FROM and noise.get_noise_3d(x * 0.45 + 5000.0, y * 0.45, z * 0.45) > HARD_NOISE:
		return HARD
	return 0
