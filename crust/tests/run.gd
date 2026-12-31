extends SceneTree
const WORLD=preload("res://earth.gd")
var g
var fails=0

func _initialize():
	call_deferred("run")

func check(condition,label):
	if not condition:
		fails+=1
		printerr("FAIL ",label)

func shot(label):
	g.view.queue_redraw()
	await process_frame
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		var image=root.get_texture().get_image()
		print(label,": ",image.save_png(ProjectSettings.globalize_path("res://../.check/"+label+".png")))

func click(x,y):
	var event=InputEventMouseButton.new()
	event.button_index=MOUSE_BUTTON_LEFT
	event.pressed=true
	event.position=Vector2(x,y)
	g._input(event)
	event.pressed=false
	g._input(event)
	for i in 18:
		g._process(1.0/60)

func run():
	if not "--test" in OS.get_cmdline_user_args():
		quit(1)
		return
	g=load("res://main.tscn").instantiate()
	root.add_child(g)
	g.set_process(false)
	g.sound.enabled=false
	g.save_path="user://crust-test-"+str(OS.get_process_id())+".save"
	await shot("start")
	g.begin()
	g._process(.016)
	g.aim=Vector2i(1,0)
	g.aim_valid=true
	await shot("play")
	check(g.world.hits(Vector2i(0,0),0)==2,"soil hits")
	check(g.world.hits(Vector2i(1,0),0)==3,"ore hits")
	check(g.world.hits(Vector2i(1,0),1)==2,"upgraded ore hits")
	click(344,204)
	check(g.world.hits(Vector2i(1,0),0)==2 and g.mass()==0,"one click damages once")
	g.aim=Vector2i(1,0)
	g.aim_valid=true
	await shot("crack")
	g.save_game()
	g.world.damage.clear()
	g.load_game()
	check(g.world.hits(Vector2i(1,0),0)==2,"partial damage saved")
	click(344,204)
	click(344,204)
	check(g.world.cell(Vector2i(1,0))==WORLD.AIR and g.cargo[1]==1,"ore reward")
	g.act("grid")
	g.act("highlight")
	check(g.grid and not g.highlight,"toggle highlight and grid")
	g.act("grid")
	g.act("highlight")
	click(320,204)
	click(320,204)
	for i in 45:
		g._process(1.0/60)
	check(g.pos.y==1,"step into mine")
	g.cargo[0]=23
	check(not g.cut(Vector2i(0,1)) and g.mass()==24,"full pack")
	g.travel()
	check(g.by_post(),"recall")
	g.trade()
	check(g.mass()==0 and g.wallet==30,"trading")
	await shot("trade")
	g.buy(1)
	check(g.pack==1 and g.wallet==4,"upgrade")
	g.act("recall")
	check(g.pos.y==1,"return to depth")
	g.act("pause")
	await shot("menu")
	g.act("resume")
	g.pos=Vector2(.5,137)
	for j in range(120,138):
		for i in range(-3,4):
			if abs(i)<2 or j%5>2:
				g.world.clear_at(Vector2i(i,j))
	g.cam=Vector2(320,192)-g.pos*24
	g.aim=Vector2i(0,138)
	g.aim_valid=true
	g.duration=0
	g.torch()
	g.deepest=137
	await shot("cavern")
	g.save_game()
	g.pos=Vector2(-6.5,0)
	g.load_game()
	check(g.pos.y==137 and g.pack==1 and g.wallet==4 and g.world.lights.size()==1,"save overwrite and resume")
	g.world=WORLD.new()
	g.save_path=g.SAVE
	g.pos=g.START
	g.pack=0
	g.wallet=0
	g.pick=0
	g.deepest=0
	g.cargo.fill(0)
	var hits=0
	var trades=0
	for j in range(WORLD.BOTTOM):
		var p=Vector2i(0,j)
		if g.mass()>=WORLD.PACKS[g.pack]:
			g.travel()
			g.trade()
			g.buy(1)
			g.buy(0)
			g.act("recall")
			trades+=1
		while g.world.cell(p)!=WORLD.AIR:
			hits+=1
			if hits>250000:
				printerr("Stuck at ",p)
				quit(1)
				return
			g.cut(p)
		g.pos.y=j+1
		g.deepest=j+1
	check(g.world.cell(Vector2i(0,35000))==WORLD.MANTLE,"mantle boundary")
	check(g.world.can_stand(g.pos) and not g.world.can_stand(g.pos+Vector2(0,.05)),"end collision")
	g.deepest=34999
	g.cam=Vector2(320,192)-g.pos*24
	g.physics(.01)
	check(g.completed and g.mode=="end","completion")
	await shot("finish")
	print("TESTS  failures=",fails,"  strokes=",hits,"  trades=",trades,"  final pack=",g.pack,"  final tool=",g.pick)
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://crust-test-"+str(OS.get_process_id())+".save"))
	g.sound.silence()
	await create_timer(.15).timeout
	quit(1 if fails>0 else 0)

