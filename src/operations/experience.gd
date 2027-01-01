## Presentation-only effects. Never move a tracked camera.
extends VBoxContainer

const UI := preload("res://src/operations/kit.gd")
const DEFAULTS := {"effects": 1.0, "ambience": 1.0, "radio": 1.0, "vibration": 0.55, "motion": 0.0, "visual": 1.0, "spatial": true}
const LABELS := {"effects": "Switches & events", "ambience": "Ventilation & cabin", "radio": "Radio & CAPCOM", "vibration": "Controller vibration", "motion": "Desktop camera motion", "visual": "Window, gauge & chute effects"}
const IMPULSES := {"liftoff": 0.8, "beco": 0.65, "seco": 0.5, "sep_booster": 0.8, "sep_equip": 0.5, "sep_retro": 0.6, "drogue": 0.8, "main": 1.0, "splashdown": 1.0}
var settings := DEFAULTS.duplicate()
var main: Node
var audio: Node
var _path := ""
var _camera: Camera3D
var _controls := {}
var _spatial: CheckButton
var _impulse := 0.0
var _clock := 0.0
var _save_in := 0.0
var _pulse_in := 0.0
var _notice: Label


func setup(owner_main: Node) -> void:
	main = owner_main
	audio = main.get_node("Presentation/AudioDirector")
	audio.locate_switches(main._controls)
	_path = main._checkpoint_path + ".experience.cfg"
	if not main._xr_interface:
		_camera = main._guide.camera
	var cfg := ConfigFile.new()
	if FileAccess.file_exists(_path) and cfg.load(_path) == OK:
		for key in settings:
			var v = cfg.get_value("experience", key, DEFAULTS[key])
			if typeof(v) == typeof(DEFAULTS[key]):
				if key == "spatial":
					settings[key] = v
				elif is_finite(v):
					settings[key] = clampf(v, 0.0, 1.0)
	var box := UI.card(self)
	UI.line(box, "AUDIO    /    LOCAL MIX", 14, UI.MINT)
	for key in LABELS:
		if key == "vibration":
			_spatial = CheckButton.new()
			_spatial.text = "Position switch sounds at the panel"
			_spatial.button_pressed = settings.spatial
			_spatial.toggled.connect(_change.bind("spatial"))
			box.add_child(_spatial)
			box = UI.card(self)
			UI.line(box, "FEEDBACK    /    COMFORT", 14, UI.MINT)
		var row := UI.row(box)
		UI.line(row, LABELS[key], 16)
		var slider := HSlider.new()
		slider.custom_minimum_size = Vector2(135, 38)
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.max_value = 1
		slider.step = 0.05
		slider.value = settings[key]
		slider.editable = _camera != null or key != "motion"
		row.add_child(slider)
		var value := UI.line(row, "", 16, UI.BLUE, false)
		value.custom_minimum_size.x = 54
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		slider.value_changed.connect(_change.bind(key))
		_controls[key] = [slider, value]
	UI.line(box, "Camera motion starts off and is always disabled in VR. Vibration needs a gamepad or tracked controllers.", 15, UI.DIM)
	var actions := UI.row(self)
	UI.button(actions, "Restore defaults", _defaults)
	_notice = UI.line(actions, "Settings are saved on this device.", 15, UI.DIM)
	_apply()
	Bus.value_changed.connect(_event)


func _defaults() -> void:
	settings = DEFAULTS.duplicate()
	for key in _controls:
		_controls[key][0].set_value_no_signal(settings[key])
	_spatial.set_pressed_no_signal(settings.spatial)
	_apply()
	_save()


func _change(value: Variant, key: String) -> void:
	settings[key] = value
	_apply()
	_save_in = 0.35


func _apply() -> void:
	for key in _controls:
		_controls[key][1].text = "%d%%" % roundi(settings[key] * 100)
	audio.spatial = settings.spatial
	audio.effects_level = settings.effects
	audio.ambience_level = settings.ambience
	audio.radio_level(settings.radio)
	Haptics.intensity = settings.vibration
	var cabin: Node = main.get_node("Presentation/CabinPresentation")
	cabin.visual_level = settings.visual


func _save() -> void:
	_save_in = 0
	var cfg := ConfigFile.new()
	for key in settings:
		cfg.set_value("experience", key, settings[key])
	if cfg.save(_path) != OK:
		_notice.text = "Could not save preferences on this device."


func _exit_tree() -> void:
	if _save_in > 0:
		_save()
	Haptics.intensity = 1.0


func _event(channel: String, value: Variant) -> void:
	if channel.begins_with("mission.event.") and value and is_inside_tree() and audio.listen_for_actions:
		_impulse = maxf(_impulse, IMPULSES.get(channel.trim_prefix("mission.event."), 0.0))


func _process(dt: float) -> void:
	if _save_in > 0:
		_save_in -= dt
		if _save_in <= 0:
			_save()
	_clock += dt
	_pulse_in -= dt
	var gain := maxf(_impulse, float(Bus.get_value("audio.rumble_gain", 0)) * 0.40)
	_impulse *= exp(-dt * 6.0)
	if SimClock.paused or SimClock.rate != 1 or main._ops.panel.visible:
		gain = 0
	if _camera:
		var displacement: float = settings.motion * gain * 0.0025
		_camera.h_offset = displacement * sin(65.2 * _clock)
		_camera.v_offset = displacement * cos(84.1 * _clock)
	gain *= settings.vibration
	if gain < 0.01 or _pulse_in > 0 or not Haptics.enabled:
		return
	_pulse_in = 0.12
	if main._xr_interface:
		for id in ["RightHand", "LeftHand"]:
			var hand: XRController3D = main._rig.get_node(id)
			if hand.get_is_active():
				hand.trigger_haptic_pulse(Haptics.ACTION, 0.0, gain, 0.10, 0.0)
	else:
		for pad in Input.get_connected_joypads():
			Input.start_joy_vibration(pad, gain * 0.4, gain, 0.10)
