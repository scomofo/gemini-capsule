## Entry point. Initialises OpenXR if a runtime is present, otherwise falls
## back to the desktop rig. Everything downstream talks to the rig through
## the same interface so systems and tests never know which one is active.
extends Node3D

signal flight_restarted(replacement: Node)

const XR_RIG := preload("res://scenes/player/xr_rig.tscn")
const DESKTOP_RIG := preload("res://scenes/player/desktop_rig.tscn")
const HAND_CONTROLLER_INPUT := preload("res://src/interaction/hand_controller_input.gd")
const HAND_CONTROLLER := preload("res://scenes/controls/hand_controller.tscn")
const MANEUVER_CONTROLLER := preload("res://scenes/controls/maneuver_controller.tscn")
const MANEUVER_CONTROL := preload("res://src/systems/maneuver_control.gd")
const HATCH_HANDLE := preload("res://scenes/controls/hatch_handle.gd")
const MISSION_PATH := "res://assets/data/missions/gemini_4/mission.json"
const CHECKPOINT_PATH := "user://checkpoint.json"
const WRIST_MENU := preload("res://src/presentation/wrist_menu.gd")
const GAZE_TOOLTIP := preload("res://src/presentation/gaze_tooltip.gd")
const CHECKLIST_HIGHLIGHT := preload("res://src/presentation/checklist_highlight.gd")
const COCKPIT_GUIDE := preload("res://src/presentation/cockpit_guide.gd")
const VR_ACCEPTANCE := preload("res://src/presentation/vr_acceptance_recorder.gd")
const COMFORT := preload("res://src/presentation/comfort.gd")
const FLIGHT_TOOLS := preload("res://src/presentation/flight_tools.gd")
const FULL_FLIGHT := "res://assets/data/missions/gemini_4/full_flight.json"
const TUTORIAL_PATH := "res://assets/data/tutorials/first_run.json"
const PROCEDURES := ["prelaunch_power", "launch_insertion", "orbit_rate_command", "retro_prep", "retrofire", "entry_chutes"]
## The guide offers named procedures; C opens it and Shift+C selects the next.
const CHECKLISTS := [TUTORIAL_PATH,
	"res://assets/data/missions/gemini_4/procedures/prelaunch_power.json",
	"res://assets/data/missions/gemini_4/procedures/launch_insertion.json",
	"res://assets/data/missions/gemini_4/procedures/orbit_rate_command.json",
	"res://assets/data/missions/gemini_4/procedures/retro_prep.json",
	"res://assets/data/missions/gemini_4/procedures/retrofire.json",
	"res://assets/data/missions/gemini_4/procedures/entry_chutes.json",
	"res://assets/data/missions/gemini_4/procedures/oxygen_high_rate_check.json",
	"res://assets/data/missions/gemini_4/procedures/computer_orbit_adjust.json",
	"res://assets/data/missions/gemini_4/procedures/emergency_thruster_runaway.json",
	"res://assets/data/missions/gemini_4/procedures/emergency_bus_overload.json",
	"res://assets/data/missions/gemini_4/procedures/emergency_ecs_cabin_leak.json", FULL_FLIGHT]
const CHECKLIST_TITLES := ["Start here: cockpit familiarization", "Prelaunch: electrical power",
	"Launch and insertion", "Orbit: rate-command practice", "Retro preparation",
	"Retrofire", "Entry and parachutes", "Oxygen high-rate check", "Computer: orbit adjustment",
	"Emergency: OAMS thruster runaway", "Emergency: Main bus overload", "Emergency: Cabin pressure leak", "Full flight · Pad to splashdown"]

## Wrist-menu phase jumps (WristMenu.PHASES): phase id -> fresh start phase,
## the mission checkpoint to load on top of it ("" for none) and the guide
## to open. Retro prep and entry interface are the full-mission checkpoints
## (MISSION_PROCEDURE_TESTING.md, provenance simulation_checkpoint).
const CHECKPOINT_DIR := "res://assets/data/missions/gemini_4/checkpoints/"
const PROCEDURE_DIR := "res://assets/data/missions/gemini_4/procedures/"
const PHASE_JUMPS := {
	"prelaunch": ["prelaunch", "", PROCEDURE_DIR + "prelaunch_power.json"],
	"orbit_coast": ["orbit_coast", "", PROCEDURE_DIR + "orbit_rate_command.json"],
	"retro_prep": ["orbit_coast", CHECKPOINT_DIR + "retro_prep.json", FULL_FLIGHT],
	"entry_interface": ["orbit_coast", CHECKPOINT_DIR + "entry_interface.json", FULL_FLIGHT],
}

