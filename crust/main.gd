extends Node2D

const Earth = preload("res://earth.gd")
const Sound = preload("res://sound.gd")
const Painter = preload("res://view.gd")
const T := Earth.SIZE
const SAVE := "user://crust1.save"
const START := Vector2(.5,0)
var world = Earth.new()
var sound = Sound.new()
var view = Painter.new()
var settings=preload("res://preferences.gd").new()
var menu=preload("res://settings_menu.gd").new()
var mode := "title"
var pos := START
var cam := Vector2(308,192)
var return_point := START
var velocity := Vector2.ZERO
var grounded := true
var face := 1
var t := 0.0
var step := 0.0
var deepest := 0
var wallet := 0
var pick := 0
var pack := 0
var cargo := [0,0,0,0,0,0,0,0]
var lifetime := 0
var sold := 0
var completed := false
var lamp := true
var has_save := false
var dirty := false
var save_in := 5.0
var message := ""
var duration := 0.0
var aim := Vector2i.ZERO
var aim_valid := false
var progress := 0.0
var swing := 0.0
var jump_buffer := 0.0
var grace := 0.0
var particles := []
var highlight := true
var grid := false
var locked_tile := Vector2i.ZERO
var mining := false
var manual := false
var paused_input := false
var testing := false
var save_path := SAVE
var exiting := false

func _ready():
	testing=OS.get_cmdline_user_args().has("--test")
	get_tree().auto_accept_quit=false
	add_child(sound)
	view.game=self
	add_child(view)
	if not testing:
		load_game()
	cam=Vector2(320,192)-START*T
	if DisplayServer.get_name()!="headless":
		get_window().min_size=Vector2i(640,360)
	settings.setup(self)

func mass() -> int:
	var n:=0
	for a in cargo:
		n+=a
	return n

func value() -> int:
	var n:=0
	for i in cargo.size():
		n+=cargo[i]*Earth.VALUES[i]
	return n

func notify(s:String,time=2.0):
	message=s
	duration=time

func change_mode(next:String):
	mode=next
	mining=false
	manual=false
	paused_input=true
	progress=0
	duration=0
	if next!="play":
		save_game()

func begin():
	change_mode("play")
	if not has_save and settings.values.hints:
		notify("Left click a block to dig",4)
	cam=Vector2(320,192)-pos*T
	dirty=true

func save_game():
	if (testing and save_path==SAVE) or not dirty:
		return
	var f=FileAccess.open(save_path+".tmp",FileAccess.WRITE)
	if not f:
		notify("Unable to save locally")
		return
	f.store_var({"version":1,"pos":pos,"return":return_point,"deep":deepest,"seed":world.seed_value,
		"edits":world.edits,"damage":world.damage,"lights":world.lights,"wallet":wallet,"pack":pack,"pick":pick,
		"cargo":cargo,"lifetime":lifetime,"sold":sold,"win":completed,"audio":sound.enabled,"lamp":lamp,"highlight":highlight,"grid":grid})
	f.close()
	var path=ProjectSettings.globalize_path(save_path)
	if DirAccess.rename_absolute(path+".tmp",path)==OK:
		dirty=false
		has_save=true
	else:
		notify("Could not update save")

func load_game():
	if not FileAccess.file_exists(save_path):
		return
	var f=FileAccess.open(save_path,FileAccess.READ)
	if not f:
		return
	var d=f.get_var()
	if not (d is Dictionary) or d.get("version")!=1:
		return
	world=Earth.new(d.seed)
	world.edits=d.edits
	world.damage=d.get("damage",{})
	world.lights=d.lights
	pos=d.pos
	return_point=d["return"]
	wallet=d.wallet
	pack=d.pack
	pick=d.pick
	deepest=d.deep
	cargo=d.cargo
	lifetime=d.lifetime
	sold=d.sold
	completed=d.win
	sound.enabled=d.audio
	lamp=d.lamp
	highlight=d.get("highlight",true)
	grid=d.get("grid",false)
	has_save=true

