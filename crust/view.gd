extends Node2D
const E=preload("res://earth.gd")
const SKY=preload("res://art/sky.png")
const PEAKS=preload("res://art/peaks.png")
const FOREST=preload("res://art/forest.png")
const STONE=preload("res://art/stone.png")
const ORE=preload("res://art/veins.png")
const SOD=preload("res://art/sod.png")
const PINE=[preload("res://art/pine0.png"),preload("res://art/pine1.png")]
const CAMP=preload("res://art/outpost.png")
const CART=preload("res://art/cart.png")
const MINER=preload("res://art/miner.png")
const GLOW=preload("res://art/halo.png")
const FONT=preload("res://art/Jersey10.ttf")
const PROP=preload("res://art/platform.png")
const DUNGEON=preload("res://art/tiny-dungeon.png")
const KEYS=preload("res://art/input-prompts-pixel-16.png")
const TOWN=preload("res://art/tiny-town.png")
const GOLD=Color("ffcc58")
const WHITE=Color("fff4d4")
const INK=Color("14152a")
const MID=Color("292940")
const PALE=Color("aac2c9")
const MINT=Color("82f1c3")
const RED=Color("ff896e")
const T=24
const GEM=["d89c6a","ff9850","cde6ff","ffcd44","65f9dc","eb98ff","ff6954","77baff"]
var game
var actions=[]
var cam:Vector2
var t:float
var w
var hover:Vector2
var hero:Vector2
var cfg:Dictionary
var is_title:bool

# Keep the HUD in screen space and the miner, world and block cursor in metres.
func ui_scale() -> float:
	return game.settings.scale_factor()

func pivot() -> Vector2:
	if game.mode=="play": return Vector2.ZERO
	if game.mode=="title": return Vector2(320,273)
	return Vector2(320,180)

func ui_point(point:Vector2) -> Vector2:
	return (point-pivot())/ui_scale()+pivot()

func overlay():
	draw_set_transform(pivot()*(1.0-ui_scale()),0,Vector2.ONE*ui_scale())

func key(action):
	return game.settings.binding(action)

func box(x,y,b,h,c):
	draw_rect(Rect2(roundf(x),roundf(y),b,h),c)

func text(x,y,s,size=16,c=WHITE,center=false,shadow=true):
	var at=Vector2(x,y).round()
	if center:
		at.x-=roundf(FONT.get_string_size(str(s),HORIZONTAL_ALIGNMENT_LEFT,-1,size).x*.5)
	if shadow:
		draw_string(FONT,at+Vector2(0,1),str(s),HORIZONTAL_ALIGNMENT_LEFT,-1,size,Color("100f22"))
	draw_string(FONT,at,str(s),HORIZONTAL_ALIGNMENT_LEFT,-1,size,c)

func panel(x,y,b,h,col=MID):
	box(x+2,y+2,b-4,h+1,Color("10101cc0"))
	box(x+2,y,b-4,h,INK)
	box(x,y+2,b,h-4,INK)
	box(x+2,y+2,b-4,h-4,col)
	box(x+3,y+2,b-6,1,col.lightened(.2))

func button(x,y,b,h,s,action,primary=false,enabled=true):
	var r=Rect2(x,y,b,h)
	var lit=r.has_point(hover) and enabled
	if enabled:
		actions.append([r,action])
	var color=Color("ffe29a") if lit else GOLD if primary else Color("395160") if enabled else Color("25273b")
	panel(x,y,b,h,color)
	box(x+2,y+h-5,b-4,3,color.darkened(.3))
	text(x+b*.5,y+h*.5+4,s,17 if h>=28 else 15,INK if lit or primary else WHITE if enabled else PALE,true,not(primary or lit))

func sprite(tex,x,y,col,row,size=16,scale_by=1):
	draw_texture_rect_region(tex,Rect2(x,y,size*scale_by,size*scale_by),Rect2(col*size,row*size,size,size))

