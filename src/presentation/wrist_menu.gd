## Wrist/palm menu (ROADMAP M5B, VR_INTERACTION.md §5). A small panel of
## pushbuttons that rides on the left hand in XR and shows when the palm
## faces the head; on the desktop it rides on the camera and toggles with
## M. With optical hand tracking on the left hand the menu rides the
## tracked palm instead, and the palm gesture reads the palm joint; a fist
## never opens it (a fist is a grab). Four tabs share one physical grid.
## A second deliberate press confirms a phase jump, retry or quit.
## Comfort settings persist in
## user://comfort.json. Presentation only: it never writes a ctl.* channel
## and never moves the camera.
##
## Writes: present.menu.visible, present.menu.opened_by,
##         present.menu.phase_choice, present.menu.confirming,
##         player.eye_height_offset_m
class_name WristMenu
extends Node3D

const PUSHBUTTON := preload("res://scenes/controls/pushbutton.tscn")
const SETTINGS_PATH := "user://comfort.json"
const HEIGHT_STEP := 0.01
const HEIGHT_LIMIT := 0.15

const MODES := ["guided", "assisted", "authentic"]
const TABS := ["flight", "assistance", "audio", "settings"]
const PAGES := {
	"flight": [
		"pause", "slower", "faster", "fast_forward",
		"operations", "checklist", "timeline", "debrief",
		"previous", "next", "next_retry", "retry",
		"phase", "jump", "recenter", "hide"],
	"assistance": [
		"guided", "assisted", "authentic", "retrofire",
		"checklist", "next_guide", "continue", "read",
		"hint", "locate", "previous", "next",
		"start_flight", "cancel_start", "surprise", "hide"],
	"audio": ["calls", "next_clip", "play_clip", "archive", "subtitles", "replay", "checklist", "hide"],
	"settings": ["recenter", "eye_up", "eye_down", "hide", "vignette", "horizon", "highlight", "quit", "systems", "operations"],
}
const BUTTONS := [
	["flight", "FLIGHT"], ["assistance", "ASSISTANCE"], ["audio", "AUDIO"], ["settings", "SETTINGS"],
	["guided", "GUIDED"], ["assisted", "ASSISTED"], ["fast_forward", "WAIT"],
	["retrofire", "RETRO\nCHECKS"], ["timeline", "TIMELINE"], ["systems", "SYSTEMS"], ["debrief", "DEBRIEF"],
	["previous", "< PREV"], ["next", "NEXT >"], ["retry", "RETRY"], ["surprise", "SURPRISE\nFAULT"],
	["next_retry", "SAVE >"],
	["hint", "HINT"], ["locate", "LOCATE"], ["subtitles", "SUBTITLES"], ["replay", "REPLAY"],
	["operations", "FLIGHT OPS"], ["recenter", "RECENTRE"], ["eye_up", "EYE +1cm"], ["eye_down", "EYE -1cm"],
	["vignette", "VIGNETTE"], ["horizon", "HORIZON"], ["authentic", "AUTHENTIC"],
	["highlight", "HILITE"], ["slower", "RATE -"], ["faster", "RATE +"],
	["pause", "PAUSE"], ["checklist", "CHECKLIST"], ["hide", "HIDE"],
	["next_guide", "NEXT GUIDE"], ["continue", "CONTINUE"], ["read", "READ CTRL"],
	["start_flight", "START FLT"], ["cancel_start", "CANCEL"], ["archive", "ARCHIVE"],
	["phase", "PHASE >"], ["jump", "JUMP\nORBIT"], ["quit", "QUIT"],
	["calls", "CALLS"], ["next_clip", "CLIP >"], ["play_clip", "PLAY CLIP"],
]
## Phase-jump destinations, in PHASE > order: id -> short label. main.gd
## maps each id to a fresh start (and a mission checkpoint where needed).
const PHASES := [["prelaunch", "PAD"], ["orbit_coast", "ORBIT"],
	["retro_prep", "RETRO"], ["entry_interface", "ENTRY"]]
## A JUMP or QUIT waits this long for its confirming second press
## (real time: the sim clock may be paused).
const CONFIRM_MS := 5000
const COLS := 4
const PITCH := Vector2(0.048, 0.038)
const ACCENT := Color(0.48, 0.87, 0.73)