func shutdown():
	if exiting:
		return
	exiting=true
	settings.save()
	save_game()
	set_process(false)
	set_process_input(false)
	sound.silence()
	await get_tree().create_timer(.12).timeout
	get_tree().quit()

func _notification(what):
	if what==NOTIFICATION_WM_CLOSE_REQUEST:
		shutdown()
	elif what==NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready():
		sound.focus_changed(false)
		if mode=="settings":
			menu.end_drag()
		if mode=="play" and not testing:
			change_mode("pause")
	elif what==NOTIFICATION_APPLICATION_FOCUS_IN and is_node_ready():
		sound.focus_changed(true)

func new_game():
	pos=START
	return_point=START
	velocity=Vector2.ZERO
	deepest=0
	world=Earth.new(randi_range(12,999999))
	cargo.fill(0)
	wallet=0
	pick=0
	pack=0
	lifetime=0
	sold=0
	particles.clear()
	face=1
	completed=false
	has_save=false
	begin()
	save_game()

func by_post() -> bool:
	return absf(pos.x+6.5)<3.6 and pos.y<=.2 and pos.y>=-2.8

func travel():
	if by_post() and return_point!=START:
		pos=return_point if world.can_stand(return_point) else START
		notify("Back at your dig",1.2)
	elif by_post():
		pos=START
	else:
		return_point=pos
		pos=Vector2(-6.5,0)
		notify(settings.binding("trade")+("   Sell and upgrade" if mass() else "   Trading post"),2)
	progress=0
	velocity=Vector2.ZERO
	particles.clear()
	cam=Vector2(320,192)-pos*T
	dirty=true
	paused_input=true
	manual=false
	save_game()

func trade():
	if not by_post():
		notify("Press "+settings.binding("recall")+" to visit the trading post")
		return
	var n:=value()
	if mass():
		sold+=mass()
		wallet+=n
		cargo.fill(0)
		sound.play("dump")
		dirty=true
	change_mode("shop")
	if n:
		notify("Sold your haul for "+str(n)+" coins",5)

func buy(slot:int):
	var idx:int=(pick if slot==0 else pack)+1
	if idx>=Earth.PICKS.size():
		return
	var cost:int=Earth.PICKS_COST[idx] if slot==0 else Earth.PACK_COST[idx]
	if deepest<Earth.GATES[idx]:
		notify("Reach %s m to unlock this upgrade" % Earth.GATES[idx])
	elif wallet<cost:
		notify("You need %s more coins" % (cost-wallet))
	else:
		wallet-=cost
		if slot==0:
			pick=idx
		else:
			pack=idx
		sound.play("rock")
		notify(("Equipped "+Earth.PICKS[pick]) if slot==0 else ("Pack expanded to %s blocks" % Earth.PACKS[pack]))
		dirty=true
		save_game()

func targetable(p:Vector2i) -> bool:
	var eye=pos-Vector2(0,1)
	if eye.distance_to(Vector2(p)+Vector2(.5,.5))>3.85:
		return false
	if world.cell(p)<0 or not world.exposed(p):
		return false
	# Do not let the cursor mine through intact walls.
	var to=Vector2(p)+Vector2(.5,.5)
	for j in range(1,12):
		var check=Vector2i(eye.lerp(to,j/12.0).floor())
		if check==p:
			break
		if world.cell(check)!=Earth.AIR:
			return false
	return true

func build(p:Vector2i):
	if world.cell(p)!=Earth.AIR or (pos-Vector2(0,.9)).distance_to(Vector2(p)+Vector2(.5,.5))>4:
		return
	if cargo[0]==0:
		notify("Mine some plain rock or soil first")
		return
	if Rect2(pos-Vector2(.33,1.72),Vector2(.66,1.719)).intersects(Rect2(Vector2(p),Vector2.ONE)):
		return
	if p.y<0 and p.x>=-10 and p.x<=1:
		notify("Keep the camp entrance clear")
		return
	world.edits[p]=0
	world.lights.erase(p)
	cargo[0]-=1
	sound.play("chip")
	dirty=true