func _draw():
	if not game:
		return
	actions.clear()
	w=game.world
	t=game.t
	cfg=game.settings.values
	hover=ui_point(get_local_mouse_position())
	is_title=game.mode=="title" or (game.mode=="settings" and game.menu.source=="title")
	cam=Vector2(308,192) if is_title else game.cam.round()
	hero=(cam+(game.START if is_title else game.pos)*T).round()
	if cam.y> -72:
		surface()
	else:
		box(0,0,640,360,INK)
	ground()
	draw_miner(is_title)
	for p in game.particles:
		var at=(p[0]*T+cam).round()
		box(at.x,at.y,3,2,Color(GEM[p[3]]))
	if game.mode=="title":
		title_screen()
	elif game.mode=="play":
		indicator()
		overlay()
		hud()
	else:
		box(0,0,640,360,Color("0b0d20ae"))
		overlay()
		match game.mode:
			"settings": game.menu.draw(self)
			"pause": pause_screen()
			"shop","bag": shop()
			"end": finished()
			"confirm":
				panel(165,117,310,126)
				text(320,148,"Start a new expedition?",24,GOLD,true)
				text(320,173,"Your current mine and gear will be reset.",16,WHITE,true)
				button(186,196,126,29,"Keep mine","pause",true)
				button(329,196,126,29,"Reset","yes")

func surface():
	var dy=roundf((cam.y-192)*.24)
	var pan=cam.x-308 if cfg.parallax else 0
	if not cfg.parallax:
		dy=0
	draw_texture(SKY,Vector2(0,dy*.2).round())
	draw_texture(PEAKS,Vector2(clampf(-192+pan*.035,-384,0),dy).round())
	draw_texture(FOREST,Vector2(clampf(-192+pan*.095,-384,0),dy*1.8).round())
	# Layers of nearer evergreen trees, with different silhouettes on each ridge.
	var near_x=floori(-cam.x/T)
	for x in range(near_x-4,near_x+32):
		if absi(x)<10 and x not in [-9,8,6,9]:
			continue
		if absi(x)>=10 and posmod(x,3)!=0:
			continue
		var h=74+posmod(x*3571,77)
		if x in [6,8]:
			h=74 if x==6 else 117
		var px=cam.x+x*T
		var py=cam.y+E.ground(x)*T
		draw_texture_rect(PINE[posmod(x,2)],Rect2(px-42,py-h+6,roundi(h*.64),h),false)
	for i in game.settings.particle_count(26):
		var x=fposmod(11*i*i+t*(3+i%4)+pan*.3,640)
		var y=cam.y-13-i*4+sin(t*1.7+i*12)*5
		box(x,y,2,1,Color("fff39cb0"))
	var base=cam+Vector2(-231,-112)
	for i in game.settings.particle_count(8):
		var v=fposmod(t*.33+i*.134,1)
		box(base.x+36+sin(v*5+i)*4+v*25,base.y-v*45,6+v*10,5+v*6,Color(1,.97,.84,.33*(1-v)))
	draw_texture(CAMP,base)
	if cfg.glow:
		for x in [16,134]:
			draw_texture(GLOW,base+Vector2(x-48,19),Color(1,.85,.7,.53+.15*sin(t*4)))
	for x in [71,98,125]:
		box(cam.x+x,cam.y-5,28,3,Color("473037"))
		box(cam.x+x,cam.y-5,28,1,Color("ae8460"))
	draw_texture(CART,cam+Vector2(82,-51))
	for x in [-11,9,13,-17]:
		sprite(TOWN,cam.x+x*T,cam.y+E.ground(x)*T-15,6,1,16)
	# A short timber fence and wild grasses at the edge of camp.
	for x in [-84,-65,-46,46,65]:
		var a=cam.x+x
		box(a,cam.y-14,20,3,Color("673b32"))
		box(a,cam.y-13,20,1,Color("ca8a4e"))
		box(a,cam.y-20,5,22,Color("582d2a"))
		box(a+1,cam.y-19,3,21,Color("ab6438"))
		box(a+1,cam.y-20,3,2,Color("f5b65b"))