## Phase to start in: "orbit_coast" (direct orbit) or "prelaunch" (on the pad;
## press T for liftoff).
@export var start_phase: String = "orbit_coast"

@onready var _cabin: Node3D = $CabinBlockout
@onready var _player_anchor: Node3D = $PlayerAnchor
@onready var _hud: Label = $Hud/Label
@onready var _cabin_light: OmniLight3D = $CabinLight
@onready var _dynamics: Dynamics = $Dynamics
@onready var _sequencer: MissionSequencer = $MissionSequencer

var _runtime: SimRuntime
var _checkpoint_path: String = CHECKPOINT_PATH
var _controls: Dictionary = {}

var _xr_interface: XRInterface
var _rig: Node3D
var _flight: FLIGHT_TOOLS
var _guide: Node
var _ops: Node
var _ancillary: Node
var _starting_duration := 0
var _help_left := 12.0
var _help: Label
var _caption: Label
var _xr_caption: Label3D
var _menu: WristMenu
var _show_telemetry := false
var _restart_pending := false
var _starting_checklist_path := ""
var _starting_preferences: Dictionary = {}
var _starting_checkpoint := ""
var _starting_phase_index := -1
## Headset-gate evidence handed over from the flight this one replaced.
var _carried_recorder_state: Dictionary = {}
## Session state published once by the running OpenXR session; a replaced
## flight must keep it, since the session does not begin again.
const SESSION_CHANNELS := ["player.xr_session", "player.xr_focus", "player.xr_refresh_hz"]


