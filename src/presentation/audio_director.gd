## Audio director (ROADMAP M5A). Turns bus state into sound without any
## recorded assets: every sound is synthesised at runtime (placeholders
## for the sampled foley of ART_PIPELINE.md §13). Presentation only: it
## reads the bus, never writes truth. For headless tests it counts what it
## would have played.
##
## Reads:  ctl.* changes (switch clicks), prop.thruster.*.on (thruster
##         thumps), retro.thrust_n, dyn.accel_g, aero.q_dyn_pa,
##         mission.event.*, comms.capcom.text, recovery.*, dyn.landed,
##         elec.load.suit_fan.powered
## Writes: audio.events (Dictionary of counters), audio.last,
##         audio.rumble_gain, audio.fan_gain, audio.breath_gain
extends Node

const SAMPLE_RATE := 22050.0

## Every mission event id has a sound or is listed as deliberately silent
## (test_presentation.gd checks mission.json against these two tables).
const EVENT_SOUNDS := {
	"liftoff": "shock", "beco": "shock", "seco": "shock",
	"sep_booster": "shock", "sep_equip": "shock", "sep_elec": "shock", "sep_retro": "shock",
	"sep_oams_line": "shock",
	"retro_1": "retro", "retro_2": "retro", "retro_3": "retro", "retro_4": "retro",
	"drogue": "shock", "pilot_chute": "shock", "main": "shock",
	"splashdown": "splash",
}
## Events with no structural transient of their own.
const SILENT_EVENTS := ["landing_att"]
## Breathing layer: audible above this g (VR_INTERACTION.md §4).
const BREATH_G := 3.5

var counts: Dictionary = {}
var last: String = ""
var _thruster_on: Dictionary = {}
var _events_seen: Dictionary = {}
var _last_capcom: String = ""
var _players: Dictionary = {}   # name -> AudioStreamPlayer
var _rumble: AudioStreamPlayer
var _rumble_gain: float = 0.0
var _fan: AudioStreamPlayer
var _breath: AudioStreamPlayer
var _phase_t: float = 0.0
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
	_fan = AudioStreamPlayer.new()
	_fan.name = "Fan"
	add_child(_fan)
	_breath = AudioStreamPlayer.new()
	_breath.name = "Breath"
	add_child(_breath)
	if enabled:
		for p in [_rumble, _fan, _breath]:
			var gen := AudioStreamGenerator.new()
			gen.mix_rate = SAMPLE_RATE
			gen.buffer_length = 0.2
			p.stream = gen
			p.volume_db = -80.0
			p.play()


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
		if EVENT_SOUNDS.has(id):
			_play(EVENT_SOUNDS[id])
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
	# Suit-fan hum whenever that load is on the bus (the cabin's sound in
	# orbit); breathing effort above BREATH_G in launch and entry.
	var fan_gain := 0.35 if bool(Bus.get_value("elec.load.suit_fan.powered", false)) else 0.0
	var breath_gain := clampf((g - BREATH_G) / 3.0, 0.0, 1.0) if phase in ["launch", "entry", "reentry"] else 0.0
	Bus.set_value("audio.fan_gain", fan_gain)
	Bus.set_value("audio.breath_gain", breath_gain)
	if not enabled:
		return
	_fill(_rumble, gain, func(_t): return (_rng.randf() * 2.0 - 1.0) * 0.5)
	_fill(_fan, fan_gain, func(t): return 0.5 * sin(TAU * 118.0 * t) + 0.25 * sin(TAU * 236.0 * t) + (_rng.randf() * 2.0 - 1.0) * 0.15)
	_fill(_breath, breath_gain, func(t): return (_rng.randf() * 2.0 - 1.0) * 0.6 * (0.5 + 0.5 * sin(TAU * 0.4 * t)))


## Push a generator layer's frames from [param f](t) at [param gain].
func _fill(p: AudioStreamPlayer, gain: float, f: Callable) -> void:
	if not p.stream is AudioStreamGenerator:
		return
	p.volume_db = linear_to_db(maxf(gain, 0.0001))
	var pb := p.get_stream_playback() as AudioStreamGeneratorPlayback
	if pb == null:
		return
	var n := pb.get_frames_available()
	for _i in range(n):
		_phase_t += 1.0 / SAMPLE_RATE
		var s: float = f.call(_phase_t)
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
