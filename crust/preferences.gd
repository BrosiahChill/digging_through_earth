extends RefCounted

# Graphics scale is the render target. UI scale changes only the overlay.
const PATH = "user://settings.cfg"
const RESOLUTIONS = [Vector2i(640,360), Vector2i(960,540), Vector2i(1280,720),
	Vector2i(1600,900), Vector2i(1920,1080), Vector2i(2560,1440), Vector2i(3200,1800), Vector2i(3840,2160)]
const SCALES = [75,85,90,100,110,115,125]
const LIMITS = [0,30,60,90,120,144,165,240]
const PARTICLES = [0,40,100]
const TABS = ["Audio","Display","Graphics","Gameplay","Controls"]
const ROWS = [
	["master","ambience","mining","footsteps","trading","interface_volume","muted","mute_unfocused"],
	["fullscreen","resolution","ui_scale","vsync","fps_cap","fps_counter"],
	["preset","brightness","particles","parallax","glow","sparkle"],
	["highlight","grid","hints","hold","step_up","smooth"],
	["left","right","jump","backpack","trade","recall","torch","lamp"]
]
const DEFAULTS = {
	"master":100,"ambience":100,"mining":100,"footsteps":100,"trading":100,"interface_volume":100,
	"muted":false,"mute_unfocused":true,
	"fullscreen":false,"resolution":2,"ui_scale":3,"vsync":true,"fps_cap":0,"fps_counter":false,
	"brightness":100,"particles":2,"parallax":true,"glow":true,"sparkle":true,
	"highlight":true,"grid":false,"hints":true,"hold":true,"step_up":true,"smooth":true,
	"left":KEY_A,"right":KEY_D,"jump":KEY_SPACE,"backpack":KEY_B,"trade":KEY_E,"recall":KEY_R,"torch":KEY_Q,"lamp":KEY_F
}
const PROFILES = [
	{"particles":0,"parallax":false,"glow":false,"sparkle":false},
	{"particles":1,"parallax":true,"glow":false,"sparkle":true},
	{"particles":2,"parallax":true,"glow":true,"sparkle":true}
]
const RESERVED = [KEY_ESCAPE,KEY_H,KEY_G,KEY_V,KEY_F11,KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN,KEY_ENTER,KEY_TAB,
	KEY_KP_ENTER,KEY_CTRL,KEY_SHIFT,KEY_ALT,KEY_META,KEY_1,KEY_2,KEY_NONE]
var game
var values = DEFAULTS.duplicate()
var storage := PATH
var changed := false
var save_failed := false
var display_enabled := true

func setup(owner):
	game=owner
	if game.testing:
		storage=""
		display_enabled=false
	# Preserve the old save's audio toggle and block overlays on first launch.
	values.muted=not game.sound.enabled
	values.highlight=game.highlight
	values.grid=game.grid
	read()
	apply()
	update_window()

func read():
	if storage.is_empty() or not FileAccess.file_exists(storage):
		return
	var config=ConfigFile.new()
	if config.load(storage)!=OK:
		return
	for key in DEFAULTS:
		var candidate=config.get_value("settings",key,values[key])
		if typeof(candidate)!=typeof(DEFAULTS[key]):
			continue
		if candidate is bool:
			values[key]=candidate
		elif ROWS[4].has(key):
			if valid_binding(candidate):
				values[key]=candidate
		else:
			values[key]=clampi(candidate,minimum(key),maximum(key))
	var used=[]
	for key in ROWS[4]:
		if values[key] in used:
			for action in ROWS[4]:
				values[action]=DEFAULTS[action]
			break
		used.append(values[key])

func save():
	if not changed or storage.is_empty():
		return
	var config=ConfigFile.new()
	for key in DEFAULTS:
		config.set_value("settings",key,values[key])
	var path=ProjectSettings.globalize_path(storage)
	save_failed=config.save(path+".tmp")!=OK or DirAccess.rename_absolute(path+".tmp",path)!=OK
	changed=save_failed