func _ready() -> void:
	# Player sits at the command pilot design eye point from the datum.
	_player_anchor.position = _cabin.datum.eye_point_cmd
	_populate_panels()
	_rig = _try_start_xr()
	if _rig == null:
		_rig = DESKTOP_RIG.instantiate()
		print("Main: no OpenXR runtime, using desktop rig")
	_player_anchor.add_child(_rig)
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.04))
	_hud.add_theme_constant_override("outline_size", 4)
	Bus.set_value("player.rig", "xr" if _xr_interface else "desktop")
	# The horizon aid follows the viewer. The comfort mask belongs to this cabin.
	var cam: Node3D = _rig.get_node("XRCamera3D") if _xr_interface else _rig.get_node("Camera3D")
	var comfort := COMFORT.new()
	comfort.name = "Comfort"
	comfort.cabin = _cabin
	cam.add_child(comfort)
	var hci := HAND_CONTROLLER_INPUT.new()
	hci.name = "HandControllerInput"
	if _xr_interface:
		hci.left_hand_path = _rig.get_node("LeftHand").get_path()
		hci.right_hand_path = _rig.get_node("RightHand").get_path()
	add_child(hci)
	# Crew translation (maneuver T-handle) to the OAMS translation TCAs. Added
	# after the scene's systems so its SYSTEMS ticker runs after the ACE's.
	var maneuver: Node = MANEUVER_CONTROL.new()
	maneuver.name = "ManeuverControl"
	$Systems.add_child(maneuver)

	# Wrist/palm menu on the left hand (XR) or the camera (desktop, M key),
	# and the checklist highlight in the cabin (M5B).
	var menu := WRIST_MENU.new()
	_menu = menu
	menu.name = "WristMenu"
	menu.action_audio = $Presentation/AudioDirector
	menu.setup(_rig, comfort, cam, _rig.get_node("LeftHand") if _xr_interface else null, _toggle_checklist)
	if _xr_interface:
		# A tracked left hand carries the menu on its palm (VR_INTERACTION.md §2).
		menu.tracked_hand = _rig.tracked_hands["LeftHand"]
	if not _starting_preferences.is_empty():
		menu.apply_preferences(_starting_preferences)
	menu.guide_next = _next_checklist
	menu.guide_continue = _continue_checklist
	menu.guide_read = _read_control
	menu.guide_start = _start_checklist_flight_prompt
	menu.guide_cancel_start = _cancel_checklist_flight_prompt
	menu.archive_toggle = $Presentation/AudioDirector.toggle_archive_preview
	menu.phase_jump = _jump_to_phase
	if _starting_phase_index >= 0:
		# Keep the jump destination, so a tester can repeat the same start.
		menu.phase_index = _starting_phase_index
		menu._refresh_confirm_labels()
	menu.quit_app = _quit
	var hl := CHECKLIST_HIGHLIGHT.new()
	hl.name = "ChecklistHighlight"
	hl.controls = _controls
	$Presentation.add_child(hl)
	var tip := GAZE_TOOLTIP.new()
	tip.name = "GazeTooltip"
	if not _xr_interface:
		tip.pointer_camera = cam
	cam.add_child(tip)
	# Headset-gate evidence (VR_ACCEPTANCE.md, issue #49); writes on exit.
	var rec := VR_ACCEPTANCE.new()
	rec.name = "VrAcceptanceRecorder"
	rec.rig = _rig
	rec.xr_interface = _xr_interface
	$Presentation.add_child(rec)
	if not _carried_recorder_state.is_empty():
		# One acceptance record per headset session, across phase jumps and
		# new flights.
		rec.adopt(_carried_recorder_state)
	var mission := Mission.load_file(MISSION_PATH)
	_sequencer.mission = mission
	_sequencer.dynamics = _dynamics
	_runtime = SimRuntime.from_nodes(mission, _dynamics, _sequencer,
		{"electrical": $Systems/Electrical, "environmental_control": $Systems/EnvironmentalControl,
		"sequence_control": $Systems/SequenceControl,
		"guidance": $Systems/Guidance, "ace": $Systems/ACE, "retro": $Systems/Retro,
		"recovery": $Systems/Recovery, "ground_network": $Systems/GroundNetwork,
		"historical_comms": $Systems/HistoricalComms, "event_timer": $Systems/EventTimer}, _controls)
	_runtime.attach_training($Systems)
	# FDAI needles and the IVI: display systems outside the checkpoint set.
	var flight_director: Node = load("res://src/systems/flight_director.gd").new()
	flight_director.name = "FlightDirector"
	$Systems.add_child(flight_director)
	_runtime.displays["flight_director"] = flight_director
	var ivi: Node = load("res://src/systems/ivi.gd").new()
	ivi.name = "Ivi"
	$Systems.add_child(ivi)
	_runtime.displays["ivi"] = ivi
	_sequencer.start(start_phase)
	if start_phase != "prelaunch":
		_apply_start_controls(mission.data.get("orbit_start_controls", {}).get("controls", []))
	# Publish the actual starting power before the crew can touch a switch.
	$Systems/Electrical.tick(0.0)
	# A visible guide is available on every start, including returning users.
	# It observes the crew and simulation; selecting a guide never flies steps.
	var catalog: Array = []
	for i in CHECKLISTS.size():
		catalog.append({"title": CHECKLIST_TITLES[i], "path": CHECKLISTS[i]})
	_guide = COCKPIT_GUIDE.new()
	_guide.name = "CockpitGuide"
	$Presentation.add_child(_guide)
	_guide.start_flight_requested.connect(_request_checklist_flight)
	$Presentation/ChecklistAssist.configure_waits(mission, _dynamics.aero.cfg)
	$Presentation/ChecklistAssist.training_requested.connect(_request_training_action)
	_guide.archive_toggle = $Presentation/AudioDirector.toggle_archive_preview
	_guide.action_audio = $Presentation/AudioDirector
	_flight = FLIGHT_TOOLS.new()
	_flight.name = "FlightTools"
	$Presentation.add_child(_flight)
	_flight.setup(self, _guide, $Presentation/ChecklistAssist)
	_guide.flight = _flight
	_guide.menu = menu
	menu.guide = _guide
	_setup_messages(cam)
	_guide.setup($Presentation/ChecklistAssist, _controls, _rig, cam, _xr_interface != null, catalog)
	if CHECKLISTS.has(_starting_checklist_path):
		_guide.select_index(CHECKLISTS.find(_starting_checklist_path))
		if not _guide.is_shown():
			_guide.toggle()
	elif start_phase == "prelaunch":
		_guide.select_index(1)
	Bus.subscribe("elec.cabin_lights.on", func(on): _cabin_light.visible = bool(on))
	# CTR LIGHT WHT / OFF / RED (FAM III 3-20): the floodlight carries both bulbs.
	var white := _cabin_light.light_color
	Bus.subscribe("ctl.elec.cabin_lights", func(v): _cabin_light.light_color = Color(1.0, 0.18, 0.12) if int(v) == 2 else white)
	_ancillary = preload("res://src/systems/ancillary.gd").new()
	$Systems.add_child(_ancillary)
	_ancillary.setup(self)
	_ops = preload("res://src/operations/console.gd").new()
	_ops.name = "Operations"
	$Presentation.add_child(_ops)
	_ops.setup(self, _starting_duration)
	if _starting_checkpoint != "":
		_load_flight(_starting_checkpoint)
	$Presentation/AudioDirector.listen_for_actions = true