func ground():
	var start=Vector2i((-cam/T).floor())
	var region=E.level(maxi(start.y,0))
	var lamp_locs=[]
	for p in w.lights:
		if (p-start).length()<36:
			lamp_locs.append(p)
	for j in range(start.y,start.y+17):
		region=E.level(j)
		for i in range(start.x,start.x+29):
			var p=Vector2i(i,j)
			var kind=w.cell(p)
			if j<E.ground(i) and kind==E.AIR:
				continue
			var loc=cam+Vector2(p)*T
			var dest=Rect2(loc,Vector2(T,T))
			var sub=Rect2(posmod(i,8)*T,region*192+posmod(j,8)*T,T,T)
			var d=hero.distance_to(loc+Vector2(12,12))/24
			var brightness=clampf(1.05-(j-E.ground(i))*.105,.10,1.0)
			if is_title:
				brightness=clampf(1-j*.095,.33,1)
			else:
				brightness=maxf(brightness,clampf(1.3-d*(.127 if game.lamp else .41),.075,1))
			for hit in lamp_locs:
				brightness=maxf(brightness,clampf(1.3-hit.distance_to(p)*.187,.12,1.0))
			if not is_title and j>0:
				brightness=clampf(brightness*(cfg.brightness*.01),.04,1.0)
			var tint=Color(.065,.07,.14).lerp(Color.WHITE,brightness)
			if j>=E.BOTTOM:
				box(loc.x,loc.y,T,T,Color("50152b"))
				for a in range(0,T,3):
					var v=roundi(3+2.0*sin(a*.35+t*2.5+i*8))
					box(loc.x+a,loc.y,3,10+v,Color("952031"))
					box(loc.x+a,loc.y,3,v+4,Color("fb622a"))
					box(loc.x+a,loc.y,3,v,Color("ffce4c"))
				continue
			if kind==E.AIR:
				draw_texture_rect_region(STONE,dest,sub,Color(.27,.25,.37)*tint)
				if not w.edits.has(p) and j>1:
					var key=posmod(17*i+j*11,31)
					if w.cell(p+Vector2i.DOWN)>=0 and key%3==0:
						var glow=Color(GEM[clampi(region+1,2,7)])
						for b in 5:
							var h=4+posmod(b*7+i*19+j,10)
							var ox=loc.x+3+b*4
							var oy=loc.y+24-h
							box(ox,oy,4,h,glow.darkened(.57))
							box(ox+1,oy-2,2,h-1,glow.darkened(.27))
							box(ox+1,oy-2,1,3,glow.lightened(.3))
						if cfg.glow:
							draw_texture(GLOW,loc-Vector2(36,30),Color(glow,.5))
					if cfg.particles and key%5==0:
						var v=loc+Vector2(8+sin(t+i)*5,10+cos(t*1.3+j)*5)
						box(v.x,v.y,2,1,Color("ffdc85b2"))
				if w.cell(p+Vector2i.UP)!=E.AIR:
					box(loc.x,loc.y,24,5,Color("0a091861"))
					if (p.x*19+p.y)%3==0:
						for k in 4:
							box(loc.x+3+k*2,loc.y,2,13-k*3,Color("2c1d31")*tint)
				if j>6 and w.cell(p+Vector2i.DOWN)>=0 and not w.edits.has(p) and posmod(j*9+i*41,19)==0:
					sprite(DUNGEON,loc.x+4,loc.y+8,8,5)
				continue
			draw_texture_rect_region(STONE,dest,sub,tint)
			if j==E.ground(i) and kind!=E.FOUNDATION:
				draw_texture_rect_region(SOD,Rect2(loc.x,loc.y-23,24,56),Rect2(posmod(i,8)*24,0,24,56),tint)
			elif w.cell(p+Vector2i.UP)==E.AIR:
				box(loc.x,loc.y,24,2,Color(1,.78,.56,.25*brightness))
			if kind==E.FOUNDATION:
				box(loc.x,loc.y,24,5,Color("563438"))
				box(loc.x,loc.y,24,2,Color("d4975b"))
				box(loc.x+2,loc.y+2,2,2,INK)
			if w.cell(p+Vector2i.LEFT)==E.AIR:
				box(loc.x,loc.y,2,T,Color("f8be7336"))
			if w.cell(p+Vector2i.RIGHT)==E.AIR:
				box(loc.x+T-2,loc.y,2,T,Color("120d2038"))
			if w.cell(p+Vector2i.DOWN)==E.AIR:
				box(loc.x,loc.y+T-3,T,3,Color("110d217a"))
			if kind>0:
				draw_texture_rect_region(ORE,dest,Rect2(posmod(i*3+j,4)*T,(kind-1)*T,T,T),tint.lightened(.07))
				if cfg.sparkle and brightness>.38 and sin(i*73+j*27+t*2.2)>.969:
					box(loc.x+4,loc.y+6,7,1,WHITE)
					box(loc.x+7,loc.y+3,1,7,WHITE)
			if game.grid and game.mode=="play":
				draw_rect(dest,Color(1,.96,.86,.19),false,1)
			if w.damage.has(p):
				cracks(loc,float(w.damage[p])/w.durability(p))
	for l in lamp_locs:
		var xy=cam+Vector2(l)*24
		box(xy.x+10,xy.y+6,4,13,Color("8d4d34"))
		box(xy.x+9,xy.y+4,6,6,GOLD)
		box(xy.x+11,xy.y+3,3,4,WHITE)
		if cfg.glow:
			draw_texture(GLOW,xy-Vector2(36,41))
	if cfg.glow and game.lamp and game.pos.y>3 and not is_title:
		draw_texture(GLOW,hero-Vector2(43,81),Color(1,.83,.57,.22))

