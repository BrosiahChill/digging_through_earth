extends SceneTree
## Plays the real game with simulated input and checks the results.
## Options after "--":
##   --part=<name>      run one part: ground, tunnel, starter, backpack, shop, save, sound,
##                      restart, settings, keys, graphics, hints, mouse, crust, fall, convert, power, hoist, minerals, heat or obstacles.
##                      They are independent, so they can run in parallel.
##   --shots=<folder>                save screenshots (leave out --headless)

const PARTS := ["ground", "tunnel", "starter", "backpack", "shop", "save", "sound", "restart", "settings", "keys", "graphics", "hints", "mouse", "crust", "fall", "convert", "power", "hoist", "minerals", "heat", "obstacles"]

var main: Node
var save_path := ""
var player: Player
var terrain: Terrain
var failures := 0
var shots := ""
var part := ""
var start_in_menu := false


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			shots = arg.trim_prefix("--shots=")
		elif arg.begins_with("--part="):
			part = arg.trim_prefix("--part=")
	_run()


func check(ok: bool, what: String) -> void:
	print("PASS  " if ok else "FAIL  ", what)
	if not ok:
		failures += 1


func ticks(n: int) -> void:
	for i in n:
		await physics_frame


func shot(file: String) -> void:
	if shots != "":
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(shots.path_join(file))


## Starts the game with a throwaway save file, never the player's own.
func start_game() -> void:
	main = load("res://main.tscn").instantiate()
	main.save_path = save_path
	main.settings_path = save_path + ".cfg"
	Obstacles.enabled = part == "obstacles"  # they would get in the way of the other measurements
	main.pause_on_blur = false
	main.start_in_menu = start_in_menu
	root.add_child(main)
	await process_frame
	main.mouse.stop()
	player = main.player
	terrain = main.terrain
	if not terrain.is_generated:
		await terrain.generated
	await ticks(30)


func stop_game() -> void:
	main.queue_free()
	await process_frame
	await process_frame


