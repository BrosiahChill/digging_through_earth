class_name GameAudio
extends Node
## Plays the original game's recordings. Two clips hold seven different cuts
## each, so digging and footsteps don't repeat the same sound.

const CLIPS := {
	"footsteps": preload("res://assets/audio/footsteps.mp3"),
	"spade": preload("res://assets/audio/spade.mp3"),
	"pebbles": preload("res://assets/audio/pebbles.mp3"),
	"unload": preload("res://assets/audio/unload.mp3"),
}
const GARDEN := preload("res://assets/audio/garden.mp3")
const CUTS := {
	"step": {"clip": "footsteps", "stride": 0.5, "volume": 0.37, "rate": 1.0, "bus": "Steps"},
	"dig": {"clip": "spade", "stride": 0.65, "volume": 0.51, "rate": 0.94, "bus": "Dig"},
	"stone": {"clip": "pebbles", "volume": 0.19, "rate": 0.88, "length": 0.28, "bus": "Bright"},
	"full": {"clip": "unload", "volume": 0.16, "rate": 0.72, "length": 0.36, "offset": 0.33, "bus": "Soft"},
	"purchase": {"clip": "pebbles", "volume": 0.4, "rate": 1.23, "length": 0.43, "bus": "Bright"},
	"sell": {"clip": "unload", "volume": 0.32, "rate": 0.83, "bus": "Soft"},
}
const FILTERS := {"Ambience": 10960.0, "Steps": 1600.0, "Dig": 1950.0, "Bright": 7700.0, "Soft": 2450.0, "Engine": 3200.0}
const STEP_SECONDS := 0.483
const VOICES := 8
const ENGINE_VOLUME := 0.14

var in_background := false:
	set(value):
		in_background = value
		_update_mute()
var played := {}  # how often each sound has played

var _on := true
var _mute_in_background := true
var _voices: Array[AudioStreamPlayer] = []
var _fades: Array[Tween] = []
var _last_cut := {}
var _gait := 0.0
var _ambience := AudioStreamPlayer.new()
var _engine := AudioStreamPlayer.new()
var _engine_kind := ""


func _ready() -> void:
	for bus: String in FILTERS:
		if AudioServer.get_bus_index(bus) >= 0:
			continue
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
		var filter := AudioEffectLowPassFilter.new()
		filter.cutoff_hz = FILTERS[bus]
		AudioServer.add_bus_effect(AudioServer.bus_count - 1, filter)
	for i in VOICES:
		var voice := AudioStreamPlayer.new()
		add_child(voice)
		_voices.append(voice)
		_fades.append(null)
	var birdsong := GARDEN as AudioStreamMP3
	birdsong.loop = true
	_ambience.stream = birdsong
	_ambience.bus = "Ambience"
	_ambience.volume_linear = 0.0
	add_child(_ambience)
	_engine.bus = "Engine"
	add_child(_engine)
	_ambience.play(randf() * GARDEN.get_length())


func apply(settings: GameSettings) -> void:
	_on = settings.value("sound_on")
	_mute_in_background = settings.value("mute_in_background")
	_update_mute()
	AudioServer.set_bus_volume_linear(0, settings.factor("volume_master"))
	for bus: String in FILTERS:
		var key := "volume_effects"
		if bus == "Ambience":
			key = "volume_ambience"
		elif bus == "Steps":
			key = "volume_steps"
		AudioServer.set_bus_volume_linear(AudioServer.get_bus_index(bus), settings.factor(key))


func _update_mute() -> void:
	AudioServer.set_bus_mute(0, not _on or (in_background and _mute_in_background))


func _exit_tree() -> void:
	_ambience.stop()
	_engine.stop()
	for voice in _voices:
		voice.stop()


