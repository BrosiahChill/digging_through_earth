extends RefCounted

# All world coordinates are metres. Y increases downwards from the camp datum.
const BOTTOM := 35000
const TOPS := [0, 8, 75, 650, 3000, 8000, 16000, 27500]
const STRATA := ["Topsoil","Sandstone","Shale","Limestone","Granite","Schist","Gneiss","Granulite"]
const LOOT := ["Spoil","Copper","Silver","Gold","Beryl","Amethyst","Ruby","Sapphire"]
const VALUES := [1,7,14,28,52,95,165,285]
const PICKS := ["Field pick","Steel pick","Alloy pick","Carbide pick","Diamond tip","Impact pick","Sonic cutter","Core cutter"]
const RATES := [4.6,5.5,6.1,6.8,8.0,9.5,11.5,14.0]
const STRENGTH := [1,2,4,8,16,32,64,128]
const HARDNESS := [2,3,5,8,14,24,48,80]
const PACKS := [24,60,160,420,950,1900,3400,5400]
const PICKS_COST := [0,38,145,740,2650,12500,44000,130000]
const PACK_COST := [0,26,105,460,2200,9000,31000,96000]
const GATES := [0,0,24,110,420,1750,5500,14000]
const FOUNDATION := -3
const MANTLE := -2
const AIR := -1
const SIZE := 24
var edits := {}
var damage := {}
var lights := {}
var caves := FastNoiseLite.new()
var seams := FastNoiseLite.new()
var seed_value := 107

func _init(world_seed = 107):
	seed_value = world_seed
	caves.seed = seed_value
	caves.frequency = 0.044
	caves.fractal_octaves = 2
	seams.seed = seed_value + 46
	seams.frequency = 0.168
	seams.fractal_octaves = 2

static func level(y: int) -> int:
	return maxi(0,TOPS.bsearch(y,false)-1)

static func ground(x:int) -> int:
	if absi(x)<10:
		return 0
	var t := float(absi(x)-9)
	return roundi((sin(t*0.23)*1.7+sin(t*0.075)*4.0+sin(t*0.011)*12.0) * (-1 if x>0 else 1))

static func camp(x:int) -> bool:
	return x>=-10 and x<=-4

func natural(p:Vector2i) -> int:
	if p.y>=BOTTOM:
		return MANTLE
	if p.y < ground(p.x):
		return AIR
	if p.y==0 and camp(p.x):
		return FOUNDATION
	if p.y>=BOTTOM-1:
		return 0
	if absi(p.x)<12 and p.y<8:
		if (p.x==1 and p.y in [0,1]) or (p.x==0 and p.y==2) or (p.x==2 and p.y==1) or (p.x==-3 and p.y==1):
			return 1
		if (p.x==4 or p.x==5) and p.y==4:
			return 2
		if (p.x==6 and p.y==4) or (p.x==7 and p.y==3):
			return 3
		if Vector2((p.x-5.5)*0.6,p.y-3.0).length()<1.28:
			return AIR
		if Vector2((p.x+6.5)*0.55,p.y-4.7).length()<1.54:
			return AIR
		if p.y==6 and p.x in [-7,-6,-5]:
			return 2
		if p.x in [-1,0,1] and p.y<7:
			return 0
	if p.y>=8 and p.y-ground(p.x)>4 and caves.get_noise_2d(p.x*0.92,p.y*1.85)>0.46:
		return AIR
	var a := seams.get_noise_2d(p.x,p.y*1.26)
	if a>0.44 or a< -0.59:
		var tier := level(p.y)
		var nugget := int(absf(a)*10)>6
		return clampi(tier+int(nugget)+int(a<0),1,7)
	return 0

func cell(p:Vector2i) -> int:
	if edits.has(p):
		return edits[p]
	return natural(p)

func clear_at(p:Vector2i):
	damage.erase(p)
	edits[p]=AIR

func durability(p:Vector2i) -> int:
	var material := cell(p)
	if material<0:
		return 0
	var base:int=HARDNESS[level(p.y)]
	return base+ceili(base*.5) if material>0 else base

func hits(p:Vector2i,tool:int) -> int:
	return ceili(float(durability(p)-damage.get(p,0))/STRENGTH[tool])

func strike(p:Vector2i,tool:int) -> bool:
	var hp := durability(p)
	if hp<=0:
		return false
	damage[p]=damage.get(p,0)+STRENGTH[tool]
	if damage[p]<hp:
		return false
	clear_at(p)
	return true

func can_stand(feet:Vector2) -> bool:
	for x in range(floori(feet.x-.33),floori(feet.x+.33)+1):
		for y in range(floori(feet.y-1.72),ceili(feet.y)):
			if cell(Vector2i(x,y))!=AIR:
				return false
	return true

func exposed(p:Vector2i) -> bool:
	for v in [Vector2i.UP,Vector2i.RIGHT,Vector2i.LEFT,Vector2i.DOWN]:
		if cell(p+v)==AIR:
			return true
	return false