func press(key: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = key
		event.keycode = key
		event.pressed = down
		Input.parse_input_event(event)
		await process_frame


func _run() -> void:
	save_path = OS.get_user_data_dir().path_join("test_%s_%d.save" % [part, OS.get_process_id()])
	for name: String in PARTS:
		if part in ["", name]:
			await start_game()
			await call("test_" + name)
			await stop_game()
			for suffix in ["", ".tmp", ".damaged", ".previous", ".cfg", ".14m-yard"]:
				if FileAccess.file_exists(save_path + suffix):
					DirAccess.remove_absolute(save_path + suffix)
	print("RESULT: ", "all passed" if failures == 0 else "%d failed" % failures)
	quit(mini(failures, 1))


func test_ground() -> void:
	check(player.is_on_floor() and absf(player.global_position.y) < 0.1, "player stands on the ground")
	check_winding()
	# The outer rim and the bottom layers must survive any amount of digging.
	for i in 10:
		terrain.dig(Vector3(-7, -5, 0), 0.9)
		terrain.dig(Vector3(-4, -0.3, -5), 0.9)
	check(terrain.is_solid(Vector3(-7.5, -5, 0)), "side walls can't be dug through")
	check(terrain.is_solid(Vector3(-4, -0.5, -5)), "ground under the shed can't be dug from the top")


func test_tunnel() -> void:
	await shot("1_surface.png")
	main.progress.shovel_level = 3
	player.show_shovel()
	await dig_tunnel()
	player.look(0.0, -player.camera.rotation.x - 0.1)
	await shot("2_tunnel_face.png")


func test_starter() -> void:
	# A small, slow spade needs a slower walk.
	await dig_tunnel(5, 30)


## Edge forward in short steps while digging downhill, sweeping the view like a person would.
func dig_tunnel(steps := 14, seconds := 18) -> void:
	main.progress.backpack.capacity = 1000000.0
	player.headlamp.visible = true
	Input.action_press("dig")
	for i in 60 * seconds:
		if i % 60 < steps and player.global_position.z > -5.0:
			Input.action_press("move_forward")
		else:
			Input.action_release("move_forward")
		player.look(0.0, -0.7 + 0.65 * sin(i * 0.12) - player.camera.rotation.x)
		await physics_frame
	Input.action_release("move_forward")
	Input.action_release("dig")
	await ticks(30)
	var pos := player.global_position
	print(main.progress.shovel().name, " ended at ", pos, "  worth $", main.progress.backpack.value(), "  ", main.progress.backpack.contents)
	check(pos.y < -2.5, "player tunnelled down by walking and digging")
	var roof := false
	for i in range(8, 60):
		roof = roof or terrain.is_solid(pos + Vector3.UP * i * 0.25)
	check(roof, "there is solid ground overhead (a real tunnel)")
	check(player.is_on_floor(), "player stands on the tunnel floor")


func fill_backpack() -> void:
	player.look(0.0, -1.0 - player.camera.rotation.x)
	Input.action_press("dig")
	for i in 60 * 14:
		if main.progress.backpack.is_full():
			break
		player.look(0.02, 0.0)
		await physics_frame
	Input.action_release("dig")


func go_to_bench() -> void:
	player.global_position = main.bench.global_position + Vector3(0, 0.1, 1.2)
	await ticks(5)


func test_backpack() -> void:
	var pack: Backpack = main.progress.backpack
	await fill_backpack()
	check(pack.is_full() and pack.used() <= pack.capacity + 0.01, "backpack fills and never overflows")
	var before := terrain.to_save()
	check(not player.dig() and before == terrain.to_save(), "full backpack stops digging")
	await shot("3_backpack_full.png")
	await press(KEY_E)
	check(pack.used() > 0.0 and not main.shop.visible, "E does nothing away from the workbench")


func test_shop() -> void:
	var progress: Progress = main.progress
	await fill_backpack()
	var worth := progress.backpack.value()
	print("first full backpack is worth $", worth)
	check(worth >= Gear.PACKS[1].price, "one full backpack pays for the first backpack upgrade")
	await go_to_bench()
	await press(KEY_E)
	check(main.shop.visible and progress.cash == worth and progress.backpack.used() == 0.0, "E sells everything at the workbench")
	check(not main.hud.visible, "the HUD hides behind menus")
	check(not player.controls_enabled, "player holds still while the workbench is open")
	await shot("4_shop.png")
	await press(KEY_2)
	check(progress.pack_level == 1 and progress.cash == worth - Gear.PACKS[1].price, "buying a backpack costs its price")
	check(progress.backpack.capacity == Gear.PACKS[1].capacity, "the new backpack holds more")
	progress.cash = 10
	await press(KEY_1)
	check(progress.shovel_level == 0 and progress.cash == 10, "can't buy what you can't afford")
	progress.cash = 10000000
	await press(KEY_3)
	await shot("5_shop_mid.png")
	var left := 10000000 - Gear.PACKS[2].price - Gear.PACKS[3].price
	for item: Dictionary in Gear.SHOVELS + Gear.HOISTS + Gear.SUITS:
		left -= item.price
	for i in 8:
		await press(KEY_1)
		await press(KEY_2)
		await press(KEY_3)
		await press(KEY_4)
	check(progress.suit_level == Gear.SUITS.size() - 1 and progress.shovel_level == Gear.SHOVELS.size() - 1 and progress.pack_level == 3 and progress.hoist_level == 3 and progress.cash == left, "upgrades stop at the top level")
	check(player.shovel.get_node("Tool6").visible and not player.shovel.get_node("Tool0").visible, "the upgraded tool is in your hands")
	await shot("5_shop_maxed.png")
	await press(KEY_E)
	check(not main.shop.visible and player.controls_enabled, "E closes the workbench")
	await press(KEY_ESCAPE)
	check(main.pause_menu.visible and not player.controls_enabled, "Esc opens the menu")
	await shot("6_menu.png")
	await press(KEY_ESCAPE)
	check(not main.pause_menu.visible and player.controls_enabled, "Esc closes the menu")


func test_save() -> void:
	check(main.progress.cash == 0 and main.progress.backpack.used() == 0.0, "a new game starts with nothing")
	await fill_backpack()
	await go_to_bench()
	await press(KEY_E)
	await press(KEY_2)
	await press(KEY_E)
	player.return_to_surface()
	await ticks(20)
	Input.action_press("dig")
	await ticks(60)
	Input.action_release("dig")
	player.headlamp.visible = true
	await ticks(20)
	var progress: Dictionary = main.progress.to_dict()
	var ground := terrain.to_save()
	var tufts := tuft_count()
	var at := player.global_position
	var yaw := player.rotation.y
	var started := Time.get_ticks_usec()
	check(main.save_game(), "game saves")
	print("saving took %.1f ms, file is %d KB" % [(Time.get_ticks_usec() - started) / 1000.0, FileAccess.get_size(save_path) / 1024])

	await stop_game()
	await start_game()
	check(main.progress.to_dict() == progress and progress.pack_level == 1 and progress.contents.size() > 0, "money, upgrades and backpack come back")
	check(terrain.to_save() == ground, "the holes you dug come back")
	check(tuft_count() == tufts, "dug grass stays gone")
	check(player.global_position.distance_to(at) < 0.1 and absf(player.rotation.y - yaw) < 0.001, "you are where you left off")
	check(player.headlamp.visible, "the headlamp is still on")
	check(main.save_game(), "saving over an older save works")

	# Starting over keeps a backup. reload_current_scene needs a current scene, so stop short of it.
	await stop_game()
	SaveFile.set_aside(save_path, ".previous")
	await start_game()
	check(main.progress.cash == 0 and main.progress.pack_level == 0 and terrain.to_save() != ground, "starting over gives a fresh yard")
	check(FileAccess.file_exists(save_path + ".previous"), "the old yard is kept as a backup")

	await stop_game()
	var file := FileAccess.open(save_path, FileAccess.WRITE)
	file.store_string("this is not a save file at all")
	file.close()
	await start_game()
	check(main.progress.cash == 0 and terrain.is_generated, "a damaged save starts a new game instead of crashing")
	check(FileAccess.file_exists(save_path + ".damaged"), "the damaged save is set aside, not deleted")


func test_restart() -> void:
	current_scene = main
	await fill_backpack()
	main.progress.cash = 77
	main.open_pause()
	main.pause_menu._restart.pressed.emit()
	check(main.progress.cash == 77 and not FileAccess.file_exists(save_path + ".previous"), "one click on Start over changes nothing")
	main.pause_menu._restart.pressed.emit()
	await scene_changed
	main = current_scene
	player = main.player
	terrain = main.terrain
	if not terrain.is_generated:
		await terrain.generated
	await ticks(30)
	check(main.progress.cash == 0 and main.progress.backpack.used() == 0.0 and player.is_on_floor(), "the second click gives a fresh yard")
	check(SaveFile.read(save_path + ".previous").get("progress", {}).get("cash") == 77, "the old yard is kept as a backup")


func move_mouse(by: Vector2) -> Vector2:
	var before := Vector2(player.rotation.y, player.camera.rotation.x)
	var event := InputEventMouseMotion.new()
	event.screen_relative = by
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	player._unhandled_input(event)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	return Vector2(player.rotation.y, player.camera.rotation.x) - before


func test_settings() -> void:
	var settings: GameSettings = main.settings
	# Open it the way a player would, and look at every page.
	await press(KEY_ESCAPE)
	main.pause_menu.settings_requested.emit()
	check(main.settings_menu.visible and not main.pause_menu.visible, "the menu opens the settings")
	for page: String in GameSettings.PAGES:
		main.settings_menu.show_page(page)
		await ticks(3)
		await shot("settings_%s.png" % page.to_lower())
	await press(KEY_ESCAPE)
	check(main.pause_menu.visible and not main.settings_menu.visible, "Esc goes back to the menu")
	await press(KEY_ESCAPE)
	check(player.controls_enabled, "and Esc again resumes the game")

	# The mouse can only be captured in a real window.
	if DisplayServer.get_name() != "headless":
		var normal := move_mouse(Vector2(20, 20))
		settings.change("sensitivity", 200)
		var fast := move_mouse(Vector2(20, 20))
		check(normal.x < 0.0 and is_equal_approx(fast.x, normal.x * 2.0), "sensitivity changes how far you turn")
		settings.change("sensitivity_vertical", 50)
		check(is_equal_approx(move_mouse(Vector2(20, 20)).y, normal.y), "vertical sensitivity is separate")
		settings.change("invert_y", true)
		check(is_equal_approx(move_mouse(Vector2(20, 20)).y, -normal.y), "up and down can be inverted")

	settings.change("toggle_dig", true)
	player.look(0.0, -1.0 - player.camera.rotation.x)
	Input.action_press("dig")
	await ticks(3)
	Input.action_release("dig")
	await ticks(90)
	var dug: float = main.progress.backpack.used()
	await ticks(60)
	check(main.progress.backpack.used() > dug and dug > 0.0, "one click keeps digging when that is on")
	Input.action_press("dig")
	await ticks(3)
	Input.action_release("dig")
	await ticks(5)
	dug = main.progress.backpack.used()
	await ticks(60)
	check(main.progress.backpack.used() == dug, "a second click stops digging")

	settings.change("show_help", false)
	settings.change("show_fps", false)
	await ticks(3)
	check(not main.hud._help.visible and not "fps" in main.hud._status.text, "on-screen help and frame rate can be hidden")

	settings.change("fov", 999)
	check(settings.value("fov") == 110, "values stay within their limits")
	settings.change("fov", 95)
	settings.bind("jump", key_event(KEY_J))
	check(settings.save(), "settings save")
	await stop_game()
	await start_game()
	check(main.settings.value("fov") == 95 and main.settings.value("toggle_dig") and player.camera.fov == 95.0, "settings come back after a restart")
	check(main.settings.key_name("jump") == "J", "keybinds come back after a restart")
	main.settings.reset_page("Graphics")
	check(main.settings.value("fov") == 70 and main.settings.value("toggle_dig"), "resetting a page leaves the others alone")

	await stop_game()
	var file := FileAccess.open(save_path + ".cfg", FileAccess.WRITE)
	file.store_string("[settings]\nfov=\"wide\"\nshadows=\"Purple\"\nsensitivity=-5\n[keys]\njump=\"nonsense\"\n")
	file.close()
	await start_game()
	check(main.settings.value("fov") == 70 and main.settings.value("shadows") == "High" and main.settings.value("sensitivity") == 10 and main.settings.key_name("jump") == "Space", "bad values in the file are ignored")
	main.settings.reset_page("Keybinds")


func key_event(key: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = true
	return event


func test_keys() -> void:
	var settings: GameSettings = main.settings
	var menu: SettingsMenu = main.settings_menu
	main.open_pause()
	main.pause_menu.settings_requested.emit()
	menu.show_page("Keybinds")
	menu.listen("move_forward")
	await press(KEY_ESCAPE)
	check(settings.key_name("move_forward") == "W" and menu.visible, "Esc cancels choosing a key")
	menu.listen("move_forward")
	await press(KEY_I)
	check(settings.key_name("move_forward") == "I", "a new key can be chosen")
	menu.listen("interact")
	await press(KEY_F)
	check(settings.key_name("interact") == "F" and settings.key_name("headlamp") == "E", "choosing a key already in use swaps the two")
	menu.listen("dig")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_RIGHT
	click.pressed = true
	Input.parse_input_event(click)
	await ticks(2)
	click = click.duplicate()
	click.pressed = false
	Input.parse_input_event(click)
	await ticks(2)
	check(settings.key_name("dig") == "Right mouse", "mouse buttons can be chosen")
	check("Right mouse dig" in main.hud._help.text and "IASD" in main.hud._help.text, "on-screen help shows the new keys")
	await shot("settings_keys_changed.png")
	menu.close()
	main.pause_menu.close()

	var from := player.global_position.z
	var event := key_event(KEY_I)
	Input.parse_input_event(event)
	await ticks(40)
	event = key_event(KEY_I)
	event.pressed = false
	Input.parse_input_event(event)
	check(player.global_position.z < from - 0.5, "the new key moves you")
	from = player.global_position.z
	await ticks(20)
	from = player.global_position.z
	Input.parse_input_event(key_event(KEY_W))
	await ticks(30)
	check(absf(player.global_position.z - from) < 0.05, "the old key no longer does")
	await go_to_bench()
	await press(KEY_E)
	check(not main.shop.visible and player.headlamp.visible, "E is now the headlamp")
	await press(KEY_F)
	check(main.shop.visible, "F now opens the workbench")
	await press(KEY_F)
	check(not main.shop.visible, "and closes it")
	settings.reset_page("Keybinds")
	check(settings.key_name("move_forward") == "W" and settings.key_name("interact") == "E" and settings.key_name("dig") == "Left mouse", "keybinds reset to defaults")


## Applies every graphics option and checks it reached the engine.
func test_graphics() -> void:
	var settings: GameSettings = main.settings
	check(settings.preset() == "High", "the default look is the High preset")
	await ticks(20)
	await shot("graphics_high.png")
	settings.use_preset("Low")
	await ticks(20)
	await shot("graphics_low.png")
	check(settings.preset() == "Low" and is_equal_approx(root.scaling_3d_scale, 0.75) and root.msaa_3d == Viewport.MSAA_DISABLED
		and root.screen_space_aa == Viewport.SCREEN_SPACE_AA_FXAA and root.anisotropic_filtering_level == 1, "the Low preset changes the renderer")
	var batch: MultiMesh = main.grass._batches[0]
	check(absf(float(batch.visible_instance_count) / batch.instance_count - 0.25) < 0.01, "Low shows a quarter of the grass")
	settings.change("shadows", "Off")
	settings.change("grass", "Off")
	settings.change("ssao", false)
	settings.change("brightness", 150)
	settings.change("fov", 100)
	settings.change("max_fps", "60")
	settings.change("ui_scale", 120)
	check(settings.preset() == "Custom", "changing one option makes it Custom")
	check(not main.get_node("Sun").shadow_enabled and not main.grass.visible, "shadows and grass can be turned off")
	var environment: Environment = main.get_node("Environment").environment
	check(is_equal_approx(environment.tonemap_exposure, 1.5) and not environment.ssao_enabled and player.camera.fov == 100.0, "brightness, occlusion and field of view apply")
	check(Engine.max_fps == 60 and is_equal_approx(root.content_scale_factor, 1.2), "frame limit and interface size apply")
	await ticks(20)
	await shot("graphics_custom.png")
	for mode: String in GameSettings.PAGES.Graphics[7].choices:
		settings.change("antialiasing", mode)
		await ticks(4)
	check(root.use_taa and root.msaa_3d == Viewport.MSAA_DISABLED, "every anti-aliasing mode runs")
	if DisplayServer.get_name() != "headless":
		settings.change("vsync", "Off")
		check(DisplayServer.window_get_vsync_mode() == DisplayServer.VSYNC_DISABLED, "VSync switches off")
		settings.change("window_size", "1280 x 720")
		await ticks(20)
		check(DisplayServer.window_get_size() == Vector2i(1280, 720), "window size changes")
		settings.change("window_mode", "Borderless fullscreen")
		await ticks(40)
		check(DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN, "fullscreen works")
		settings.change("window_mode", "Windowed")
		await ticks(40)
		check(DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_WINDOWED and DisplayServer.window_get_size() == Vector2i(1280, 720), "and back to a window")
	settings.reset_page("Graphics")
	settings.reset_page("Game")


## A pretend mouse in a 1600 x 900 window. A remote one ignores being re-centred:
## its next movement carries on from where the far-away pointer really is.
class FakeMouse:
	var remote := false
	var hand := Vector2(800, 450)
	var pointer := Vector2(800, 450)

	func _init(look: MouseLook, is_remote: bool) -> void:
		remote = is_remote
		look.read_window = func() -> Rect2: return Rect2(0, 0, 1600, 900)
		look.read_pointer = func() -> Vector2: return pointer
		look.move_pointer = func(to: Vector2) -> void: pointer = to

	func push(by: Vector2) -> void:
		hand = ((hand if remote else pointer) + by).clamp(Vector2.ZERO, Vector2(1599, 899))
		pointer = hand


func test_mouse() -> void:
	await stop_game()
	start_in_menu = true
	await start_game()
	check(main.pause_menu.visible and not player.controls_enabled, "the game opens on its menu with the mouse free")
	await shot("start_menu.png")
	main.pause_menu._resume.pressed.emit()
	await ticks(3)
	check(player.controls_enabled and not main.pause_menu.visible, "Play starts the game")

	var look: MouseLook = main.mouse
	look.set_process(false)
	var turned := [0.0]
	look.moved.connect(func(pixels: Vector2) -> void: turned[0] += pixels.x)

	var mouse := FakeMouse.new(look, true)
	look.start()
	for i in 30:
		mouse.push(Vector2(20, 0))
		look.step(1.0 / 60.0)
	check(look.kind == MouseLook.Kind.REMOTE, "a remote desktop pointer is recognised")
	check(is_equal_approx(turned[0], 600.0), "the view follows it exactly, without jerks (%d of 600)" % turned[0])
	for i in 30:
		mouse.push(Vector2(20, 0))
		look.step(1.0 / 60.0)
	var facing := player.rotation.y
	for i in 120:
		look.step(1.0 / 60.0)
	check(facing - player.rotation.y != 0.0 and absf(angle_difference(facing, player.rotation.y)) > 0.1, "the view keeps turning while the pointer rests at the edge")
	mouse.push(Vector2(-500, 0))
	look.step(1.0 / 60.0)
	facing = player.rotation.y
	for i in 30:
		look.step(1.0 / 60.0)
	check(player.rotation.y == facing, "and rests when it is away from the edge")

	# One quick flick through the middle must not be mistaken for a normal mouse.
	mouse = FakeMouse.new(look, true)
	look.start()
	mouse.push(Vector2(200, 0))
	look.step(1.0 / 60.0)
	mouse.push(Vector2(-220, 0))
	look.step(1.0 / 60.0)
	check(look.kind != MouseLook.Kind.NORMAL, "one flick doesn't settle it")
	for i in 35:
		mouse.push(Vector2(20, 0))
		look.step(1.0 / 60.0)
	check(look.kind == MouseLook.Kind.REMOTE, "and it is still recognised after that")

	mouse = FakeMouse.new(look, false)
	turned[0] = 0.0
	look.start()
	var pushed := 0.0
	while look.kind == MouseLook.Kind.UNKNOWN and pushed < 5000.0:
		mouse.push(Vector2(20, 0))
		pushed += 20.0
		look.step(1.0 / 60.0)
	check(look.kind == MouseLook.Kind.NORMAL, "a normal mouse is recognised and captured")
	check(is_equal_approx(turned[0], pushed), "without jerks (%d of %d)" % [turned[0], pushed])

	main.settings.change("mouse_type", "Remote desktop")
	look.start()
	check(look.kind == MouseLook.Kind.REMOTE, "the mouse type can be set by hand")
	main.pause_on_blur = true
	main.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(main.pause_menu.visible and not look.active, "switching to another program pauses and frees the mouse")
	main.pause_on_blur = false


func test_hints() -> void:
	var hud: Hud = main.hud
	check("Left mouse" in hud._message.text, "a new player is told how to start")
	await ticks(5)
	check(not player.in_reach, "the crosshair is faint when nothing is in reach")
	player.look(0.0, -1.0)
	await ticks(5)
	check(player.in_reach, "and lights up over ground you can dig")
	await shot("hint_start.png")
	player.global_position = Vector3(-3.9, 0.1, -1.6)
	player.rotation.y = 0.0
	player.camera.rotation.x = -0.5
	await ticks(5)
	var before := terrain.to_save()
	player.dig()
	check(hud._notice.text == "Can't dig here" and terrain.to_save() == before, "the workbench can't be dug, and the game says so")
	player.return_to_surface()
	check(not main.get_node("Bench/Sign").visible, "no signpost while there is room")
	await fill_backpack()
	player.rotation.y = 0.35
	player.camera.rotation.x = 0.0
	await ticks(5)
	check(main.get_node("Bench/Sign").visible, "a full backpack points you to the workbench")
	await shot("hint_full.png")
	check(UiTheme.money(3642) == "$3,642" and UiTheme.money(60) == "$60" and UiTheme.money(1234567) == "$1,234,567", "money is easy to read")


## Opens a small room at a depth and puts the player in it.
func enter_depth(depth: float) -> void:
	main.progress.suit_level = Gear.SUITS.size() - 1
	var y := terrain.go_to_depth(depth)
	for i in 5:
		terrain.dig(Vector3(0, y + 0.3 + i * 0.5, 0), 1.3)
	player.go_to(depth, 0.0, 0.0)
	await settle()


## Waits for the ground to load and the player to land on it.
func settle() -> void:
	await ticks(20)
	for i in 300:
		await physics_frame
		if terrain.follow(player.global_position.y) and player.is_on_floor():
			break
	await ticks(10)


func test_crust() -> void:
	var progress: Progress = main.progress
	progress.shovel_level = 3
	player.show_shovel()
	progress.backpack.capacity = 1000000.0
	player.headlamp.visible = true
	player.look(0.0, -1.0)
	await ticks(5)
	check(terrain._surface.get_shader_parameter("dig_radius") == 0.95, "the circle shows the size of the next scoop")
	await shot("circle_surface.png")
	main.settings.change("show_circle", false)
	await process_frame
	await process_frame
	check(terrain._surface.get_shader_parameter("dig_radius") == 0.0, "the circle can be turned off")
	main.settings.change("show_circle", true)

	for stop: Array in [[800.0, "Clay", "Shale"], [17500.0, "Hornblende", "Amphibolite"], [34990.0, "Pyroxene", "Mafic granulite"]]:
		await enter_depth(stop[0])
		var start := player.depth()
		check(absf(start - stop[0]) < 2.5 and player.is_on_floor() and absf(player.global_position.y) < 301.0,
			"you can stand %.0f m down, near the scene's centre" % start)
		progress.backpack.empty()
		player.camera.rotation.x = -1.5
		Input.action_press("dig")
		await ticks(300)
		Input.action_release("dig")
		await ticks(30)
		print("  dug from %.1f to %.1f m, carrying %s" % [start, player.depth(), progress.backpack.contents])
		check(player.depth() > start + 0.5 and progress.backpack.contents.has(stop[1]) and main.hud._gauge._layer.text == stop[2], "and dig %s out of the %s there" % [stop[1], stop[2].to_lower()])
		player.camera.rotation.x = -0.5
		await shot("crust_%d.png" % stop[0])

	Input.action_press("dig")
	player.camera.rotation.x = -1.5
	for i in 60 * 25:
		await physics_frame
		if "mantle" in main.hud._notice.text:
			break
	Input.action_release("dig")
	await ticks(60)
	print("  bottom reached at %.2f m" % player.depth())
	check("mantle" in main.hud._notice.text and absf(player.depth() - Geology.CRUST_DEPTH) < 0.6 and player.is_on_floor(), "the crust ends at 35,000 m, on the mantle")
	await shot("crust_bottom.png")

	var deep := player.depth()
	var ground := terrain.to_save()
	check(main.save_game(), "saves at the bottom")
	await stop_game()
	await start_game()
	await settle()
	check(absf(player.depth() - deep) < 0.1 and player.is_on_floor() and terrain.to_save() == ground, "loading puts you back at the bottom")
	player.travel()
	await settle()
	check(player.depth() < 0.1 and main.get_node("Yard").visible and absf(main.bench.global_position.y) < 0.01, "R takes you up to the yard")
	main.progress.backpack.empty()
	await go_to_bench()
	check("35.0" in main.hud._message.text or "34.9" in main.hud._message.text, "the workbench reminds you how to get back")
	player.travel()
	await settle()
	check(absf(player.depth() - deep) < 0.2 and player.is_on_floor(), "and R takes you back down")


## Falls down a long shaft, past the point where the scene re-centres.
func test_fall() -> void:
	var y := terrain.go_to_depth(270.0)
	for i in 260:
		terrain.dig(Vector3(0, y - i * 0.5, 0), 1.1)
	player.go_to(270.0, 0.0, 0.0)
	while not terrain.follow(player.global_position.y):
		await physics_frame
	await ticks(3)
	var worst := 0.0
	var last := player.depth()
	for i in 60 * 14:
		await physics_frame
		worst = maxf(worst, absf(player.depth() - last))
		last = player.depth()
		if player.is_on_floor():
			break
	await ticks(20)
	print("  landed at %.2f m, scene height %.2f" % [player.depth(), player.global_position.y])
	check(absf(player.depth() - 400.5) < 1.0 and player.is_on_floor(), "a 130 m fall lands on the bottom, not through it")
	check(terrain.base == -100 and worst < 0.6, "re-centring on the way is seamless (largest step %.2f m)" % worst)


## Loads a save from before the crust: a made-up one, or a copy given with --old=path.
func test_convert() -> void:
	await stop_game()
	var given := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--old="):
			given = arg.trim_prefix("--old=")
	var old := {}
	if given:
		old = FileAccess.open_compressed(given, FileAccess.READ, FileAccess.COMPRESSION_ZSTD).get_var()
	else:
		var density := PackedFloat32Array()
		for y in 66:
			for i in Terrain.ROW:
				var hole := absi(i % Terrain.WIDTH - 32) < 4 and absi(i / Terrain.WIDTH - 40) < 4 and y > 40
				density.append(-1.0 if hole else clampf(57.0 - y, -1.0, 1.0))
		old = {"ground": density.to_byte_array(), "position": Vector3(0, -3.9, 0), "yaw": 1.0,
			"progress": {"cash": 113, "shovel_level": 2, "contents": {"Stone": 5.0}}, "version": 1}
	var file := FileAccess.open_compressed(save_path, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	file.store_var(old)
	file.close()
	await start_game()
	await settle()
	var before: PackedFloat32Array = old.ground.to_float32_array()
	var wrong := 0
	var dug := 0
	for y in 66:
		for z in Terrain.LENGTH:
			for x in Terrain.WIDTH:
				var was := before[x + Terrain.WIDTH * (z + Terrain.LENGTH * y)]
				var now := terrain._values[terrain._samples(floori((y - 57) / 16.0))[Terrain._index(x, y - 57, z)]]
				wrong += 1 if absf(was - now) > 0.005 else 0
				dug += 1 if y < 57 and was <= 0.0 else 0
	check(wrong == 0 and dug > 0, "every hole from the old yard is there (%d dug samples, %d different)" % [dug, wrong])
	var load := 0.0
	for item: String in old.progress.get("contents", {}):
		load += old.progress.contents[item] * Gear.OLD_RATES[item]
	var cash: int = old.progress.cash + roundi(load)
	check(main.progress.cash == cash and main.progress.backpack.used() == 0.0, "an old load is sold for what it was worth")
	check(main.progress.shovel_level == old.progress.shovel_level, "money and gear carry over")
	check(player.global_position.distance_to(old.position) < 0.6 and player.is_on_floor(), "you stand where you were")
	check(FileAccess.file_exists(save_path + ".14m-yard"), "the old save is kept as a copy")
	check(main.save_game(), "and it saves in the new form")
	var ground := terrain.to_save()
	await stop_game()
	await start_game()
	check(terrain.to_save() == ground and main.progress.cash == cash, "which loads again")


## How fast each tool really digs straight down, with a conveyor taking the load.
func test_power() -> void:
	var progress: Progress = main.progress
	progress.hoist_level = 3
	player.headlamp.visible = true
	var last := 0.0
	for level in range(3, Gear.SHOVELS.size()):
		var loudness := -200.0
		progress.shovel_level = level
		player.show_shovel()
		await enter_depth(5000.0 + level * 100.0)
		player.camera.rotation.x = -0.45
		await ticks(5)
		await shot("tool_%d_rest.png" % level)
		player.camera.rotation.x = -1.5
		var start := player.depth()
		var cash := progress.cash
		var slowest := 0
		Input.action_press("dig")
		for i in 360:
			await physics_frame
			loudness = maxf(loudness, AudioServer.get_bus_peak_volume_left_db(AudioServer.get_bus_index("Engine"), 0))
			if i == 200:
				check(player.working == (level > 3), "%s runs while digging" % progress.shovel().name)
		var speed := (player.depth() - start) / 6.0
		var income := (progress.cash - cash) / 6.0
		var bite := player.global_position + Vector3(0, -0.5, 0)
		var began := Time.get_ticks_usec()
		terrain.dig(bite, progress.shovel().radius)
		slowest = Time.get_ticks_usec() - began
		if shots:
			player.camera.rotation.x = -0.6
			await ticks(6)
			await shot("tool_%d_work.png" % level)
		Input.action_release("dig")
		await ticks(30)
		print("  %s: %.1f m/s, $%d/s in granite, whole crust in %.1f h, a full scoop takes %.1f ms, loudness %.0f dB" % [
			progress.shovel().name, speed, income, 35000.0 / speed / 3600.0, slowest / 1000.0,
			loudness])
		check(speed > last * 1.15, "%s is faster than the tool before it" % progress.shovel().name)
		check(progress.backpack.used() == 0.0 and income > 0.0, "and the conveyor sells it all")
		check(level == 3 or loudness > -40.0, "and you can hear the motor")
		last = speed
	check(not player.working, "the motor stops when you stop digging")


func test_hoist() -> void:
	var progress: Progress = main.progress
	await fill_backpack()
	await press(KEY_H)
	check(progress.backpack.is_full() and "workbench" in main.hud._notice.text, "without a hoist, H tells you where to get one")
	progress.hoist_level = 1
	var worth := progress.backpack.value()
	await ticks(3)
	check("H" in main.hud._message.text and not main.get_node("Bench/Sign").visible, "a full backpack reminds you of the hoist")
	await press(KEY_H)
	check(progress.backpack.used() == 0.0 and progress.cash == 0 and progress.load_value == worth, "H sends the load up")
	await fill_backpack()
	await press(KEY_H)
	check(progress.cash == worth or progress.backpack.is_full(), "only one load goes up at a time")

	check(main.save_game(), "saves with a load on the hoist")
	var state := progress.to_dict()
	await stop_game()
	await start_game()
	progress = main.progress
	check(progress.earned + progress.load_value >= worth and progress.hoist_level == state.hoist_level, "the hoist and its load come back")
	progress.backpack.empty()
	for i in 60 * 9:
		await physics_frame
		if progress.load_value == 0:
			break
	check(progress.cash >= worth and progress.load_value == 0, "the money arrives with the load")

	progress.hoist_level = 2
	var before := progress.cash
	progress.backpack.add({"Gravel": 100.0})
	for i in 60 * 4:
		await physics_frame
		if progress.cash > before:
			break
	check(progress.cash > before, "the powered hoist sends full loads by itself")


## Compares what is really in the ground with the percentages in the tables.
func test_minerals() -> void:
	var missing := PackedStringArray()
	var names: Array = Gear.ITEMS.keys()
	for table: Array in [Gear.SHOVELS, Gear.PACKS, Gear.HOISTS, Gear.SUITS]:
		for item: Dictionary in table:
			names.append(item.name)
	names.append_array(["Quartzite", "Dolerite"])
	for layer: Dictionary in Geology.LAYERS:
		names.append("layer " + layer.name)
	for item: String in names:
		if not ResourceLoader.exists("res://assets/icons/%s.svg" % item.to_lower().replace(" ", "_").replace("-", "_")):
			missing.append(item)
	check(missing.is_empty(), "everything has an icon (%d, missing: %s)" % [names.size(), missing])
	var unknown := PackedStringArray()
	var totals := true
	for i in Geology.LAYERS.size():
		var total := 0.0
		for part: Array in Geology.makeup(i):
			total += part[1]
			if not Gear.ITEMS.has(part[0]):
				unknown.append(part[0])
		totals = totals and absf(total - 100.0) < 0.01
	check(unknown.is_empty() and totals, "every layer adds up to 100%% of things that can be sold %s" % unknown)

	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var values := PackedFloat32Array()
	for i in Geology.LAYERS.size():
		var worth := 0.0
		for part: Array in Geology.makeup(i):
			worth += part[1] / 100.0 * Gear.rate(part[0])
		values.append(worth)
		if i < Geology.FIRST_DEEP:
			continue
		const SAMPLES := 120000
		var found := {}
		for j in SAMPLES:
			var y := -rng.randf_range(Geology.LAYERS[i].top, Geology.bottom_of(i))
			var ore := Geology.vein_at(terrain._ore, i, rng.randf_range(-8, 8), y, rng.randf_range(-10, 10))
			found[ore] = found.get(ore, 0) + 1
		var line := PackedStringArray()
		var close := true
		for ore: String in Geology.LAYERS[i].ores:
			var want: float = Geology.LAYERS[i].ores[ore]
			var got: float = found.get(Geology.ore_names.find(ore), 0) * 100.0 / SAMPLES * Geology.ORE_SHARE
			line.append("%s %.3f of %.2f%%" % [ore, got, want])
			close = close and absf(got - want) < want * 0.25 + 0.006
		check(close, "%s: %s" % [Geology.LAYERS[i].name, ", ".join(line)])
	print("  average worth per unit by layer: ", Array(values).map(func(v: float) -> float: return snappedf(v, 0.1)))


func test_heat() -> void:
	var progress: Progress = main.progress
	check(is_equal_approx(Geology.depth_of_temperature(Geology.temperature(777.0)), 777.0)
		and absf(Geology.depth_of_temperature(Geology.temperature(23456.0)) - 23456.0) < 0.5, "depth and temperature agree")
	await enter_depth(960.0)
	progress.suit_level = 0
	await ticks(20)
	check(main.heat == 0.0 and not player.too_hot(), "work clothes are fine at 960 m")
	await shot("heat_safe.png")
	await create_timer(2.5).timeout
	print("  %d fps underground" % Engine.get_frames_per_second())
	var room := terrain.go_to_depth(1040.0)
	for i in 5:
		terrain.dig(Vector3(0, room + 0.3 + i * 0.5, 0), 1.3)
	player.go_to(1040.0, 0.0, 0.0)
	await settle()
	check(main.heat > 0.0 and "Too hot" in main.hud._message.text, "past 1 km they are not, and the game says so")
	player.headlamp.visible = true
	main.heat = 0.6
	await shot("heat_hot.png")
	main.open_pause()
	var before: float = main.heat
	await ticks(30)
	check(main.heat == before, "the menu pauses the heat")
	main.pause_menu.close()
	for i in 60 * 40:
		await physics_frame
		if player.depth() < 1.0:
			break
	await settle()
	check(player.depth() < 0.5 and "overheated" in main.hud._notice.text, "overheating brings you up to the yard")
	check(absf(player.dig_spot.get("depth", 0.0) - 960.0) < 3.0, "R goes back to where it was still safe (%.0f m)" % player.dig_spot.get("depth", 0.0))
	progress.cash = 1500
	await go_to_bench()
	await press(KEY_E)
	await shot("heat_shop.png")
	await press(KEY_4)
	check(progress.suit_level == 1 and progress.cash == 0, "a cooling vest can be bought")
	await press(KEY_E)
	player.go_to(1040.0, 0.0, 0.0)
	await settle()
	await ticks(60)
	check(main.heat == 0.0 and player.depth() > 1030.0, "and makes 1,040 m safe")
	check(main.save_game(), "saves")
	await stop_game()
	await start_game()
	check(main.progress.suit_level == 1 and player.cool_spot.get("depth", 0.0) > 1030.0, "clothing comes back after a restart")

	# A save from before clothing: standing deep down must stay possible.
	var data := SaveFile.read(save_path)
	data.progress.erase("suit_level")
	data.progress["contents"] = {"Granite": 10.0, "Gold": 1.0}
	data.progress["cash"] = 7
	data["depth"] = 12500.0
	SaveFile.write(save_path, data)
	await stop_game()
	await start_game()
	check(main.progress.suit().limit >= Geology.temperature(12500.0) and main.progress.cash == 7 + 125, "older saves get the clothing their depth needs, and their load is sold")


func test_obstacles() -> void:
	var progress: Progress = main.progress
	var ok := true
	for i in Obstacles.tops.size():
		var gap := Obstacles.gaps[i]
		ok = ok and absf(gap.x) + Obstacles.GAP < 7.0 and absf(gap.y) + Obstacles.GAP < 9.0
		ok = ok and (i == 0 or gap.distance_to(Obstacles.gaps[i - 1]) >= Obstacles.APART)
	print("  %d sheets, the first at %s" % [Obstacles.tops.size(), Array(Obstacles.tops).slice(0, 8).map(func(d: float) -> int: return roundi(d))])
	check(ok, "every gap can be reached, and none is under the one before")

	# Straight down with the best tool must stop at the first sheet.
	progress.hoist_level = 3
	progress.shovel_level = Gear.SHOVELS.size() - 1
	player.show_shovel()
	player.headlamp.visible = true
	player.camera.rotation.x = -1.5
	Input.action_press("dig")
	await ticks(60 * 6)
	Input.action_release("dig")
	await ticks(30)
	var top := Obstacles.tops[0]
	print("  digging straight down stopped at %.1f m, the sheet starts at %.1f m" % [player.depth(), top])
	check(absf(player.depth() - top) < 1.0 and player.is_on_floor(), "nothing cuts through dolerite")
	check("Dolerite" in main.hud._notice.text, "and the game says what it is")
	player.camera.rotation.x = -0.9
	await ticks(20)
	await shot("obstacle_far.png")

	# Tunnel sideways along the top of it to the gap, with the real controls.
	var gap := Obstacles.gaps[0]
	for i in 60 * 14:
		var to := gap - Vector2(player.global_position.x, player.global_position.z)
		if to.length() < 0.5:
			break
		player.rotation.y = atan2(-to.x, -to.y)
		player.camera.rotation.x = -0.35 + 0.4 * sin(i * 0.15)
		Input.action_press("dig")
		Input.action_press("move_forward")
		await physics_frame
		if to.length() < 5.0 and to.length() > 4.9:
			player.camera.rotation.x = -0.7
			await shot("obstacle_near.png")
	Input.action_release("move_forward")
	player.camera.rotation.x = -1.5
	await ticks(60 * 2)
	Input.action_release("dig")
	await ticks(40)
	print("  through the gap to %.1f m" % player.depth())
	check(player.depth() > top + Obstacles.THICK + 1.0, "you can tunnel to the gap and dig on below")

	# Wear away the same lump of quartzite with the weakest and the strongest tool.
	var lump := Vector3.ZERO
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var hard := 0
	for i in 20000:
		var at := Vector3(rng.randf_range(-5, 5), rng.randf_range(-58, -30), rng.randf_range(-7, 7))
		if terrain.obstacle_at(at) == Obstacles.HARD:
			hard += 1
			var middle := true
			for side: Vector3 in [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
				middle = middle and terrain.obstacle_at(at + side * 0.6) == Obstacles.HARD
			if middle and lump == Vector3.ZERO:
				lump = at
	print("  %.0f%% of the ground is quartzite" % (hard / 200.0))
	var hits := 0
	while terrain.is_solid(lump) and hits < 50:
		terrain.dig(lump, 0.65, Gear.SHOVELS[0].strength)
		hits += 1
	check(lump != Vector3.ZERO and hits >= 4 and hits <= 6, "a spade needs %d scoops for quartzite" % hits)
	for i in 4:
		terrain.dig(lump + Vector3(0, i * 0.5, 0.5), 1.4)
	player.go_to(-lump.y, lump.x, lump.z + 0.3)
	await settle()
	player.camera.rotation.x = -0.5
	await ticks(10)
	await shot("obstacle_hard.png")
	var began := Time.get_ticks_usec()
	terrain.dig(player.global_position + Vector3(0, -1, 0), 2.3)
	print("  the biggest scoop takes %.1f ms" % ((Time.get_ticks_usec() - began) / 1000.0))
	await ticks(20)
	var ground := terrain.to_save()
	check(main.save_game(), "saves")
	await stop_game()
	await start_game()
	check(terrain.to_save() == ground, "worn rock comes back as it was")


func tuft_count() -> int:
	var total := 0
	for ids: PackedInt32Array in main.grass._cells.values():
		total += ids.size()
	return total


func test_sound() -> void:
	var audio: GameAudio = main.audio
	await ticks(60)
	var birds := peak("Ambience", await loudest("Ambience", 30))
	check(birds > -60.0, "birdsong plays outside")
	Input.action_press("move_forward")
	var steps := peak("Steps", await loudest("Steps", 90))
	Input.action_release("move_forward")
	check(steps > -60.0 and audio.played.get("step", 0) >= 2, "footsteps play while walking")
	player.look(0.0, -1.0)
	Input.action_press("dig")
	var dig := peak("Dig", await loudest("Dig", 90))
	Input.action_release("dig")
	check(dig > -60.0 and audio.played.get("dig", 0) >= 2, "digging makes a sound")
	await go_to_bench()
	await press(KEY_E)
	check(peak("Soft", await loudest("Soft", 30)) > -60.0, "selling makes a sound")
	main.progress.cash = 500
	await press(KEY_1)
	check(peak("Bright", await loudest("Bright", 30)) > -60.0, "buying makes a sound")
	await press(KEY_E)
	player.global_position = Vector3(0, -6, 0)
	player.set_physics_process(false)
	await ticks(180)
	check(peak("Ambience underground", await loudest("Ambience", 20)) < birds - 20.0, "birdsong fades underground")
	main.settings.change("sound_on", false)
	check(AudioServer.is_bus_mute(0), "sound can be switched off")
	main.settings.change("sound_on", true)
	main.settings.change("volume_ambience", 50)
	main.settings.change("volume_steps", 0)
	check(is_equal_approx(bus_volume("Ambience"), 0.5) and bus_volume("Steps") < 0.001 and is_equal_approx(bus_volume("Dig"), 1.0), "volume sliders change only their own sounds")
	audio.in_background = true
	check(AudioServer.is_bus_mute(0), "sound mutes in the background")
	main.settings.change("mute_in_background", false)
	check(not AudioServer.is_bus_mute(0), "background muting can be turned off")
	audio.in_background = false


func bus_volume(bus: String) -> float:
	return AudioServer.get_bus_volume_linear(AudioServer.get_bus_index(bus))


func loudest(bus: String, frames: int) -> float:
	var top := -200.0
	for i in frames:
		await physics_frame
		top = maxf(top, AudioServer.get_bus_peak_volume_left_db(AudioServer.get_bus_index(bus), 0))
	return top


func peak(what: String, db: float) -> float:
	print("  %s: %.0f dB" % [what, db])
	return db


func check_winding() -> void:
	var good := 0
	var bad := 0
	for mesh: MeshInstance3D in terrain._nodes.values():
		if mesh.mesh == null:
			continue
		var a := mesh.mesh.surface_get_arrays(0)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		for i in range(0, idx.size(), 3):
			var face := (v[idx[i + 2]] - v[idx[i]]).cross(v[idx[i + 1]] - v[idx[i]])
			if face.dot(n[idx[i]]) >= 0.0:
				good += 1
			else:
				bad += 1
	# Sharp creases can fold a few tiny triangles; that is invisible in play.
	check(good > 0 and bad < good * 0.001, "surface faces outwards (%d triangles, %d wrong)" % [good, bad])