func cracks(v:Vector2,ratio:float):
	var branches=[[12,11,8,8,9,4,5,0],[12,11,17,10,19,6,23,6],[12,11,11,15,15,18,12,23],[10,13,7,15,4,14,0,17],[17,10,16,14,20,15,22,20],[8,8,3,9,0,4,0,2]]
	for j in range(mini(6,1+ceili(ratio*5))):
		var b=branches[j]
		for i in range(0,6,2):
			draw_line(v+Vector2(b[i],b[i+1]),v+Vector2(b[i+2],b[i+3]),Color("180f23"),1.5)

func draw_miner(title):
	var dir=1 if title else game.face
	var frame=0
	if not title and not game.grounded:
		frame=6 if game.velocity.y<0 else 7
	elif not title and absf(game.velocity.x)>.6:
		frame=2+int(t*11)%4
	else:
		frame=int(t*1.6)%2
	draw_set_transform(hero,0,Vector2(dir,1))
	draw_texture_rect_region(MINER,Rect2(-20,-48,40,48),Rect2(frame*40,0,40,48))
	var angle=.31+.075*sin(t*2)
	if game.mining and not title:
		var diff=Vector2(game.locked_tile)+Vector2(.5,.5)-game.pos+Vector2(0,.9)
		angle=atan2(diff.y,absf(diff.x))+.8-1.65*(1-game.swing)
	draw_set_transform(hero+Vector2(dir*8,-19),angle*dir,Vector2(dir,1))
	pickaxe(game.pick)
	draw_set_transform(Vector2.ZERO)

func pickaxe(rank):
	var metal=Color(["b5c4d0","d5e1ef","f5a662","e5c375","60e8ee","ab87e8","f67357","ffde61"][rank])
	for i in range(-5,14):
		box(i,-i,4,4,INK)
		box(i+1,-i+1,2,2,Color("f4ae56"))
	draw_colored_polygon(PackedVector2Array([Vector2(0,-18),Vector2(7,-20),Vector2(14,-18),Vector2(20,-12),Vector2(23,-4),Vector2(22,0),Vector2(15,-9),Vector2(6,-15)]),INK)
	draw_colored_polygon(PackedVector2Array([Vector2(3,-18),Vector2(8,-19),Vector2(14,-17),Vector2(19,-12),Vector2(22,-4),Vector2(15,-11),Vector2(7,-16)]),metal)
	box(8,-19,5,1,WHITE)
	box(10,-14,5,4,Color("704733"))
	box(11,-14,4,2,GOLD)

func indicator():
	var p=game.locked_tile if game.mining else game.aim
	if not game.highlight or w.cell(p)<0:
		return
	var r=Rect2(cam+Vector2(p)*24,Vector2(24,24))
	var color=GOLD if game.aim_valid or game.mining else Color("df8b78")
	draw_rect(r,Color(color,.14),true)
	draw_rect(r,color,false,1)
	for x in [0,1]:
		for y in [0,1]:
			var v=r.position+Vector2(24*x,24*y)
			box(v.x-5*x,v.y-2*y,5,2,color)
			box(v.x-2*x,v.y-5*y,2,5,color)
	var kind=w.cell(p)
	var item=E.LOOT[kind] if kind else E.STRATA[E.level(p.y)]
	var hits=w.hits(p,game.pick)
	var label=item+"   "+(str(hits)+(" hit" if hits==1 else " hits") if color==GOLD else "Too far")
	var b=FONT.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x+16
	var scale_ui=ui_scale()
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE*scale_ui)
	var center=clampf(r.get_center().x/scale_ui,b/2+3,637/scale_ui-b/2)
	var y=clampf((r.position.y/scale_ui-26) if r.position.y<hero.y-32 else (r.end.y/scale_ui+5),53,360/scale_ui-66)
	panel(center-b*.5,y,b,20,Color("191a2a"))
	text(center,y+14,label,15,color,true)