func valid_binding(code:int) -> bool:
	return (code==KEY_SPACE or (code>=KEY_0 and code<=KEY_9) or (code>=KEY_A and code<=KEY_Z)) and code not in RESERVED

func binding(action:String) -> String:
	return OS.get_keycode_string(values[action])

func slider(key:String) -> bool:
	return (key in ROWS[0] and DEFAULTS[key] is int) or key=="brightness"

func minimum(key:String) -> int:
	return 60 if key=="brightness" else 0

func maximum(key:String) -> int:
	match key:
		"resolution": return RESOLUTIONS.size()-1
		"ui_scale": return SCALES.size()-1
		"fps_cap": return LIMITS.size()-1
		"brightness": return 150
		"particles","preset": return 2
		_: return 100

func profile() -> int:
	for i in PROFILES.size():
		var same=true
		for key in PROFILES[i]:
			if values[key]!=PROFILES[i][key]:
				same=false
		if same:
			return i
	return 3

func option(key:String,at:int) -> String:
	match key:
		"resolution": return "%d x %d" % [RESOLUTIONS[at].x,RESOLUTIONS[at].y]
		"ui_scale": return str(SCALES[at])+"%"
		"fps_cap": return "Unlimited" if at==0 else str(LIMITS[at])+" FPS"
		"preset": return ["Low","Medium","High","Custom"][at]
		"particles": return ["Off","Reduced","Full"][at]
	return ""

func scale_factor() -> float:
	return SCALES[values.ui_scale]*.01

func particle_count(n:int) -> int:
	return roundi(n*PARTICLES[values.particles]*.01)

func change(key:String,v):
	if key=="preset":
		values.merge(PROFILES[v],true)
	elif key in ROWS[4]:
		if not valid_binding(v):
			return
		# Swapping keeps every action reachable when rebinding an occupied key.
		for other in ROWS[4]:
			if values[other]==v:
				values[other]=values[key]
				break
		values[key]=v
	else:
		values[key]=v if v is bool else clampi(v,minimum(key),maximum(key))
	changed=true
	if key in ROWS[0]:
		game.sound.configure(values)
	elif key in ["resolution","fullscreen"]:
		update_window()
	elif key in ["vsync","fps_cap"]:
		apply_display()
	elif key in ["highlight","grid"]:
		game.highlight=values.highlight
		game.grid=values.grid
	elif key=="particles" or key=="preset":
		game.particles.clear()

func reset_tab(tab:int):
	for key in ROWS[tab]:
		if DEFAULTS.has(key):
			values[key]=DEFAULTS[key]
	changed=true
	apply()
	if tab==1:
		update_window()

func apply():
	game.highlight=values.highlight
	game.grid=values.grid
	game.sound.configure(values)
	apply_display()

func apply_display():
	if display_enabled:
		Engine.max_fps=LIMITS[values.fps_cap]
		if DisplayServer.get_name()!="headless":
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if values.vsync else DisplayServer.VSYNC_DISABLED)

func update_window():
	if not display_enabled or DisplayServer.get_name()=="headless":
		return
	var window=game.get_window()
	var size:Vector2i=RESOLUTIONS[values.resolution]
	window.mode=Window.MODE_FULLSCREEN if values.fullscreen else Window.MODE_WINDOWED
	# Render to the selected number of pixels even on a smaller desktop. The
	# camera still sees 640 x 360 world pixels and the OS scales the final image.
	window.content_scale_size=size
	game.scale=Vector2.ONE*(size.x/640.0)
	if not values.fullscreen:
		var usable=DisplayServer.screen_get_usable_rect(window.current_screen)
		var ratio=minf(1.0,minf((usable.size.x-24.0)/size.x,(usable.size.y-60.0)/size.y))
		var fit=(Vector2(size)*ratio).floor()
		window.size=Vector2i(fit).max(Vector2i(640,360))
		window.position=usable.position+(usable.size-window.size)/2
	apply_display()
