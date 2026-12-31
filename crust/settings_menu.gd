extends RefCounted

# Coordinates match the same 640 x 360 drawing grid used by view.gd.
const LABELS = {
	"master":"Master volume","ambience":"Outdoor ambience","mining":"Mining & building",
	"footsteps":"Footsteps","trading":"Trading post","interface_volume":"Menu sounds",
	"muted":"Mute all audio","mute_unfocused":"Mute in background",
	"fullscreen":"Display mode","resolution":"Resolution","ui_scale":"UI scale",
	"vsync":"Vertical sync","fps_cap":"Frame limit","fps_counter":"Show FPS",
	"preset":"Quality preset","brightness":"Cave brightness","particles":"Particles",
	"parallax":"Background parallax","glow":"Light bloom","sparkle":"Ore glints",
	"highlight":"Block highlight","grid":"Block grid","hints":"Control hints",
	"hold":"Hold to repeat strikes","step_up":"Auto step up","smooth":"Camera smoothing",
	"left":"Move left","right":"Move right","jump":"Jump","backpack":"Backpack",
	"trade":"Trade","recall":"Return to camp / mine","torch":"Place lantern","lamp":"Headlamp"
}
const HINTS = {
	"resolution":"Up to 4K. Oversized windows fit your screen.",
	"ui_scale":"Resize the HUD and menus without zooming the world.",
	"vsync":"Sync frames to your display to reduce tearing.",
	"fps_cap":"Vertical sync can limit the effective frame rate.",
	"brightness":"Adjust underground visibility without changing the HUD.",
	"preset":"Change particles, parallax, light bloom and ore glints together.",
	"highlight":"Show the targeted block and hits remaining. Shortcut G.",
	"grid":"Outline each block in the ground. Shortcut V.",
	"step_up":"Climb single blocks automatically while walking.",
	"hold":"Turn off for exactly one strike per click.",
	"smooth":"Ease the camera into position as you walk and fall."
}
const ROW_TOP=106
const TAB_X=98
const TAB_W=89
const SLIDER_X=285
const SLIDER_LENGTH=182
const RESET=Rect2(99,285,128,25)
const DONE=Rect2(441,285,100,25)
var prefs
var owner
var source="title"
var tab=0
var focus=0
var dragging=""
var rebinding=""
var choosing=""
var selection=0
var error=""
var key_mode=false

func open(game):
	owner=game
	prefs=game.settings
	source=game.mode
	switch_tab(0)
	owner.change_mode("settings")
	owner.sound.play("ui")

func close():
	prefs.save()
	owner.sound.play("ui")
	owner.change_mode(source)

func switch_tab(which):
	tab=posmod(which,5)
	focus=0
	dragging=""
	choosing=""
	rebinding=""
	error=""

func rows():
	return prefs.ROWS[tab]

func spacing():
	return 20 if rows().size()==8 else 26

func index_at(p:Vector2):
	if p.x<97 or p.x>543 or p.y<ROW_TOP:
		return -1
	var n=floori((p.y-ROW_TOP)/spacing())
	return n if n<rows().size() else -1

func slider_value(key:String,x:float):
	var ratio=clampf((x-SLIDER_X)/SLIDER_LENGTH,0,1)
	prefs.change(key,roundi(lerpf(prefs.minimum(key),prefs.maximum(key),ratio)))

func end_drag():
	if dragging!="":
		owner.sound.preview(dragging)
		dragging=""
		prefs.save()

func activate(key:String,delta:int=0):
	var v=prefs.values
	if key in prefs.ROWS[4]:
		rebinding=key
		error=""
	elif prefs.slider(key):
		prefs.change(key,v[key]+delta*5)
		owner.sound.preview(key)
		prefs.save()
		return
	elif key!="preset" and v[key] is bool:
		prefs.change(key,not v[key])
	elif delta:
		var old=prefs.profile() if key=="preset" else v[key]
		prefs.change(key,posmod(old+delta,prefs.maximum(key)+1))
	else:
		choosing=key
		selection=mini(prefs.profile(),2) if key=="preset" else v[key]
	if choosing=="" and rebinding=="":
		prefs.save()
	owner.sound.play("ui")

