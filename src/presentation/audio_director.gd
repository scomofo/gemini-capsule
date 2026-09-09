## Audio director (ROADMAP M5A). Turns bus state into sound without any
## recorded assets: every sound is synthesised at runtime (placeholders
## for the sampled foley of ART_PIPELINE.md §13). Presentation only: it
## reads the bus, never writes truth. For headless tests it counts what it
## would have played.
##
## Reads:  ctl.* changes (switch clicks), prop.thruster.*.on (thruster
##         thumps), retro.thrust_n, dyn.accel_g, aero.q_dyn_pa,
##         mission.event.*, comms.capcom.text, recovery.*, dyn.landed
## Writes: audio.events (Dictionary of counters), audio.last
extends Node

const SAMPLE_RATE := 22050.0

var counts: Dictionary = {}
var last: String = ""
var _thruster_on: Dictionary = {}
var _events_seen: Dictionary = {}
var _last_capcom: String = ""
var _players: Dictionary = {}   # name -> AudioStreamPlayer
var _rumble: AudioStreamPlayer
var _rumble_gain: float = 0.0
var _rng := RandomNumberGenerator.new()
## Off in headless tests: no stream playback, only counters.
var enabled: bool = true


func _ready() -> void:
	_rng.seed = 4
	enabled = DisplayServer.get_name() != "headless"
	Bus.value_changed.connect(_on_bus)
	for id in ["click", "breaker", "rotary", "button", "thump", "retro", "shock", "splash", "quindar", "squelch"]:
		var p := AudioStreamPlayer.new()
		p.name = id
		add_child(p)
		_players[id] = p
	_rumble = AudioStreamPlayer.new()
	_rumble.name = "Rumble"
	add_child(_rumble)
	if enabled:
		var gen := AudioStreamGenerator.new()
		gen.mix_rate = SAMPLE_RATE
		gen.buffer_length = 0.2
		_rumble.stream = gen
		_rumble.volume_db = -80.0
		_rumble.play()


func _count(kind: String) -> void:
	counts[kind] = counts.get(kind, 0) + 1
	last = kind
	Bus.set_value("audio.events", counts.duplicate())
	Bus.set_value("audio.last", kind)


var _cue_active := false


func _on_bus(channel: String, value: Variant) -> void:
	if channel.begins_with("ctl."):
		if channel.begins_with("ctl.hand_controller") or channel.begins_with("ctl.timer"):
			return
		var kind := "click"
		if channel.begins_with("ctl.elec.cb."):
			kind = "breaker"
		elif channel.begins_with("ctl.ace.mode") or channel.ends_with("_sel") or channel.ends_with("bank_mode") or channel.ends_with("source"):
			kind = "rotary"
		elif value is bool:
			if not value:
				return   # button release is silent
			kind = "button"
		_play(kind)
	elif channel.begins_with("prop.thruster.") and channel.ends_with(".on"):
		var was: bool = _thruster_on.get(channel, false)
		_thruster_on[channel] = bool(value)
		if bool(value) and not was:
			_play("thump")
	elif channel.begins_with("mission.event.") and bool(value) and not _events_seen.has(channel):
		_events_seen[channel] = true
		var id := channel.trim_prefix("mission.event.")
		if id in ["drogue", "main", "pilot_chute", "sep_booster", "sep_equip", "sep_retro", "beco", "seco", "liftoff"]:
			_play("shock")
		elif id == "splashdown":
			_play("splash")
	elif channel == "comms.capcom.text" and str(value) != _last_capcom and str(value) != "":
		_last_capcom = str(value)
		_play("quindar")
	elif channel == "comms.cue.active" and bool(value) != _cue_active:
		# Historical pass window opening/closing through the powered UHF:
		# squelch tail, the placeholder until archive audio is ingested.
		_cue_active = bool(value)
		_play("squelch")


## Continuous layers: thruster hiss, retro rumble, ascent g, aero noise.
func _process(_delta: float) -> void:
	var thrust := float(Bus.get_value("retro.thrust_n", 0.0))
	var g := float(Bus.get_value("dyn.accel_g", 0.0))
	var q := float(Bus.get_value("aero.q_dyn_pa", 0.0))
	var phase: String = Bus.get_value("mission.phase", "")
	var gain := 0.0
	if thrust > 0.0:
		gain = maxf(gain, 0.8)
	if phase == "launch":
		gain = maxf(gain, clampf(g / 4.0, 0.3, 1.0))
	if q > 0.0:
		gain = maxf(gain, clampf(q / 20000.0, 0.0, 1.0))
	_rumble_gain = gain
	Bus.set_value("audio.rumble_gain", gain)
	if enabled and _rumble.stream is AudioStreamGenerator:
		_rumble.volume_db = linear_to_db(maxf(gain, 0.0001))
		var pb := _rumble.get_stream_playback() as AudioStreamGeneratorPlayback
		if pb:
			var n := pb.get_frames_available()
			for _i in range(n):
				var s := (_rng.randf() * 2.0 - 1.0) * 0.5
				pb.push_frame(Vector2(s, s))


func _play(kind: String) -> void:
	_count(kind)
	if not enabled:
		return
	var p: AudioStreamPlayer = _players[kind]
	p.stream = _synth(kind)
	p.play()


## Tiny synthesised one-shots.
func _synth(kind: String) -> AudioStreamWAV:
	var dur := 0.08
	var freq := 2000.0
	var noise := 0.6
	match kind:
		"click": dur = 0.03; freq = 3200.0; noise = 0.7
		"breaker": dur = 0.06; freq = 900.0; noise = 0.8
		"rotary": dur = 0.04; freq = 1800.0; noise = 0.5
		"button": dur = 0.05; freq = 1200.0; noise = 0.6
		"thump": dur = 0.12; freq = 90.0; noise = 0.9
		"retro": dur = 0.5; freq = 60.0; noise = 1.0
		"shock": dur = 0.3; freq = 70.0; noise = 0.9
		"splash": dur = 0.8; freq = 50.0; noise = 1.0
		"quindar": dur = 0.25; freq = 2525.0; noise = 0.0
		"squelch": dur = 0.15; freq = 300.0; noise = 0.9
	var n := int(dur * SAMPLE_RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t := float(i) / SAMPLE_RATE
		var env := exp(-t / (dur * 0.35))
		var v := (1.0 - noise) * sin(TAU * freq * t) + noise * (_rng.randf() * 2.0 - 1.0)
		var sample := int(clampf(v * env, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, sample)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = int(SAMPLE_RATE)
	wav.data = data
	return wav