## Hand-local axis that points out of the palm; the menu shows when it
## faces the head. XR controller poses put +X roughly through the palm of
## the left hand. Unverified per controller (VR_ACCEPTANCE.md), so the
## left controller's menu button toggles the menu as well.
@export var palm_axis: Vector3 = Vector3.RIGHT
## Offset of the menu out of a tracked palm, metres.
const TRACKED_PALM_OFFSET := 0.05
## Controller action that toggles the menu (Vive XR Elite / Focus 3: the
## left Menu button; Touch: the left menu button; Index: B when unbound).
const TOGGLE_ACTION := "menu_button"
@export var show_dot: float = 0.55
@export var hide_dot: float = 0.35

var rig: Node3D
var comfort: Node
var head: Node3D
var hand: Node3D
## The left TrackedHand (xr_rig.gd). While it is tracked the menu follows
## its palm instead of the controller.
var tracked_hand: TrackedHand
var checklist_next: Callable
var guide_next: Callable
var guide_continue: Callable
var guide_read: Callable
var guide_start: Callable
var guide_cancel_start: Callable
var archive_toggle: Callable
var action_audio: Node
var guide: Node
var operations: Callable
var page := "flight"
## phase_jump(phase_id) replaces the flight; quit_app() ends the session.
var phase_jump: Callable
var quit_app: Callable
var phase_index := 1
var highlight_enabled := true
var settings_path: String = SETTINGS_PATH
var _buttons: Dictionary = {}
var _labels: Dictionary = {}
var _confirming := ""
var _confirm_at_ms := 0
var _retry_label := ""
var _touch_layers: Dictionary = {}
var _shown := false
var _pinned := false   # desktop: shown by key, not by palm
var _palm_dismissed := false   # rearm only after the hand leaves the gesture
var _hand_local := Transform3D.IDENTITY   # pose on the controller


func _ready() -> void:
	var back := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(PITCH.x * COLS + 0.01, PITCH.y * 5 + 0.01, 0.004)
	back.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.12, 0.13, 0.15, 0.9)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	back.material_override = mat
	back.position = Vector3(0, 0, -0.004)
	add_child(back)
	for i in BUTTONS.size():
		var id: String = BUTTONS[i][0]
		var b: Node3D = PUSHBUTTON.instantiate()
		b.name = id
		b.label = BUTTONS[i][1]
		b.presentation_only = true
		add_child(b)
		# A fingertip may select a tab during a physics overlap callback.
		# Defer changes to the active collision shapes until it has returned.
		b.activated.connect(_on_button.bind(id), CONNECT_DEFERRED if id in TABS or id in MODES or id == "hide" else 0)
		b.get_node("Touch").get_child(0).shape.size = Vector3(0.04, 0.032, 0.04)
		var l := Label3D.new()
		l.text = BUTTONS[i][1]
		l.font_size = 24
		l.pixel_size = 0.00029
		l.position = Vector3(0, 0.016, 0.013)
		b.add_child(l)
		_labels[id] = l
		_buttons[id] = b
		_touch_layers[id] = b.get_node("Touch").collision_layer
	_set_shown(false)
	_refresh_confirm_labels()
	load_settings()


## Wire the menu to the things it drives. [param hand_node] null means the
## desktop: the menu rides on [param head_node] and toggles with M.
func setup(rig_node: Node3D, comfort_node: Node, head_node: Node3D, hand_node: Node3D, next_checklist: Callable) -> void:
	rig = rig_node
	comfort = comfort_node
	head = head_node
	hand = hand_node
	checklist_next = next_checklist
	if hand:
		hand.add_child(self)
		position = Vector3(0.0, 0.06, 0.0)
		rotation_degrees = Vector3(-90, 0, 0)
		_hand_local = transform
		if hand.has_signal("button_pressed"):
			hand.button_pressed.connect(_on_hand_button)
	else:
		head.add_child(self)
		position = Vector3(0.14, -0.10, -0.35)
		rotation_degrees = Vector3(0, -20, 0)
	apply_settings()