func torch():
	var p=Vector2i((pos-Vector2(0,.85)).floor())
	if world.lights.has(p):
		world.lights.erase(p)
	elif p.y>=0:
		world.lights[p]=true
	else:
		notify("Place lanterns underground")
	dirty=true

func cut(p:Vector2i) -> bool:
	if mass()>=Earth.PACKS[pack]:
		return false
	var id:int=world.cell(p)
	if id<0:
		return false
	var broken:bool=world.strike(p,pick)
	dirty=true
	if not testing:
		sound.play("dig" if broken else "chip")
		for i in settings.particle_count(8 if broken else 3):
			particles.append([Vector2(p)+Vector2(.5,.5),Vector2(randf_range(-2.6,2.6),randf_range(-4,-1)),randf_range(.17,.43),id])
	if not broken:
		return false
	cargo[id]+=1
	lifetime+=1
	if id>0:
		if not testing:
			sound.play("find")
		notify("+1 "+Earth.LOOT[id]+"    "+str(Earth.VALUES[id])+" coins",.86)
	if mass()==Earth.PACKS[pack]:
		notify("Pack full    "+settings.binding("recall")+"  Return to camp",3)
	return true

func cursor_tile(mouse:Vector2) -> Vector2i:
	return Vector2i(((mouse-cam.round())/T).floor())

func start_cut(p:Vector2i):
	if manual:
		return
	if mass()>=Earth.PACKS[pack]:
		notify("Pack full    "+settings.binding("recall")+"  Return to camp")
	elif targetable(p):
		locked_tile=p
		manual=true
		progress=0
	elif world.cell(p)==Earth.FOUNDATION:
		notify("Trading post foundation")
	elif world.cell(p)!=Earth.AIR:
		notify("Move closer to an exposed block",1)

func mine(dt:float):
	var click=Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	if not click:
		paused_input=false
	aim=cursor_tile(get_local_mouse_position())
	aim_valid=targetable(aim)
	if click and settings.values.hold and not manual and not paused_input and aim_valid and mass()<Earth.PACKS[pack]:
		start_cut(aim)
	mining=manual and targetable(locked_tile) and mass()<Earth.PACKS[pack]
	if not mining:
		progress=0
		manual=false
		return
	face=1 if locked_tile.x+.5>pos.x else -1
	progress+=dt*Earth.RATES[pick]
	swing=progress
	if progress>=1:
		cut(locked_tile)
		progress=0
		swing=0
		manual=false

func move_axis(axis:int,amount:float):
	while absf(amount)>.00001:
		var delta=clampf(amount,-.18,.18)
		var dest=pos
		dest[axis]+=delta
		if world.can_stand(dest):
			pos=dest
			amount-=delta
		else:
			if axis==1:
				if delta>0:
					pos.y=roundf(pos.y)
					grounded=true
				else:
					pos.y=floorf(pos.y-1.72+.19)+1.72
			elif settings.values.step_up and grounded and world.can_stand(pos-Vector2(0,1)) and world.can_stand(dest-Vector2(0,1)):
				pos=dest-Vector2(0,1)
				amount-=delta
				continue
			velocity[axis]=0
			return

func physics(dt:float):
	var dx=int(Input.is_key_pressed(settings.values.right) or Input.is_key_pressed(KEY_RIGHT))-int(Input.is_key_pressed(settings.values.left) or Input.is_key_pressed(KEY_LEFT))
	if dx:
		face=dx
	velocity.x=move_toward(velocity.x,dx*6.3,dt*64)
	if not dx and mining and locked_tile.y>=floori(pos.y) and locked_tile.x==floori(pos.x):
		velocity.x=clampf((floorf(pos.x)+.5-pos.x)*24,-4,4)
	if grounded:
		grace=.11
	else:
		grace-=dt
	jump_buffer-=dt
	if jump_buffer>0 and grace>0:
		velocity.y=-11.25
		grounded=false
		jump_buffer=0
		grace=0
	velocity.y=minf(velocity.y+dt*28,22)
	move_axis(0,velocity.x*dt)
	grounded=false
	move_axis(1,velocity.y*dt)
	if absf(velocity.x)>1.5 and grounded:
		step+=dt
		if step>.28:
			sound.play("step")
			step=0
	if floori(pos.y)>deepest:
		var last:=deepest
		deepest=mini(Earth.BOTTOM,floori(pos.y))
		dirty=true
		if deepest>=Earth.BOTTOM and not completed:
			completed=true
			change_mode("end")
			return
		if Earth.level(last)!=Earth.level(deepest):
			notify(Earth.STRATA[Earth.level(deepest)]+"   /   "+str(deepest)+" m")
		for gate in Earth.GATES:
			if last<gate and deepest>=gate:
				notify("New gear at camp    "+settings.binding("recall")+"  Return")
	var follow=Vector2(320,192)-pos*T
	cam=cam.lerp(follow,1-exp(-dt*15)) if settings.values.smooth else follow
	mine(dt)