func play(sound: String) -> void:
	var cut: Dictionary = CUTS[sound]
	for i in VOICES:
		var voice := _voices[i]
		if voice.playing:
			continue
		var stream: AudioStream = CLIPS[cut.clip]
		var offset: float = cut.get("offset", 0.0)
		if cut.has("stride"):
			# Never the same cut twice in a row.
			var pick: int = (_last_cut.get(sound, 0) + randi_range(1, 6)) % 7
			_last_cut[sound] = pick
			offset = pick * cut.stride
		var length := minf(stream.get_length() - offset, cut.get("length", cut.get("stride", 99.0)))
		var speed: float = cut.rate * randf_range(0.95, 1.045)
		voice.stream = stream
		voice.bus = cut.bus
		voice.pitch_scale = speed
		voice.volume_linear = cut.volume * randf_range(0.9, 1.0)
		voice.play(offset)
		if _fades[i] != null:
			_fades[i].kill()
		var fade := create_tween()
		fade.tween_interval(maxf(0.01, length / speed - 0.05))
		fade.tween_property(voice, "volume_linear", 0.0, 0.05)
		fade.tween_callback(voice.stop)
		_fades[i] = fade
		played[sound] = played.get(sound, 0) + 1
		return


## Call every frame. Birdsong fades and dulls as you go down.
func update(delta: float, depth: float, walk: float) -> void:
	var surface := exp(-0.69 * depth)
	_ambience.volume_linear = lerpf(_ambience.volume_linear, 0.103 * surface, minf(1.0, delta * 4.5))
	_set_filter("Ambience", 460.0 + 10500.0 * surface)
	_set_filter("Dig", 1950.0 + minf(3.0, depth) * 1050.0)
	_set_filter("Steps", 1600.0 if depth < 0.08 else 7700.0)
	if walk < 0.15:
		_gait = STEP_SECONDS - 0.13  # the first step lands soon after setting off
		return
	_gait += minf(delta, 0.1) * walk
	if _gait >= STEP_SECONDS:
		_gait = fmod(_gait, STEP_SECONDS)
		play("step")


## Call every frame. Runs the held power tool's motor up and down.
func run_engine(delta: float, kind: String, on: bool) -> void:
	if kind != _engine_kind:
		_engine_kind = kind
		_engine.stop()
		if kind:
			_engine.stream = _make_engine(kind)
	var volume := move_toward(_engine.volume_linear if _engine.playing else 0.0, ENGINE_VOLUME if on else 0.0, delta * 1.1)
	if volume > 0.0 and not _engine.playing and kind:
		_engine.play()
	elif volume <= 0.0 and _engine.playing:
		_engine.stop()
	_engine.volume_linear = volume
	_engine.pitch_scale = 0.75 + 0.25 * volume / ENGINE_VOLUME


## The original has no power tools, so their sounds are made here: one second
## of motor that loops cleanly because every tone is a whole number of hertz.
static func _make_engine(kind: String) -> AudioStreamWAV:
	const RATE := 22050
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var data := PackedByteArray()
	data.resize(RATE * 2)
	var rumble := 0.0
	for i in RATE:
		var t := i / float(RATE)
		var noise := rng.randf_range(-1.0, 1.0)
		rumble += (noise - rumble) * 0.12
		var value := 0.0
		match kind:
			"jackhammer":
				var hit := exp(-fmod(t * 14.0, 1.0) * 4.5)
				value = hit * (0.5 * noise + 0.6 * sin(TAU * 74.0 * t))
			"drill":
				value = 0.3 * (fmod(t * 120.0, 1.0) * 2.0 - 1.0) + 0.2 * sin(TAU * 242.0 * t)
				value += 0.35 * noise * (0.6 + 0.4 * sin(TAU * 24.0 * t))
			"borer":
				value = 0.45 * sin(TAU * 46.0 * t) + 0.3 * sin(TAU * 69.0 * t)
				value += 1.3 * rumble * (0.6 + 0.4 * sin(TAU * 7.0 * t)) + 0.08 * noise
		data.encode_s16(i * 2, int(clampf(value, -1.0, 1.0) * 32000.0))
	var wave := AudioStreamWAV.new()
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate = RATE
	wave.data = data
	wave.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wave.loop_end = RATE
	return wave


func _set_filter(bus: String, hz: float) -> void:
	var effect := AudioServer.get_bus_effect(AudioServer.get_bus_index(bus), 0) as AudioEffectFilter
	effect.cutoff_hz = hz