func select_option(i:int):
	prefs.change(choosing,i)
	choosing=""
	prefs.save()
	owner.sound.play("ui")

func popup_top() -> int:
	return 180-((prefs.maximum(choosing)+1)*23+29)/2

func handle(event):
	if event is InputEventMouseMotion:
		key_mode=false
		var p=owner.view.ui_point(event.position/owner.scale)
		if dragging!="":
			slider_value(dragging,p.x)
		elif choosing!="":
			var index=floori((p.y-popup_top()-27)/23)
			if p.x>=221 and p.x<419 and index>=0 and index<=prefs.maximum(choosing):
				selection=index
		elif rebinding=="" and index_at(p)>=0:
			focus=index_at(p)
	elif event is InputEventMouseButton:
		if not event.pressed:
			if event.button_index==MOUSE_BUTTON_LEFT:
				end_drag()
			return
		key_mode=false
		var p=owner.view.ui_point(event.position/owner.scale)
		if rebinding!="":
			rebinding=""
			error=""
			return
		if choosing!="":
			var i=floori((p.y-popup_top()-27)/23)
			if event.button_index==MOUSE_BUTTON_LEFT and p.x>=221 and p.x<419 and i>=0 and i<=prefs.maximum(choosing):
				select_option(i)
			else:
				choosing=""
			return
		var index=index_at(p)
		if event.button_index in [MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_WHEEL_UP]:
			if index>=0 and tab!=4:
				focus=index
				activate(rows()[index],1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else -1)
			return
		if event.button_index!=MOUSE_BUTTON_LEFT:
			return
		if DONE.has_point(p):
			close()
		elif RESET.has_point(p):
			prefs.reset_tab(tab)
			prefs.save()
			owner.sound.play("ui")
		elif Rect2(TAB_X,76,5*TAB_W,25).has_point(p):
			switch_tab(floori((p.x-TAB_X)/TAB_W))
			owner.sound.play("ui")
		elif index>=0:
			focus=index
			var key=rows()[focus]
			if prefs.slider(key):
				if p.x>=SLIDER_X-10:
					dragging=key
					slider_value(key,p.x)
				else:
					owner.sound.preview(key)
			else:
				activate(key,-1 if p.x>=281 and p.x<312 else 1 if p.x>=505 else 0)
	elif event is InputEventKey and event.pressed:
		var k=event.keycode
		if event.echo and k not in [KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT]:
			return
		key_mode=true
		if rebinding!="":
			if k==KEY_ESCAPE:
				rebinding=""
				error=""
			elif prefs.valid_binding(k):
				prefs.change(rebinding,k)
				prefs.save()
				rebinding=""
				error=""
				owner.sound.play("ui")
			else:
				error="Choose a letter, number or Space. G, H, V, 1 and 2 are reserved."
			return
		if choosing!="":
			match k:
				KEY_UP,KEY_DOWN: selection=posmod(selection+(1 if k==KEY_DOWN else -1),prefs.maximum(choosing)+1)
				KEY_ENTER,KEY_KP_ENTER,KEY_SPACE: select_option(selection)
				KEY_ESCAPE: choosing=""
			return
		end_drag()
		match k:
			KEY_TAB: switch_tab(tab+(-1 if event.shift_pressed else 1))
			KEY_UP,KEY_DOWN: focus=posmod(focus+(1 if k==KEY_DOWN else -1),rows().size())
			KEY_LEFT,KEY_RIGHT:
				if tab!=4: activate(rows()[focus],1 if k==KEY_RIGHT else -1)
			KEY_ENTER,KEY_KP_ENTER,KEY_SPACE: activate(rows()[focus])
			KEY_ESCAPE: close()
			KEY_F11: activate("fullscreen")