func _process(dt):
	t+=dt
	duration=maxf(0,duration-dt)
	if mode=="play":
		var remaining:=minf(.1,dt)
		while remaining>0 and mode=="play":
			var slice=minf(1.0/60.0,remaining)
			physics(slice)
			remaining-=slice
		for i in range(particles.size()-1,-1,-1):
			var p=particles[i]
			p[0]+=p[1]*dt
			p[1].y+=dt*15
			p[2]-=dt
			if p[2]<=0:
				particles.remove_at(i)
		save_in-=dt
		if save_in<=0:
			save_in=6
			save_game()
	sound.update(0.0 if mode=="title" or (mode=="settings" and menu.source=="title") else pos.y,mode!="play")
	view.queue_redraw()

func act(key):
	if key in ["play","resume","pause","reset","resume_bag","yes"]:
		sound.play("ui")
	match key:
		"settings": menu.open(self)
		"play": begin()
		"resume": change_mode("play")
		"shop": trade()
		"resume_bag": change_mode("bag")
		"pick": buy(0)
		"pack": buy(1)
		"recall":
			change_mode("play")
			travel()
		"reset": change_mode("confirm")
		"yes": new_game()
		"pause": change_mode("pause")
		"highlight","grid":
			settings.change(key,not settings.values[key])
			settings.save()
		"quit": shutdown()

func _input(e):
	if mode=="settings":
		menu.handle(e)
		return
	if e is InputEventMouseButton and e.pressed:
		var mouse=e.position/scale
		if e.button_index==MOUSE_BUTTON_LEFT:
			for item in view.actions:
				if item[0].has_point(view.ui_point(mouse)):
					act(item[1])
					return
			if mode=="play":
				paused_input=false
				start_cut(cursor_tile(mouse))
		elif e.button_index==MOUSE_BUTTON_RIGHT and mode=="play":
			build(cursor_tile(mouse))
	if not e is InputEventKey or not e.pressed or e.echo:
		return
	var k=e.keycode
	var keys=settings.values
	if k==KEY_F11:
		settings.change("fullscreen",not keys.fullscreen)
		settings.save()
		return
	if mode in ["title","pause"] and k==KEY_S:
		act("settings")
		return
	if mode=="title":
		if k in [KEY_ENTER,KEY_SPACE]: begin()
		return
	if mode=="confirm":
		if k==KEY_ESCAPE: change_mode("pause")
		return
	if mode!="play":
		if k==KEY_ESCAPE or k==keys.backpack or k==keys.trade or k==KEY_ENTER:
			change_mode("play")
		elif mode=="shop":
			if k==KEY_1: buy(0)
			if k==KEY_2: buy(1)
			if k==keys.recall: act("recall")
		return
	if k in [KEY_ESCAPE,KEY_H]: act("pause")
	elif k==keys.backpack: act("resume_bag")
	elif k==keys.trade: trade()
	elif k==keys.recall: travel()
	elif k==keys.torch: torch()
	elif k==keys.lamp:
		lamp=not lamp
		dirty=true
	elif k==KEY_G: act("highlight")
	elif k==KEY_V: act("grid")
	elif k==keys.jump: jump_buffer=.13

