extends Node3D
## Connects the pieces: workbench, menus, sound and saving.

const BENCH_REACH := 2.2
const AUTOSAVE_SECONDS := 15.0
const HEAT_SECONDS := 30.0  # how long you last just past your clothing's limit

## Tests change these before adding the scene, so they never touch a real save.
## Static, so they also survive "Start over" reloading the scene.
static var save_path := SaveFile.default_path()
static var settings_path := SaveFile.default_settings_path()
static var pause_on_blur := true
## Off after the first start, so "Start over" goes straight back to digging.
static var start_in_menu := true

var progress := Progress.new()
var settings: GameSettings

var heat := 0.0  # 0 is comfortable; at 1 you have to come up

var _unsaved := false
var _since_save := 0.0
var _restarting := false
var _last_find := 0
var _last_clang := 0

@onready var terrain: Terrain = $Terrain
@onready var grass: Grass = $Grass
@onready var player: Player = $Player
@onready var bench: Node3D = $Bench
@onready var hud: Hud = $HUD
@onready var audio: GameAudio = $Audio
@onready var shop: Shop = $Shop
@onready var pause_menu: PauseMenu = $PauseMenu
@onready var settings_menu: SettingsMenu = $SettingsMenu
@onready var graphics: Graphics = $Graphics
@onready var mouse: MouseLook = $MouseLook


func _ready() -> void:
	settings = GameSettings.new(settings_path)
	player.terrain = terrain
	player.grass = grass
	player.progress = progress
	shop.progress = progress
	shop.settings = settings
	settings_menu.settings = settings
	_load()
	hud.setup(player, progress, settings)
	_apply_settings("")
	settings.changed.connect(_apply_settings)
	mouse.moved.connect(player.look_by)
	player.show_shovel()
	player.dug.connect(_on_dug)
	player.blocked.connect(func() -> void:
		if player.depth() > Geology.CRUST_DEPTH - 5.0:
			hud.notice("This is the mantle. You dug through the whole crust!", UiTheme.ACCENT)
		else:
			hud.notice("Can't dig here"))
	player.struck.connect(_on_struck)
	terrain.recentred.connect(_on_recentred)
	progress.changed.connect(player.show_shovel)
	shop.closed.connect(_play)
	shop.bought.connect(func() -> void:
		audio.play("purchase")
		save_game())
	pause_menu.resumed.connect(_play)
	pause_menu.quit_requested.connect(func() -> void:
		save_game()
		get_tree().quit())
	pause_menu.settings_requested.connect(func() -> void:
		pause_menu.hide()
		settings_menu.open())
	settings_menu.closed.connect(func() -> void: pause_menu.open())
	pause_menu.restart_confirmed.connect(_start_over)
	# Windows can open the game behind another window, where the mouse can't be
	# locked. Clicking Play puts it in front first.
	if start_in_menu:
		start_in_menu = false
		_show_mouse()
		pause_menu.open(true)
	else:
		_play()


func _process(delta: float) -> void:
	if player.controls_enabled and pause_on_blur and not get_window().has_focus():
		open_pause()
	# Points the way back, even through the ground.
	$Bench/Sign.visible = progress.backpack.is_full() and progress.hoist_level == 0 and not near_bench()
	_update_circle()
	_update_daylight()
	var paid := progress.run_hoist(delta)
	if paid > 0:
		_unsaved = true
		if not progress.hoist().get("belt", false):
			audio.play("sell")
			hud.notice("Hoist sold your load for %s" % UiTheme.money(paid), UiTheme.ACCENT)
	_update_heat(delta)
	hud.refresh(delta, near_bench(), terrain.is_generated, heat)
	audio.update(delta, player.depth(), player.walk_amount)
	audio.run_engine(delta, progress.shovel().get("power", ""), player.working)
	_since_save += delta
	if _unsaved and _since_save > AUTOSAVE_SECONDS:
		save_game()


## Rock that is hotter than your clothing can take wears you down: slowly just
## past the limit, in seconds far beyond it. Then you are pulled up to the yard.
func _update_heat(delta: float) -> void:
	if not player.controls_enabled:
		return
	if not player.too_hot():
		heat = maxf(0.0, heat - delta * 0.25)
		return
	var limit: float = progress.suit().limit
	heat += delta * (1.0 / HEAT_SECONDS + (Geology.temperature(player.depth()) / limit - 1.0) * 0.5)
	if heat >= 1.0:
		heat = 0.0
		player.travel()
		audio.play("full")
		hud.notice("You overheated and were pulled up. Better clothing lets you go deeper", UiTheme.WARNING, "", 6.0)
		save_game()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and is_node_ready():
		save_game()
		settings.save()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN and is_node_ready():
		audio.in_background = false
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready() and pause_on_blur:
		audio.in_background = true
		if player.controls_enabled:
			open_pause()


func _unhandled_input(event: InputEvent) -> void:
	if not player.controls_enabled:
		return
	if event.is_action_pressed("ui_cancel"):
		open_pause()
	elif event.is_action_pressed("interact") and near_bench():
		use_bench()
	elif event.is_action_pressed("hoist"):
		use_hoist()


func near_bench() -> bool:
	return player.global_position.distance_to(bench.global_position) < BENCH_REACH


## Sends the load up from wherever you are.
func use_hoist() -> void:
	if progress.hoist_level == 0:
		hud.notice("You can buy a hoist at the workbench")
	elif progress.load_value > 0:
		hud.notice("The hoist is still on its way")
	elif progress.send_load():
		audio.play("full")
		save_game()
	else:
		hud.notice("Nothing to send")