func draw(v):
	var cfg=prefs.values
	var x=83
	v.panel(x,42,474,276)
	# Pixel mixer glyph and tab strip.
	for j in 3:
		var px=x+18+j*6
		v.box(px,53,2,14,v.GOLD)
		v.box(px-1,55+[6,0,3][j],4,4,v.GOLD)
	v.text(126,68,"Settings",27,v.WHITE)
	v.text(394,64,"Tab   Switch     Esc   Back",15,v.PALE)
	for i in 5:
		var left=TAB_X+i*TAB_W
		var over=Rect2(left,76,TAB_W,25).has_point(v.hover)
		v.box(left,77,TAB_W-2,23,v.GOLD if i==tab else Color("445068") if over else v.INK)
		v.text(left+43,93,prefs.TABS[i],17,v.INK if i==tab else v.PALE,true,i!=tab)
	var i=0
	for key in rows():
		var top=ROW_TOP+i*spacing()
		var y=top+spacing()/2
		var active=(focus==i and (key_mode or index_at(v.hover)==i)) or key==dragging or key==rebinding
		if active or i%2==0:
			v.box(98,top,443,spacing()-1,Color("41465b") if active else Color("232338"))
		if active: v.box(98,top,2,spacing()-1,v.GOLD)
		v.text(108,y+5,LABELS[key],16,v.GOLD if active else v.WHITE)
		if prefs.slider(key):
			var level=cfg[key]
			var amount=roundi(SLIDER_LENGTH*inverse_lerp(prefs.minimum(key),prefs.maximum(key),level))
			var tone=v.GOLD if key=="master" or active else v.MINT
			v.box(SLIDER_X,y-3,SLIDER_LENGTH,6,v.INK)
			v.box(SLIDER_X,y-2,amount,4,tone)
			v.box(SLIDER_X+amount-4,y-7,9,14,v.INK)
			v.box(SLIDER_X+amount-3,y-6,7,12,tone)
			v.box(SLIDER_X+amount-3,y-6,7,2,v.WHITE)
			v.text(506,y+5,str(level)+"%",16,tone,true)
		elif tab==4:
			var name="Press a key" if key==rebinding else prefs.binding(key)
			v.box(405,y-8,123,16,v.INK)
			v.text(467,y+5,name,16,v.GOLD if key==rebinding else v.MINT,true)
		elif key!="preset" and cfg[key] is bool:
			var on=cfg[key]
			var desc=("Fullscreen" if on else "Windowed") if key=="fullscreen" else ("On" if on else "Off")
			v.text(462 if key=="fullscreen" else 478,y+5,desc,16,v.MINT if on else v.PALE,true)
			v.box(501,y-6,27,12,v.MINT if on else Color("14152a"))
			v.box(516 if on else 503,y-4,10,8,v.INK if on else v.PALE)
		else:
			var val=prefs.profile() if key=="preset" else cfg[key]
			v.text(295,y+5,"<",18,v.GOLD,true)
			v.text(516,y+5,">",18,v.GOLD,true)
			v.text(406,y+5,prefs.option(key,val),17,v.MINT,true)
		i+=1
	var help=["Drag a slider to adjust. Click a label to preview.","Choose your output size. The game keeps its 16:9 view.","Use a preset or adjust individual effects.","Customize your expedition.","Select an action to change its key. Used keys swap."][tab]
	help=HINTS.get(rows()[focus],help)
	if rebinding!="": help="Press a new key or Esc to cancel."
	if error!="": help=error
	if prefs.save_failed: help="Could not save settings to disk. Changes apply this session."
	v.text(320,278,help,15,v.RED if error!="" or prefs.save_failed else v.PALE,true)
	v.button(99,285,128,25,"Reset this tab","unused")
	v.button(441,285,100,25,"Done","unused",true)
	if choosing!="":
		var y=popup_top()
		v.box(82,42,476,278,Color("0d1021cf"))
		v.panel(215,y,210,33+23*(prefs.maximum(choosing)+1))
		v.text(320,y+19,LABELS[choosing],18,v.GOLD,true)
		for item in prefs.maximum(choosing)+1:
			var top=y+27+23*item
			if selection==item: v.box(222,top,196,22,v.GOLD)
			v.text(320,top+16,prefs.option(choosing,item),17,v.INK if selection==item else v.WHITE,true,selection!=item)