## A direct orbit start is a powered spacecraft: set the switches the
## mission data lists (mission.json orbit_start_controls) through the same
## control objects the crew and the procedure runner use, never the bus.
func _apply_start_controls(rows: Array) -> void:
	for row in rows:
		var c: ControlBase = _controls.get(row["control"], null)
		if c == null:
			push_warning("orbit_start_controls: unknown control %s" % row["control"])
			continue
		var v = row["value"]
		if v is String and c.get("labels") != null:
			v = (c.labels as PackedStringArray).find(v)
		if CockpitLayout._has_property(c, "position_index"):
			c.set_position_index(int(v))
		elif CockpitLayout._has_property(c, "closed"):
			c.set_closed(bool(v))


## Every control and display comes from assets/data/cockpit/controls.csv.
func _populate_panels() -> void:
	var layout := CockpitLayout.load_default()
	if not layout.validate(_cabin.datum):
		for e in layout.errors:
			push_error("controls.csv: " + e)
	var made := layout.build(_cabin)
	for id in made:
		if made[id] is ControlBase:
			_controls[id] = made[id]
	# The attitude hand controller stands on the centre console, not on a
	# layout panel, so it is placed from the datum rather than controls.csv.
	var stick: Node3D = HAND_CONTROLLER.instantiate()
	stick.name = "AttHandController"
	stick.channel = "ctl.hand_controller.pitch"
	stick.label = "ATTITUDE HAND CONTROLLER"
	stick.transform = _cabin.datum.hand_controller_mount
	stick.set_meta("cockpit_id", "AttHandController")
	_cabin.add_child(stick)
	_controls["AttHandController"] = stick
	var t_handle: Node3D = MANEUVER_CONTROLLER.instantiate()
	t_handle.name = "ManeuverController"
	t_handle.channel = "ctl.maneuver.x"
	t_handle.label = "MANEUVER CONTROLLER"
	t_handle.transform = _cabin.datum.maneuver_controller_mount
	t_handle.set_meta("cockpit_id", "ManeuverController")
	_cabin.add_child(t_handle)
	_controls["ManeuverController"] = t_handle
	# Command pilot's hatch actuator handle (handle only; the leaf does not open).
	var hatch_handle: Node3D = HATCH_HANDLE.new()
	hatch_handle.name = "HatchHandle"
	hatch_handle.channel = "ctl.hatch.handle"
	hatch_handle.label = "HATCH HANDLE"
	hatch_handle.transform = _cabin.datum.hatch_handle_mount()
	hatch_handle.set_meta("cockpit_id", "HatchHandle")
	_cabin.add_child(hatch_handle)
	_controls["HatchHandle"] = hatch_handle


func _next_checklist() -> void:
	if _guide:
		_guide.next_checklist()


