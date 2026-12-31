extends Node

const CLIPS = {
	"dig":preload("res://sfx/spade.mp3"),"step":preload("res://sfx/footsteps.mp3"),
	"rock":preload("res://sfx/pebbles.mp3"),"dump":preload("res://sfx/unload.mp3")
}
var enabled := true
var bed := AudioStreamPlayer.new()
var channels := []
var cursor := 0
var serials := [0,0,0,0,0,0,0]

func silence():
	bed.stop()
	bed.stream=null
	for player in channels:
		player.stop()
		player.stream=null

func _ready():
	var track = preload("res://sfx/garden.mp3").duplicate()
	track.loop=true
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

func play(key:String):
	if not enabled:
		return
	cursor=(cursor+1)%channels.size()
	var slot=cursor
	serials[slot]+=1
	var serial=serials[slot]
	var p=channels[slot]
	p.stream=CLIPS[key]
	p.volume_db={"dig":-7,"step":-14,"rock":-12,"dump":-12}[key]
	p.pitch_scale=randf_range(.9,1.05)
	var stride = .65 if key=="dig" else .5 if key=="step" else 0.0
	p.play(stride*randi_range(0,6))
	if stride:
		get_tree().create_timer((stride-.02)/p.pitch_scale).timeout.connect(func():
			if is_instance_valid(p) and p.playing and serials[slot]==serial:
				p.stop()
		)