func _process(_delta: float) -> void:
	_process_confirm_timeout()
	if get_tree().get_first_node_in_group("operations_modal"):
		return
	if _shown:
		_refresh_status()
	if head == null:
		return
	var d := NAN
	var source := ""
	var can_open := true
	if tracked_hand != null and tracked_hand.tracked:
		_ride_tracked_palm(true)
		# A palm joint dropout holds the menu where it was, open or closed.
		if tracked_hand.has_palm():
			var palm: Transform3D = tracked_hand.global_transform * tracked_hand.palm_pose()
			global_transform = tracked_palm_frame(palm)
			d = _facing(-palm.basis.y, palm.origin)
			source = "tracked_palm"
			# Read the grip now rather than trusting only the cached fist,
			# which updates at the physics rate and starts open when tracking
			# is (re)acquired mid-fist. An unreadable grip does not open it.
			var grip := tracked_hand.grip_distance()
			can_open = not tracked_hand.fist and not is_nan(grip) and grip >= TrackedHand.GRAB_CLOSE_M
	elif hand:
		_ride_tracked_palm(false)
		d = _facing(hand.global_transform.basis * palm_axis, hand.global_position)
		source = "palm"
	if is_nan(d):
		return
	if d < hide_dot:
		_palm_dismissed = false
	if not _shown and not _palm_dismissed and can_open and d > show_dot:
		_pinned = false
		_set_shown(true, source)
	elif _shown and d < hide_dot and not _pinned:
		_set_shown(false)


## How squarely a palm normal at [param origin] faces the head (cosine).
func _facing(normal: Vector3, origin: Vector3) -> float:
	return normal.normalized().dot((head.global_position - origin).normalized())


## Menu pose for a tracked palm (global): face out of the palm, lettering
## up along the fingers, TRACKED_PALM_OFFSET clear of the hand. The palm
## joint's -Y is out of the palm and -Z toward the fingertips.
static func tracked_palm_frame(palm: Transform3D) -> Transform3D:
	var b := palm.basis.orthonormalized()
	var out := -b.y
	return Transform3D(Basis(-b.x, -b.z, out), palm.origin + out * TRACKED_PALM_OFFSET)


## Detach from the controller while the tracked palm carries the menu.
func _ride_tracked_palm(on: bool) -> void:
	if top_level == on:
		return
	top_level = on
	if not on:
		transform = _hand_local


## Controller toggle, independent of the palm gesture.
func _on_hand_button(action: String) -> void:
	if action == TOGGLE_ACTION:
		if is_inside_tree() and get_tree().get_first_node_in_group("operations_modal") and operations.is_valid():
			operations.call()
		elif _shown:
			_dismiss()
		else:
			_pinned = true
			_set_shown(true, "button")


func _dismiss() -> void:
	_palm_dismissed = true
	_pinned = false
	_set_shown(false)


func _unhandled_input(event: InputEvent) -> void:
	if hand == null and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_M:
		_set_shown(not _shown, "key")


func _set_shown(on: bool, source: String = "") -> void:
	_shown = on
	if on:
		_refresh_status()
	if on and source != "":
		Bus.set_value("present.menu.opened_by", source)
	visible = on
	var slots: Array = TABS + PAGES[page]
	for id in _buttons:
		var b: Node3D = _buttons[id]
		var slot := slots.find(id)
		var aid: bool = id in ["hint", "locate", "highlight", "fast_forward"]
		b.visible = slot >= 0 and not (aid and comfort and comfort.authentic)
		if b.visible:
			@warning_ignore("integer_division")
			b.position = Vector3((slot % COLS - 1.5) * PITCH.x, (2 - slot / COLS) * PITCH.y - 0.006, 0)
		else:
			# Off-page controls must also stay out of fingertip distance tests.
			b.position = Vector3.DOWN
		var active := on and b.visible
		if not active:
			# A hidden near-field button may never receive area_exited.
			b._touching = null
			b.release()
		var t: Area3D = b.get_node_or_null("Touch")
		if t:
			t.monitoring = active
			t.monitorable = active
			# Invisible menu buttons must not intercept cabin pointer rays.
			t.collision_layer = int(_touch_layers.get(id, 1)) if active else 0
	if not on:
		_disarm()
	Bus.set_value("present.menu.visible", on)
	Bus.set_value("present.menu.page", page)


func is_shown() -> bool:
	return _shown


## Re-publish current presentation choices after a flight checkpoint load.
## Loading flight truth must not revert the user's latest menu preferences.
func publish_state() -> void:
	Bus.set_value("present.menu.visible", _shown)
	Bus.set_value("present.menu.page", page)
	Bus.set_value("present.checklist.highlight_enabled", highlight_enabled)
	if rig:
		Bus.set_value("player.eye_height_offset_m", rig.height_offset)
	if comfort:
		comfort.update_from_bus()


## Act on a button by id (tests call this directly).
func activate(id: String) -> void:
	_on_button(id)


func set_mode(mode: String) -> void:
	if comfort == null or mode not in MODES:
		return
	comfort.mode = mode
	comfort.update_from_bus()
	save_settings()
	_set_shown(_shown)