func _toggle_checklist() -> void:
	if _guide:
		_guide.toggle()


func _continue_checklist() -> void:
	if _guide:
		_guide.acknowledge()


func _start_checklist_flight_prompt() -> void:
	if not _guide:
		return
	var assist: Node = _guide.assist
	if _guide.is_shown() and _guide.is_checklist_page() and assist.current().get("event") == "liftoff" \
			and assist.status() == "waiting" and _sequencer.phase == "prelaunch":
		if not SimClock.paused and not SimClock.controls_locked():
			_sequencer.inject_event("liftoff")
		return
	_guide.start_or_confirm_flight()


func _cancel_checklist_flight_prompt() -> void:
	if _guide:
		_guide.cancel_flight_start()


## Only explicit requests from a visible training step may change the fault
## state. Selecting, restarting and restoring a guide are observation-only.
func _request_training_action(step: Dictionary) -> void:
	if _restart_pending or not _guide.is_shown() or SimClock.paused or SimClock.controls_locked():
		return
	var faults: FaultInjection = _runtime.systems.fault_injection
	if step.action == "inject_fault":
		faults.inject_fault(step.target, step.get("params", {}))
	elif step.action == "clear_fault":
		faults.clear_fault(step.target)


func _request_checklist_flight(phase: String, checklist_path: String) -> void:
	if _restart_pending or phase not in ["prelaunch", "orbit_coast"] or not CHECKLISTS.has(checklist_path):
		return
	if str(ProcedureRunner.load_json(checklist_path).get("start", "")) != phase:
		return
	_restart_pending = true
	# Leave the button/input callback before detaching the old cockpit.
	_replace_flight.call_deferred(phase, checklist_path)


## Wrist-menu phase jump: a fresh flight at [param phase_id] (PHASE_JUMPS),
## never an in-place rewind, so spent fuel, latches and history go too.
func _jump_to_phase(phase_id: String) -> void:
	if _restart_pending or not PHASE_JUMPS.has(phase_id):
		return
	_restart_pending = true
	var jump: Array = PHASE_JUMPS[phase_id]
	# Leave the button callback before detaching the old cockpit.
	_replace_flight.call_deferred(jump[0], jump[2], jump[1])


## Wrist-menu QUIT: let every node write its exit record (the acceptance
## recorder listens for the close request), then end the session.
func _quit() -> void:
	get_tree().root.propagate_notification(NOTIFICATION_WM_CLOSE_REQUEST)
	get_tree().quit()


## Load a flight checkpoint over the running scene and re-sync presentation
## (the F9 path and a phase jump's checkpoint start).
func _load_flight(path: String) -> bool:
	var session := {}
	for c in SESSION_CHANNELS:
		if Bus.has_channel(c):
			session[c] = Bus.get_value(c)
	var audio := get_node_or_null("Presentation/AudioDirector")
	if audio:
		audio.listen_for_actions = false
	if _ops:
		_ops.begin_restore()
	if _ancillary:
		_ancillary.begin_restore()
	var restored := _runtime.load_checkpoint(path)
	if audio:
		audio.listen_for_actions = true
	if not restored:
		if _ops:
			_ops.cancel_restore()
		if _ancillary:
			_ancillary.cancel_restore()
		push_error("Main: checkpoint restore failed: " + _runtime.last_checkpoint_error)
		return false
	if audio:
		audio.flight_restored()
	# A checkpoint carries flight truth, not the headset session; the restore
	# cleared the bus, so republish the session the runtime will not repeat.
	for c in session:
		if not Bus.has_channel(c):
			Bus.set_value(c, session[c])
	var cabin := get_node_or_null("Presentation/CabinPresentation")
	if cabin:
		cabin.reset_reflections()
	# Legacy checkpoints still infer the guide from actual crew/phase state.
	if _flight:
		_flight.restored()
	if _ancillary:
		_ancillary.restored()
	if _ops:
		_ops.restored()
	if _menu:
		_menu.publish_state()
	if _rig and _rig.has_method("zoom_factor"):
		_rig.set_zoom_factor(_rig.zoom_factor())
	return true