## Sells whatever is in the backpack, then opens the upgrade screen.
func use_bench() -> void:
	var receipt := progress.sell()
	if receipt:
		audio.play("sell")
		save_game()
	_show_mouse()
	shop.open(receipt)


func open_pause() -> void:
	_show_mouse()
	pause_menu.open()
	if _unsaved:
		save_game()


func save_game() -> bool:
	if _restarting or not terrain.is_generated:
		return false
	_since_save = 0.0
	_unsaved = false
	return SaveFile.write(save_path, {
		"progress": progress.to_dict(),
		"slabs": terrain.to_save(),
		"depth": terrain.depth_of(player.global_position.y),
		"position": player.global_position,
		"dig_spot": player.dig_spot,
		"cool_spot": player.cool_spot,
		"yaw": player.rotation.y,
		"pitch": player.camera.rotation.x,
		"headlamp": player.headlamp.visible,
	})


func _load() -> void:
	var data := SaveFile.read(save_path)
	# Saves from before the settings screen kept the sound switch themselves.
	if not settings.existed and data.get("sound") == false:
		settings.change("sound_on", false)
	if data.is_empty():
		return
	var restored := false
	if data.version == 1:
		# Keep the original in case the converted yard is ever in doubt.
		DirAccess.copy_absolute(save_path, save_path + ".14m-yard")
		restored = terrain.restore_old(data.get("ground", PackedByteArray()))
		data["depth"] = -data.get("position", Vector3.ZERO).y
	else:
		restored = terrain.restore(data.get("slabs", {}))
	if not restored:
		SaveFile.set_aside(save_path, ".damaged")
		return
	grass.trim_all(terrain)
	progress.from_dict(data.get("progress", {}))
	var at: Vector3 = data.get("position", player.global_position)
	player.dig_spot = data.get("dig_spot", {})
	player.cool_spot = data.get("cool_spot", {})
	# Saves from before clothing mattered get what their deepest hole needs.
	if not data.get("progress", {}).has("suit_level"):
		var deepest := maxf(data.get("depth", 0.0), player.dig_spot.get("depth", 0.0))
		progress.suit_level = Gear.suit_for(Geology.temperature(deepest))
	player.go_to(data.get("depth", 0.0), at.x, at.z)
	player.rotation.y = data.get("yaw", 0.0)
	player.camera.rotation.x = data.get("pitch", 0.0)
	player.headlamp.visible = data.get("headlamp", false)


func _apply_settings(_key: String) -> void:
	graphics.apply(settings)
	audio.apply(settings)
	player.apply(settings)
	mouse.apply(settings)
	hud.apply(settings)


## The yard stays at the top while the scene is re-centred on the player.
func _on_recentred() -> void:
	for node: Node3D in [$Yard, $Grass, bench]:
		node.position.y = -terrain.base * Terrain.SLAB_METRES


func _update_circle() -> void:
	var on: bool = player.in_reach and player.controls_enabled and not progress.backpack.is_full() and settings.value("show_circle")
	terrain.show_circle(player.bite, progress.shovel().radius if on else 0.0)


## Daylight doesn't reach far down, and the yard is out of sight from there.
func _update_daylight() -> void:
	var depth := player.depth()
	var sky := 1.0 - smoothstep(26.0, 42.0, depth)
	var environment: Environment = (%Environment as WorldEnvironment).environment
	environment.background_energy_multiplier = sky
	environment.fog_light_energy = sky
	(%Sun as DirectionalLight3D).light_energy = 1.0 - smoothstep(20.0, 32.0, depth)
	$Yard.visible = sky > 0.0
	terrain.show_lawn(sky > 0.0)
	grass.set_daylight(sky > 0.0)


func _on_dug(removed: Dictionary) -> void:
	_unsaved = true
	if not progress.shovel().has("power"):
		audio.play("dig")
	var best := ""
	for ore: String in Geology.ore_names:
		# Ordinary ground can hold a little of an ore too; only pockets count.
		if Geology.LAYERS[Geology.layer_index(player.depth())].body.has(ore):
			continue
		if removed.get(ore, 0.0) * Backpack.UNITS_PER_M3 >= 0.05 and (best.is_empty() or Gear.rate(ore) > Gear.rate(best)):
			best = ore
	if best:
		if Time.get_ticks_msec() - _last_find > 350:
			_last_find = Time.get_ticks_msec()
			audio.play("stone")
		hud.notice("%s  +%.1f" % [best, removed[best] * Backpack.UNITS_PER_M3], Gear.color(best).lightened(0.25), best)
	if progress.backpack.is_full():
		audio.play("full")


func _on_struck(obstacle: int) -> void:
	_unsaved = true
	if Time.get_ticks_msec() - _last_clang > 300:
		_last_clang = Time.get_ticks_msec()
		audio.play("stone")
	if obstacle >= Obstacles.SOLID:
		hud.notice("Dolerite can't be cut. Follow the brighter cracks to the gap", UiTheme.WARNING, "Dolerite", 3.0)
	elif progress.shovel().strength < 1.0:
		hud.notice("Quartzite. Hard rock, keep at it", UiTheme.TEXT, "Quartzite")


func _start_over() -> void:
	# Keep the last yard as a backup in case this was a mistake.
	save_game()
	_restarting = true
	SaveFile.set_aside(save_path, ".previous")
	get_tree().reload_current_scene()


func _show_mouse() -> void:
	player.controls_enabled = false
	hud.hide()
	mouse.stop()


func _play() -> void:
	hud.show()
	player.controls_enabled = true
	if DisplayServer.get_name() != "headless":
		mouse.start()