func _on_button(id: String) -> void:
	# Any other button cancels a pending JUMP/QUIT confirmation.
	if id != _confirming:
		_disarm()
	if id in TABS:
		page = id
		_set_shown(_shown)
		return
	match id:
		"operations":
			if operations.is_valid():
				operations.call()
		"recenter":
			if rig and rig.has_method("recenter"):
				rig.recenter()
		"eye_up", "eye_down":
			if rig:
				rig.height_offset = clampf(rig.height_offset + (HEIGHT_STEP if id == "eye_up" else -HEIGHT_STEP), -HEIGHT_LIMIT, HEIGHT_LIMIT)
				Bus.set_value("player.eye_height_offset_m", rig.height_offset)
				if rig.has_method("recenter"):
					rig.recenter()
				save_settings()
		"vignette":
			if comfort:
				comfort.vignette_enabled = not comfort.vignette_enabled
				save_settings()
		"horizon":
			if comfort:
				comfort.horizon_aid = not comfort.horizon_aid
				save_settings()
		"guided", "assisted", "authentic":
			set_mode("assisted" if id == "authentic" and comfort and comfort.authentic else id)
		"highlight":
			highlight_enabled = not highlight_enabled
			Bus.set_value("present.checklist.highlight_enabled", highlight_enabled)
			save_settings()
		"slower":
			SimClock.slower()
		"faster":
			SimClock.faster()
		"pause":
			SimClock.paused = not SimClock.paused
		"fast_forward", "timeline", "systems", "debrief", "retrofire", "previous", "next", "hint", "locate", "surprise", "next_retry":
			if guide:
				guide.menu_action(id)
		"retry":
			if guide and guide.flight:
				if _retry_label != guide.flight.retry_label():
					_disarm()
				_retry_label = guide.flight.retry_label()
				if guide.flight.can_retry() and _confirmed(id):
					guide.flight.retry()
				else:
					guide.show_view("debrief")
		"checklist":
			if guide and not guide.is_checklist_page():
				guide.show_view("checklist")
			elif checklist_next.is_valid():
				checklist_next.call()
		"next_guide":
			if guide_next.is_valid():
				guide_next.call()
		"continue":
			if guide_continue.is_valid():
				guide_continue.call()
		"read":
			if guide_read.is_valid():
				guide_read.call()
		"start_flight":
			if guide_start.is_valid():
				guide_start.call()
		"cancel_start":
			if guide_cancel_start.is_valid():
				guide_cancel_start.call()
		"archive":
			if archive_toggle.is_valid():
				archive_toggle.call()
		"subtitles":
			if action_audio:
				action_audio.subtitles_enabled = not action_audio.subtitles_enabled
		"replay":
			if action_audio:
				action_audio.replay_last()
		"calls", "next_clip", "play_clip":
			if is_instance_valid(action_audio) and not action_audio.action_clips.is_empty():
				match id:
					"calls":
						action_audio.toggle_action_audio()
					"next_clip":
						action_audio.action_index = (action_audio.action_index + 1) % action_audio.action_clips.size()
					"play_clip":
						action_audio.toggle_action_clip(action_audio.action_index)
				_refresh_clip_labels()
		"phase":
			phase_index = (phase_index + 1) % PHASES.size()
			_refresh_confirm_labels()
		"jump":
			if _confirmed("jump") and phase_jump.is_valid():
				phase_jump.call(phase_choice())
		"quit":
			if _confirmed("quit") and quit_app.is_valid():
				quit_app.call()
		"hide":
			_dismiss()
	if comfort and comfort.has_method("update_from_bus"):
		comfort.update_from_bus()


func _refresh_clip_labels() -> void:
	if not is_instance_valid(action_audio) or action_audio.action_clips.is_empty():
		return
	_labels["calls"].text = "CALLS ON" if action_audio.action_enabled else "CALLS OFF"
	_labels["next_clip"].text = "CLIP >\n%d/%d" % [action_audio.action_index + 1, action_audio.action_clips.size()]
	_labels["play_clip"].text = "PLAY CLIP" if action_audio.action_title.is_empty() else "STOP CLIP"


