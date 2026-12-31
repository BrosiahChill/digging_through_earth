extends SceneTree

var game
var p
var fails=0
var rendered=false

func _initialize():
	call_deferred("run")

func check(ok,label):
	if not ok:
		fails+=1
		printerr("FAIL ",label)

func draw(label=""):
	game.view.queue_redraw()
	await process_frame
	if rendered:
		await RenderingServer.frame_post_draw
		if label!="":
			var image=root.get_texture().get_image()
			print(label,"  ",image.get_size())
			var folder=ProjectSettings.globalize_path("res://../.check/")
			if DirAccess.dir_exists_absolute(folder):
				image.save_png(folder+label+".png")

func key(k):
	var e=InputEventKey.new()
	e.pressed=true
	e.keycode=k
	game._input(e)

func mouse(pt:Vector2,press=true):
	var e=InputEventMouseButton.new()
	e.button_index=MOUSE_BUTTON_LEFT
	e.position=pt*game.scale
	e.pressed=press
	game._input(e)

func click(x,y):
	var point=Vector2(x,y)
	mouse(point)
	mouse(point,false)

func run():
	if not OS.get_cmdline_user_args().has("--test"):
		quit(1)
		return
	rendered=DisplayServer.get_name()!="headless"
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	game.save_path="user://temp-game-"+str(OS.get_process_id())+".save"
	p=game.settings
	p.storage="user://temp-prefs-"+str(OS.get_process_id())+".cfg"
	await draw("title-options")
	click(409,288)
	check(game.mode=="settings","title button")
	await draw("mixer")
	var master=AudioServer.get_bus_index("Strata")
	check(master>0,"game master bus exists")
	for i in 6:
		var name=p.ROWS[0][i]
		var bus=AudioServer.get_bus_index(game.sound.BUSES[name])
		check(bus>=0,"bus for "+name)
		click(376,116+i*20)
		check(p.values[name]==50 and absf(db_to_linear(AudioServer.get_bus_volume_db(bus))-.5)<.005,"volume "+name)
		check(game.sound.sampler.bus==game.sound.BUSES[name],"preview for "+name)
		click(285,116+i*20)
		check(AudioServer.is_bus_mute(bus),"mute "+name)
		click(467,116+i*20)
	game.sound.play("chip")
	check(game.sound.channels[game.sound.cursor].bus=="Strata Mining","partial hits go to mining")
	game.sound.play("step")
	check(game.sound.channels[game.sound.cursor].bus=="Strata Footsteps","footsteps route")
	p.change("ambience",24)
	p.change("mining",65)
	p.change("interface_volume",37)
	click(510,236)
	check(AudioServer.is_bus_mute(master),"master mute")
	click(510,236)
	game.sound.focus_changed(false)
	check(AudioServer.is_bus_mute(master),"focus mute")
	game.sound.focus_changed(true)
	check(not AudioServer.is_bus_mute(master),"focus unmute")
	await draw("mixer-adjusted")
	key(KEY_TAB)
	await draw("screen-options")
	click(403,145)
	await draw("sizes")
	click(361,270)
	check(p.RESOLUTIONS[p.values.resolution]==Vector2i(3840,2160),"4K choice")
	p.change("resolution",999)
	check(p.values.resolution==7,"resolution capped")
	key(KEY_DOWN)
	key(KEY_RIGHT)
	check(p.scale_factor()==1.1,"keyboard UI scale")
	p.change("ui_scale",6)
	await draw("big-options")
	key(KEY_TAB)
	await draw("quality-options")
	key(KEY_RIGHT)
	check(p.profile()==0 and p.particle_count(8)==0 and not p.values.glow,"low preset")
	p.change("glow",true)
	check(p.profile()==3,"custom preset")
	p.reset_tab(2)
	check(p.profile()==2 and p.particle_count(8)==8,"preset defaults")
	key(KEY_TAB)
	await draw("game-options")
	key(KEY_ENTER)
	check(not game.highlight,"gameplay toggle")
	key(KEY_TAB)
	await draw("controls-options")
	key(KEY_ENTER)
	key(KEY_D)
	check(p.values.left==KEY_D and p.values.right==KEY_A,"binding swap")
	key(KEY_DOWN)
	key(KEY_ENTER)
	key(KEY_V)
	check(game.menu.rebinding=="right","reject reserved key")
	key(KEY_ESCAPE)
	key(KEY_ESCAPE)
	check(game.mode=="title","return to title")
	check(not FileAccess.file_exists(game.save_path),"settings leave save alone")
	p.values=p.DEFAULTS.duplicate()
	p.read()
	check(p.values.left==KEY_D and p.values.ui_scale==6 and p.values.ambience==24 and not p.values.highlight,"restore settings")
	p.apply()
	p.reset_tab(4)
	p.reset_tab(3)
	await draw("big-title")
	click(223,283)
	check(game.mode=="play","scaled start")
	game._process(.02)
	game.aim=Vector2i(1,0)
	game.aim_valid=true
	await draw("hud-large")
	click(601,332)
	check(game.mode=="pause","scaled HUD input")
	await draw("big-pause")
	click(472,242)
	check(game.mode=="settings" and game.menu.source=="pause","settings from pause")
	key(KEY_ESCAPE)
	check(game.mode=="pause","return to pause")
	game.act("resume")
	game.act("resume_bag")
	await draw("big-bag")
	game.act("resume")
	if rendered:
		# Exercise the real window configuration once at a small size.
		p.display_enabled=true
		p.change("resolution",0)
		await draw()
		check(root.content_scale_size==Vector2i(640,360) and game.scale==Vector2.ONE,"window configuration")
		p.display_enabled=false
		# Exercise all eight output sizes without changing the test window dimensions.
		for resolution in p.RESOLUTIONS:
			root.content_scale_size=resolution
			game.scale=Vector2.ONE*(resolution.x/640.0)
			await draw()
			check(Vector2i(root.get_texture().get_size())==resolution,"output size "+str(resolution))
			game.manual=false
			game.mode="play"
			click(344,204)
			check(game.manual and game.locked_tile==Vector2i(1,0),"block selection at "+str(resolution))
		p.change("ui_scale",0)
		game.act("pause")
		game.act("settings")
		await draw("4k-options")
		root.content_scale_size=Vector2i(640,360)
		game.scale=Vector2.ONE
		game.menu.close()
		game.act("resume")
		await draw("hud-small")
	game.sound.silence()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(p.storage))
	if FileAccess.file_exists(game.save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(game.save_path))
	await create_timer(.18).timeout
	print("SETTINGS failures=",fails)
	quit(1 if fails else 0)