func _replace_flight(phase: String, checklist_path: String, checkpoint: String = "", duration := 0) -> void:
	var replacement: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	replacement.start_phase = phase
	replacement._starting_checklist_path = checklist_path
	replacement._starting_checkpoint = checkpoint
	replacement._starting_duration = duration
	replacement._starting_phase_index = _menu.phase_index
	replacement._starting_preferences = _menu.settings()
	replacement._starting_preferences.capcom = _ops.pages.Radio.mode
	var original: String = _ops.pages.Emergencies._original_mode
	if not original.is_empty():
		replacement._starting_preferences.mode = original
	var audio := replacement.get_node("Presentation/AudioDirector")
	audio.action_enabled = $Presentation/AudioDirector.action_enabled
	audio.scheduled_archive = $Presentation/AudioDirector.scheduled_archive
	audio.subtitles_enabled = $Presentation/AudioDirector.subtitles_enabled
	replacement._checkpoint_path = _checkpoint_path
	var rec := get_node_or_null("Presentation/VrAcceptanceRecorder")
	if rec:
		replacement._carried_recorder_state = rec.carry_state()
	var session := {}
	for c in SESSION_CHANNELS:
		if Bus.has_channel(c):
			session[c] = Bus.get_value(c)
	var parent := get_parent()
	var tree := get_tree()
	var was_current := tree.current_scene == self
	# A phase label alone cannot reset spent fuel, separation latches, controls
	# or event history. Remove every old owner before starting a fresh scene.
	parent.remove_child(self)
	Bus.reset()
	SimClock.reset()
	for c in session:
		Bus.set_value(c, session[c])
	parent.add_child(replacement)
	if was_current:
		tree.current_scene = replacement
	flight_restarted.emit(replacement)
	queue_free()


func _read_control() -> void:
	if _guide:
		var target := str(Bus.get_value("present.tooltip.control", ""))
		if _controls.has(target):
			_guide.read_control(target)
		else:
			_guide.inspect_current()


func _try_start_xr() -> Node3D:
	_xr_interface = XRServer.find_interface("OpenXR")
	if _xr_interface == null or (not _xr_interface.is_initialized() and not _xr_interface.initialize()):
		_xr_interface = null
		return null
	get_viewport().use_xr = true
	# VR headsets manage their own refresh; don't let the compositor vsync.
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	# Session lifecycle: the sim keeps running headset-off (it is a mission,
	# not a game loop), so focus loss only pauses the interactive controls.
	_xr_interface.session_begun.connect(_on_xr_session_begun)
	_xr_interface.session_stopping.connect(_on_xr_session_stopping)
	_xr_interface.session_focussed.connect(func(): Bus.set_value("player.xr_focus", true))
	_xr_interface.session_visible.connect(func(): Bus.set_value("player.xr_focus", false))
	print("Main: OpenXR initialised")
	return XR_RIG.instantiate()


func _on_xr_session_begun() -> void:
	# Match the engine's frame pacing to the headset's refresh when known.
	var rate: float = _xr_interface.get_display_refresh_rate() if _xr_interface.has_method("get_display_refresh_rate") else 0.0
	if rate > 0.0:
		Engine.max_fps = int(round(rate))
		Bus.set_value("player.xr_refresh_hz", rate)
	Bus.set_value("player.xr_session", true)
	print("Main: OpenXR session begun (%s Hz)" % (str(rate) if rate > 0.0 else "runtime default"))


func _on_xr_session_stopping() -> void:
	Bus.set_value("player.xr_session", false)
	Bus.set_value("player.xr_focus", false)