func _refresh_status() -> void:
	for id in TABS:
		_labels[id].modulate = ACCENT if id == page else Color.WHITE
	if comfort:
		for id in MODES:
			_labels[id].modulate = ACCENT if id == comfort.mode else Color.WHITE
	_labels["pause"].text = "RESUME" if SimClock.paused else "PAUSE"
	if guide and guide.assist:
		var assist: Node = guide.assist
		_labels["fast_forward"].text = ("CANCEL\n%d×" if assist.fast_forwarding else "%d× WAIT") % assist.WAIT_RATE
		_labels["fast_forward"].modulate = Color.WHITE if assist.fast_forwarding or assist.can_fast_forward() else Color.GRAY
	if guide and guide.flight:
		_labels["retry"].modulate = Color.WHITE if guide.flight.can_retry() else Color.GRAY
		_labels["next_retry"].modulate = Color.WHITE if guide.flight.retry_count() > 1 else Color.GRAY
	if action_audio:
		_labels["subtitles"].text = "SUBS ON" if action_audio.subtitles_enabled else "SUBS OFF"
		_labels["replay"].modulate = Color.GRAY if action_audio.has_method("can_replay") and not action_audio.can_replay() else Color.WHITE
	_refresh_clip_labels()


## The selected phase-jump destination id.
func phase_choice() -> String:
	return PHASES[phase_index][0]


## First press arms [param id]; a second press within CONFIRM_MS returns
## true. An expired arm counts as a first press again.
func _confirmed(id: String) -> bool:
	var now := Time.get_ticks_msec()
	if _confirming == id and now - _confirm_at_ms <= CONFIRM_MS:
		_disarm()
		return true
	_confirming = id
	_confirm_at_ms = now
	_refresh_confirm_labels()
	return false


func _disarm() -> void:
	if _confirming == "":
		return
	_confirming = ""
	_refresh_confirm_labels()


func _process_confirm_timeout() -> void:
	if _confirming != "" and Time.get_ticks_msec() - _confirm_at_ms > CONFIRM_MS:
		_disarm()


func _refresh_confirm_labels() -> void:
	var dest: String = PHASES[phase_index][1]
	if _labels.has("jump"):
		_labels["jump"].text = ("CONFIRM\n" if _confirming == "jump" else "JUMP\n") + dest
	if _labels.has("quit"):
		_labels["quit"].text = "CONFIRM\nQUIT" if _confirming == "quit" else "QUIT"
	if _labels.has("retry"):
		_labels["retry"].text = "CONFIRM\nRETRY" if _confirming == "retry" else "RETRY"
	Bus.set_value("present.menu.phase_choice", phase_choice())
	Bus.set_value("present.menu.confirming", _confirming)


func settings() -> Dictionary:
	return {
		"vignette": comfort.vignette_enabled if comfort else true,
		"horizon": comfort.horizon_aid if comfort else false,
		"authentic": comfort.authentic if comfort else false,
		"mode": comfort.mode if comfort else "assisted",
		"highlight": highlight_enabled,
		"eye_height_offset_m": rig.height_offset if rig and "height_offset" in rig else 0.0,
	}


func save_settings() -> void:
	var f := FileAccess.open(settings_path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(settings(), "  "))


var _loaded: Dictionary = {}


func load_settings() -> void:
	if not FileAccess.file_exists(settings_path):
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(settings_path))
	if d is Dictionary:
		_loaded = d


## Push the loaded settings into the comfort node and rig (after setup()).
func apply_settings() -> void:
	if _loaded.is_empty():
		Bus.set_value("present.checklist.highlight_enabled", highlight_enabled)
		return
	if comfort:
		comfort.vignette_enabled = bool(_loaded.get("vignette", comfort.vignette_enabled))
		comfort.horizon_aid = bool(_loaded.get("horizon", comfort.horizon_aid))
		var mode: String = str(_loaded.get("mode", "authentic" if _loaded.get("authentic", false) else "assisted"))
		comfort.mode = mode if mode in MODES else "assisted"
		comfort.update_from_bus()
	highlight_enabled = bool(_loaded.get("highlight", highlight_enabled))
	Bus.set_value("present.checklist.highlight_enabled", highlight_enabled)
	if rig and "height_offset" in rig:
		rig.height_offset = clampf(float(_loaded.get("eye_height_offset_m", 0.0)), -HEIGHT_LIMIT, HEIGHT_LIMIT)
		Bus.set_value("player.eye_height_offset_m", rig.height_offset)
		if rig.has_method("recenter"):
			rig.recenter()


## Carry the crew's current comfort choices into a new flight without saving
## over the preferences file or changing any spacecraft command.
func apply_preferences(values: Dictionary) -> void:
	_loaded = values.duplicate(true)
	apply_settings()
	publish_state()
	if _shown:
		_set_shown(true)
