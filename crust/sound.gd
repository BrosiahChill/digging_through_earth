extends Node

const BUSES = {
	"master":&"Strata", "ambience":&"Strata Ambience", "mining":&"Strata Mining",
	"footsteps":&"Strata Footsteps", "trading":&"Strata Trading", "interface_volume":&"Strata UI"
}
const GARDEN = preload("res://sfx/garden.mp3")
const STEP = preload("res://sfx/footsteps.mp3")
const ROCK = preload("res://sfx/pebbles.mp3")
const CLIPS = {
	"dig":preload("res://sfx/spade.mp3"), "chip":STEP, "step":STEP,
	"rock":ROCK, "find":ROCK, "dump":preload("res://sfx/unload.mp3"), "ui":ROCK, "garden":GARDEN
}
const GROUP = {"dig":"mining", "chip":"mining", "step":"footsteps", "rock":"trading",
	"find":"mining","dump":"trading", "ui":"interface_volume", "garden":"ambience"}
const GAIN = {"dig":-7, "chip":-14, "step":-14, "rock":-12, "find":-12, "dump":-12, "ui":-20, "garden":-22}
const SAMPLE = {"master":"ui", "ambience":"garden", "mining":"dig", "footsteps":"step",
	"trading":"rock", "interface_volume":"ui"}
var levels := {}
var focused := true
var mute_unfocused := true
var enabled := true:
	set(value):
		enabled=value
		_sync_mute()
var bed := AudioStreamPlayer.new()
var sampler := AudioStreamPlayer.new()
var fade:Tween
var channels := []
var cursor := 0
var serials := [0,0,0,0,0,0,0]

func configure(values:Dictionary):
	for key in BUSES:
		levels[key]=clampi(int(values.get(key,100)),0,100)
	mute_unfocused=values.get("mute_unfocused",true)
	enabled=not values.get("muted",false)
	if is_node_ready():
		_apply_levels()

func focus_changed(value:bool):
	focused=value
	_sync_mute()

func _sync_mute():
	var index=AudioServer.get_bus_index(BUSES.master)
	if index>=0:
		AudioServer.set_bus_mute(index,not enabled or (mute_unfocused and not focused) or levels.get("master",100)==0)

func _apply_levels():
	for key in BUSES:
		var index=AudioServer.get_bus_index(BUSES[key])
		var level:int=levels.get(key,100)
		AudioServer.set_bus_volume_db(index,linear_to_db(level/100.0) if level else -80.0)
		if key!="master":
			AudioServer.set_bus_mute(index,level==0)

func silence():
	if fade:
		fade.kill()
	sampler.stop()
	sampler.stream=null
	bed.stop()
	bed.stream=null
	for player in channels:
		player.stop()
		player.stream=null

func _ready():
	for key in BUSES:
		var index=AudioServer.get_bus_index(BUSES[key])
		if index<0:
			index=AudioServer.bus_count
			AudioServer.add_bus()
			AudioServer.set_bus_name(index,BUSES[key])
		AudioServer.set_bus_send(index,&"Master" if key=="master" else BUSES.master)
	_apply_levels()
	_sync_mute()
	add_child(sampler)
	var track = GARDEN.duplicate()
	track.loop=true
	bed.bus=BUSES.ambience
	bed.stream=track
	add_child(bed)
	bed.volume_db=-24
	if DisplayServer.get_name()!="headless":
		bed.play()
	for i in 7:
		var p=AudioStreamPlayer.new()
		add_child(p)
		channels.append(p)

func update(depth:float,quiet:bool):
	bed.stream_paused=not enabled or depth>16
	bed.volume_db=-22-clampf(depth*4,0.0,56.0)-(8 if quiet else 0)

func preview(key:String):
	if not enabled or not SAMPLE.has(key):
		return
	if fade:
		fade.kill()
	var clip:String=SAMPLE[key]
	sampler.bus=BUSES[key]
	sampler.stream=CLIPS[clip]
	sampler.volume_db=GAIN[clip]
	sampler.pitch_scale=1.65 if clip=="ui" else 1.0
	sampler.play(2.0 if clip=="garden" else 0.0)
	var duration:float={"garden":1.4,"dig":.6,"step":.45,"rock":.45}.get(clip,.1)
	fade=create_tween()
	fade.tween_interval(duration*.75)
	fade.tween_property(sampler,"volume_db",-60.0,duration*.25)
	fade.tween_callback(sampler.stop)

func play(key:String):
	if not enabled:
		return
	cursor=(cursor+1)%channels.size()
	var slot=cursor
	serials[slot]+=1
	var serial=serials[slot]
	var p=channels[slot]
	p.bus=BUSES[GROUP[key]]
	p.stream=CLIPS[key]
	p.volume_db=GAIN[key]
	p.pitch_scale=1.65 if key=="ui" else randf_range(.9,1.05)
	var stride:float={"dig":.65,"chip":.5,"step":.5}.get(key,0.0)
	p.play(stride*randi_range(0,6))
	if stride or key=="ui":
		var duration:float=.1 if key=="ui" else (stride-.02)/p.pitch_scale
		get_tree().create_timer(duration).timeout.connect(func():
			if is_instance_valid(p) and p.playing and serials[slot]==serial:
				p.stop()
		)