func _setup_messages(camera: Node3D) -> void:
	if _xr_interface:
		_xr_caption = Label3D.new()
		_xr_caption.name = "RadioCaptions"
		_xr_caption.position = Vector3(0, -0.34, -0.86)
		_xr_caption.font_size = 36
		_xr_caption.pixel_size = 0.00059
		_xr_caption.width = 1230
		_xr_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_xr_caption.no_depth_test = true
		_xr_caption.render_priority = 103
		_xr_caption.outline_size = 10
		camera.add_child(_xr_caption)
		return
	_help = Label.new()
	if _menu.comfort.authentic:
		_help_left = 0
	Bus.subscribe("present.comfort.authentic", _on_authentic)
	_help.text = "P pause   [ / ] speed   C guide   F3 ops   F4 warp   F5 save   F9 load"
	_caption = Label.new()
	_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.add_theme_font_size_override("font_size", 18)
	var backdrop := StyleBoxFlat.new()
	backdrop.bg_color = Color(0.02, 0.05, 0.07, 0.89)
	backdrop.set_content_margin_all(9)
	backdrop.set_corner_radius_all(6)
	_caption.add_theme_stylebox_override("normal", backdrop)
	for label in [_caption, _help]:
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.add_theme_constant_override("outline_size", 4)
		label.add_theme_color_override("font_outline_color", Color.BLACK)
		$Hud.add_child(label)


func _on_authentic(active: bool) -> void:
	if active:
		_help_left = 0


func show_shortcuts() -> void:
	_show_telemetry = false
	_help_left = 12.0


func _update_messages(delta: float) -> void:
	var mode: String = _menu.comfort.mode
	var assist: Node = _guide.assist
	_guide.telemetry_visible = _show_telemetry
	assist.wait_controls_visible = _guide.is_shown() and _guide.is_checklist_page() and mode != "authentic"
	# Keep real-time communications intelligible when an action leads into a wait.
	assist.auto_advance_waits = mode == "guided" and not Bus.get_value("sim.faults.count", 0) \
			and $Presentation/AudioDirector.action_title.is_empty()
	var message: String = $Presentation/AudioDirector.subtitle_text()
	if message.is_empty() and (mode != "authentic" or _guide.is_shown()):
		message = _flight.notice()
		if message.is_empty() and _ops:
			message = _ops.pages.Radio.live_text()
	if _ops and _ops.panel.visible:
		message = ""
	if _xr_caption:
		_xr_caption.text = message
		return
	var screen := get_viewport().get_visible_rect().size
	_help_left = maxf(0, _help_left - delta)
	_help.modulate.a = clampf(_help_left, 0.0, 1.0)
	var ops_open: bool = _ops and _ops.panel.visible
	_help.visible = not ops_open and not _show_telemetry and _help_left > 0.0
	_help.position = Vector2(12, screen.y - 26)
	_hud.visible = not ops_open and (mode != "authentic" or _show_telemetry or _help.visible or SimClock.paused)
	_caption.visible = not message.is_empty()
	if _caption.visible:
		var space: float = screen.x - (_guide._panel.size.x + 28.0 if _guide.is_shown() else 0.0)
		_caption.text = message
		_caption.size = Vector2(clampf(space - 32, 180, 690), 0.0)
		_caption.position = Vector2(maxf(6, (space - _caption.size.x) * 0.5), maxf(10, screen.y - 112 - _caption.size.y))