func title_screen():
	for i in 84:
		box(0,192+2*i,640,2,Color(.035,.024,.095,minf(.87,i*.017)))
	for a in [Vector2(-3,0),Vector2(3,0),Vector2(0,-3),Vector2(0,7),Vector2(-3,4),Vector2(3,4)]:
		text(320+a.x,79+a.y,"STRATA",97,INK,true,false)
	text(320,84,"STRATA",97,Color("7c382a"),true,false)
	text(320,81,"STRATA",97,Color("cf7438"),true,false)
	text(320,78,"STRATA",97,Color("ffdb77"),true,false)
	text(320,75,"STRATA",97,Color("fff2bf"),true,false)
	panel(226,93,188,23,INK)
	text(320,109,"C R U S T   E X P E D I T I O N",15,GOLD,true)
	overlay()
	text(320,232,"35,000 meters to the mantle",24,WHITE,true)
	text(320,252,"One block per meter. Dig your own route.",16,Color("edd6b8"),true)
	button(176,268,174,36,"Resume expedition" if game.has_save else "Start digging","play",true)
	button(356,268,108,36,"Settings","settings")
	text(320,325,"Enter to play    /    F11 fullscreen",15,PALE,true)

func hud():
	var width=roundi(640/ui_scale())
	var height=roundi(360/ui_scale())
	var cx=roundf(width/2.0)
	panel(10,9,144,40)
	sprite(PROP,17,17,9,3,18)
	text(40,27,str(maxi(0,floori(game.pos.y)))+" m",21,WHITE)
	text(40,41,E.STRATA[E.level(int(game.pos.y))],14,PALE)
	var tier=E.level(game.deepest)
	var end=E.TOPS[tier+1] if tier<7 else E.BOTTOM
	var goal=E.STRATA[tier+1] if tier<7 else "Moho"
	var ratio=clampf((game.deepest-E.TOPS[tier])/float(end-E.TOPS[tier]),0,1)
	panel(cx-85,9,170,30)
	text(cx,25,goal+"   /   "+str(end)+" m",16,WHITE,true)
	box(cx-75,29,150,4,INK)
	box(cx-75,29,roundi(150*ratio),4,GOLD)
	var n=game.mass()
	var cap=E.PACKS[game.pack]
	var x=width-165
	panel(x,9,155,40)
	sprite(TOWN,x+6,13,9,7)
	text(x+26,26,str(game.wallet),16,GOLD)
	var load_text=("Pack " if cap<1000 else "")+str(n)+"/"+str(cap)
	text(x+145-FONT.get_string_size(load_text,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x,26,load_text,15,WHITE)
	box(x+9,34,137,6,INK)
	box(x+10,35,roundi(135.0*n/cap),4,RED if n==cap else MINT)
	actions.append([Rect2(x,9,155,40),"resume_bag"])
	if cfg.fps_counter:
		panel(10,53,61,20,INK)
		text(40,67,str(Engine.get_frames_per_second())+" FPS",14,MINT,true)
	if game.by_post():
		panel(cx-72,67,144,23)
		text(cx,83,key("trade")+"   Trade and upgrade",16,GOLD,true)
	if game.duration>0:
		var wide=FONT.get_string_size(game.message,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x+22
		panel(cx-wide*.5,height-91,wide,25,INK)
		text(cx,height-74,game.message,17,GOLD,true)
	var hint=key("recall")+"   Visit camp    "+key("backpack")+"   Pack    H   Controls"
	if n==cap:
		hint="Pack full   /   "+key("recall")+"   Return to camp"
	elif game.by_post() and game.return_point!=game.START:
		hint=key("trade")+"   Sell and upgrade     "+key("recall")+"   Back to dig"
	elif game.lifetime<5:
		hint="Left click   Mine     "+key("left")+" "+key("right")+"   Walk     "+key("jump")+"   Jump"
	elif game.pos.y>4:
		hint=key("recall")+"   Camp     "+key("torch")+"   Lantern     "+key("backpack")+"   Pack     H   Help"
	panel(10,height-43,142,34)
	draw_set_transform(Vector2(24,height-21)*ui_scale(),0,Vector2(.72,.72)*ui_scale())
	pickaxe(game.pick)
	overlay()
	text(49,height-28,E.PICKS[game.pick],15,WHITE)
	text(49,height-16,str(E.STRENGTH[game.pick])+" power",13,GOLD)
	if cfg.hints or n==cap:
		var bar=mini(312,width-248)
		var left=maxi(160,cx-bar/2)
		panel(left,height-37,bar,26,INK)
		text(left+bar*.5,height-19,hint,15 if width<560 else 16,WHITE,true)
	button(width-80,height-37,70,26,"     Menu","pause")
	sprite(KEYS,width-72,height-32,17,0)

func pause_screen():
	panel(118,41,404,278)
	text(320,68,"Expedition paused",32,GOLD,true)
	text(320,90,"Best depth    "+str(game.deepest)+" / 35,000 m",17,MINT,true)
	var rows=[["Left click","One strike. Hold to repeat." if cfg.hold else "One strike per click"],["Right click","Place a block of spoil"],[key("left")+" / "+key("right")+"    "+key("jump"),"Walk and jump"],[key("backpack")+"    "+key("trade"),"Pack and trading post"],[key("recall"),"Camp or return to your dig"],[key("torch")+"    "+key("lamp"),"Place lantern or toggle headlamp"]]
	for i in rows.size():
		text(148,116+i*17,rows[i][0],16,GOLD)
		text(258,116+i*17,rows[i][1],16,WHITE)
	button(136,216,139,26,"G  Highlight "+("on" if game.highlight else "off"),"highlight")
	button(280,216,95,26,"V  Grid "+("on" if game.grid else "off"),"grid")
	button(380,216,124,26,"Settings","settings")
	button(136,250,114,31,"Resume","resume",true)
	button(255,250,130,31,"New expedition","reset")
	button(390,250,114,31,"Save & quit","quit")
	text(320,306,"F11   Fullscreen     /     Audio by elevenlabs.io",15,PALE,true)

func shop():
	var at=game.mode=="shop"
	panel(71,41,498,278)
	text(320,66,"Trading post" if at else "Backpack",31,GOLD,true)
	var info=game.message if game.duration>0 else "Choose an upgrade" if at else key("recall")+"   Visit camp to sell your haul"
	text(320,86,info,16,MINT,true)
	text(110,112,"Coins    "+str(game.wallet),18,GOLD)
	text(251,112,"Load    "+str(game.mass())+"/"+str(E.PACKS[game.pack]),18,WHITE)
	text(421,112,"Sale    "+str(game.value()),18,WHITE)
	if not at:
		for i in 8:
			var x=106+221*(i%2)
			var y=125+32*floori(i/2.0)
			panel(x,y,207,29,INK)
			var rect=Rect2(x+4,y+2,24,24)
			draw_texture_rect_region(ORE if i else STONE,rect,Rect2(0,24*maxi(0,i-1),24,24))
			text(x+36,y+20,E.LOOT[i],17,Color(GEM[i]))
			text(x+155,y+20,str(game.cargo[i]),17,WHITE,true)
		button(108,271,200,33,"Back to mine","resume")
		button(331,271,200,33,"Visit camp","shop" if game.by_post() else "recall",true)
		return
	for i in 2:
		var x=96+i*230
		var rank=(game.pick if i==0 else game.pack)+1
		var maxed=rank==E.PICKS.size()
		var idx=mini(rank,E.PICKS.size()-1)
		var cost=E.PICKS_COST[idx] if i==0 else E.PACK_COST[idx]
		var unlocked=game.deepest>=E.GATES[idx]
		var affordable=game.wallet>=cost
		var name_gear=E.PICKS[idx] if i==0 else "Backpack "+str(idx+1)
		panel(x,128,216,119,INK)
		text(x+108,152,name_gear,22,GOLD,true)
		var change="Power   %s  >  %s" % [E.STRENGTH[game.pick],E.STRENGTH[idx]] if i==0 else "Capacity   %s  >  %s" % [E.PACKS[game.pack],E.PACKS[idx]]
		text(x+108,174,change,17,WHITE,true)
		text(x+108,192,"Fully upgraded" if maxed else "Unlock at "+str(E.GATES[idx])+" m" if not unlocked else str(cost)+" coins",16,MINT if unlocked else RED,true)
		button(x+10,202,196,32,"Max level" if maxed else "Locked" if not unlocked else "Need "+str(cost-game.wallet)+" coins" if not affordable else str(i+1)+"    Buy upgrade","pick" if i==0 else "pack",affordable and unlocked and not maxed,affordable and unlocked and not maxed)
	button(109,269,195,34,"Stay at camp","resume")
	button(331,269,195,34,key("recall")+"    Back to dig","recall",true)

func finished():
	panel(111,77,418,206)
	text(320,106,"C R U S T   C R O S S E D",19,MINT,true)
	text(320,146,"35,000 m",48,GOLD,true)
	text(320,172,"You reached the Moho, the boundary of the mantle.",16,WHITE,true)
	text(320,195,str(game.lifetime)+" blocks mined    /    "+str(game.sold)+" sold",17,PALE,true)
	text(320,217,"The mantle is sealed for this expedition.",16,WHITE,true)
	button(219,233,202,32,"Keep exploring","resume",true)