func _process(delta: float) -> void:
	_update_messages(delta)
	if not _show_telemetry:
		_hud.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
		_hud.position = Vector2(12.0, get_viewport().get_visible_rect().size.y - (76.0 if _help.visible else 51.0))
		_hud.text = "GET %s   %s   %sx%s\nPitch %.2f   Yaw %.2f   Roll %.2f deg/s   ACE %s" % [
			SimClock.get_display(), str(Bus.get_value("mission.phase", "?")).replace("_", " ").capitalize(),
			SimClock.rate, "  PAUSED" if SimClock.paused else ("  CONTROLS LOCKED >10x" if SimClock.controls_locked() else ""),
			Bus.get_value("guid.rate.pitch", 0.0), Bus.get_value("guid.rate.yaw", 0.0), Bus.get_value("guid.rate.roll", 0.0),
			"ON" if Bus.get_value("ace.active", false) else "OFF"]
		if _rig and _rig.has_method("zoom_factor") and _rig.zoom_factor() > 1.01:
			_hud.text += "\nZoom %.1fx · Esc returns" % _rig.zoom_factor()
			_hud.position.y -= 24.0
		return
	_hud.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_hud.position = Vector2(12, 12)
	var capcom: String = Bus.get_value("comms.capcom.text", "")
	var station: String = Bus.get_value("comms.station", "")
	var cue: String = Bus.get_value("comms.cue.id", "")
	if cue != "":
		var line: String = Bus.get_value("comms.line.event", "")
		cue = "  archive %s %s+%.0fs%s%s" % [cue, "on" if Bus.get_value("comms.cue.active", false) else "muted",
			Bus.get_value("comms.cue.offset_s", 0.0), (" " + line) if line != "" else "",
			"" if Bus.get_value("comms.cue.asset_ready", false) else " (no audio asset)"]
	var rating: String = str(Bus.get_value("sim.eval.rating", "N/A"))
	var score: float = float(Bus.get_value("sim.eval.score", 100.0))
	var fault_cnt: int = int(Bus.get_value("sim.faults.count", 0))
	_hud.text = "GET %s   rate %sx%s   %s   main bus %.1f V   alt %.0f nmi   %.0f ft/s   lat %.1f lon %.1f\nrates r/p/y %.2f %.2f %.2f deg/s   ACE %s   OAMS %.1f kg   %.1f g   EVAL: %s (%.1f)   FAULTS: %d\n[T liftoff  F5 save  F9 load]" % [
		SimClock.get_display(), SimClock.rate, "   PAUSED" if SimClock.paused else "",
		Bus.get_value("mission.phase", "?").to_upper(),
		Bus.get_value("elec.bus.main.volts", 0.0),
		Units.m_to_nmi(Bus.get_value("dyn.alt_m", 0.0)), Units.m_to_ft(Bus.get_value("dyn.speed_mps", 0.0)),
		Bus.get_value("dyn.lat_deg", 0.0), Bus.get_value("dyn.lon_deg", 0.0),
		Bus.get_value("guid.rate.roll", 0.0), Bus.get_value("guid.rate.pitch", 0.0), Bus.get_value("guid.rate.yaw", 0.0),
		"ON" if Bus.get_value("ace.active", false) else "off", Bus.get_value("prop.oams.qty_kg", 0.0),
		Bus.get_value("dyn.accel_g", 0.0), rating, score, fault_cnt] + "\n%s   %s" % [("[" + station + "]") if station != "" else "[no station]", capcom + cue] \
		+ ("   [CONTROLS LOCKED at %sx]" % SimClock.rate if SimClock.controls_locked() else "") \
		+ "\nperf %.1f ms (max %.1f)  %d draws  %dk tris  step %.2f ms%s" % [Bus.get_value("perf.frame_ms", 0.0), Bus.get_value("perf.frame_ms_max", 0.0),
			Bus.get_value("perf.draw_calls", 0), int(Bus.get_value("perf.primitives", 0)) / 1000, Bus.get_value("perf.sim_ms_per_step", 0.0),
			"  OVER BUDGET" if Bus.get_value("perf.over_budget", false) else ""]


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("sim_pause"):
		SimClock.paused = not SimClock.paused
	elif event.is_action_pressed("sim_time_faster"):
		SimClock.faster()
	elif event.is_action_pressed("sim_time_slower"):
		SimClock.slower()
	elif event.is_action_pressed("recenter") and _rig.has_method("recenter"):
		_rig.recenter()
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_F1:
				show_shortcuts()
			KEY_F2:
				_show_telemetry = not _show_telemetry
			KEY_V:
				var c := get_viewport().get_camera_3d().get_node_or_null("Comfort")
				if c:
					c.vignette_enabled = not c.vignette_enabled
			KEY_H:
				var c := get_viewport().get_camera_3d().get_node_or_null("Comfort")
				if c:
					c.horizon_aid = not c.horizon_aid
			KEY_T:
				_sequencer.inject_event("liftoff")
			KEY_F5:
				_guide.assist.cancel_fast_forward()
				if _flight.save(_checkpoint_path):
					_flight.notify("Flight saved · F9 to restore")
					print("Main: checkpoint saved to ", _checkpoint_path)
				else:
					push_error("Main: checkpoint save failed: " + _runtime.last_checkpoint_error)
			KEY_F9:
				if _load_flight(_checkpoint_path):
					print("Main: checkpoint restored")
