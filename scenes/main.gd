## Entry point. Initialises OpenXR if a runtime is present, otherwise falls
## back to the desktop rig. Everything downstream talks to the rig through
## the same interface so systems and tests never know which one is active.
extends Node3D

const XR_RIG := preload("res://scenes/player/xr_rig.tscn")
const DESKTOP_RIG := preload("res://scenes/player/desktop_rig.tscn")
const HAND_CONTROLLER_INPUT := preload("res://src/interaction/hand_controller_input.gd")
const MISSION_PATH := "res://assets/data/missions/gemini_4/mission.json"
const CHECKPOINT_PATH := "user://checkpoint.json"
const WRIST_MENU := preload("res://src/presentation/wrist_menu.gd")
const GAZE_TOOLTIP := preload("res://src/presentation/gaze_tooltip.gd")
const CHECKLIST_HIGHLIGHT := preload("res://src/presentation/checklist_highlight.gd")
const VR_ACCEPTANCE := preload("res://src/presentation/vr_acceptance_recorder.gd")
const COMFORT := preload("res://src/presentation/comfort.gd")
const TUTORIAL_PATH := "res://assets/data/tutorials/first_run.json"
const PROCEDURES := ["prelaunch_power", "launch_insertion", "orbit_rate_command", "retro_prep", "retrofire", "entry_chutes"]
## The C key and the wrist menu cycle through these; the tutorial comes first.
const CHECKLISTS := [TUTORIAL_PATH,
	"res://assets/data/missions/gemini_4/procedures/prelaunch_power.json",
	"res://assets/data/missions/gemini_4/procedures/launch_insertion.json",
	"res://assets/data/missions/gemini_4/procedures/orbit_rate_command.json",
	"res://assets/data/missions/gemini_4/procedures/retro_prep.json",
	"res://assets/data/missions/gemini_4/procedures/retrofire.json",
	"res://assets/data/missions/gemini_4/procedures/entry_chutes.json",
	"res://assets/data/missions/gemini_4/procedures/oxygen_high_rate_check.json"]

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


func _ready() -> void:
	# Player sits at the command pilot design eye point from the datum.
	_player_anchor.position = _cabin.datum.eye_point_cmd
	_populate_panels()
	_rig = _try_start_xr()
	if _rig == null:
		_rig = DESKTOP_RIG.instantiate()
		print("Main: no OpenXR runtime, using desktop rig")
	_player_anchor.add_child(_rig)
	Bus.set_value("player.rig", "xr" if _xr_interface else "desktop")
	# Comfort aids ride with the camera so the vignette stays on screen.
	var cam: Node3D = _rig.get_node("XRCamera3D") if _xr_interface else _rig.get_node("Camera3D")
	var comfort := COMFORT.new()
	comfort.name = "Comfort"
	cam.add_child(comfort)
	var hci := HAND_CONTROLLER_INPUT.new()
	hci.name = "HandControllerInput"
	if _xr_interface:
		hci.left_hand_path = _rig.get_node("LeftHand").get_path()
		hci.right_hand_path = _rig.get_node("RightHand").get_path()
	add_child(hci)
	# Wrist/palm menu on the left hand (XR) or the camera (desktop, M key),
	# and the checklist highlight in the cabin (M5B).
	var menu := WRIST_MENU.new()
	menu.name = "WristMenu"
	menu.setup(_rig, comfort, cam, _rig.get_node("LeftHand") if _xr_interface else null, _next_checklist)
	var hl := CHECKLIST_HIGHLIGHT.new()
	hl.name = "ChecklistHighlight"
	hl.controls = _controls
	$Presentation.add_child(hl)
	var tip := GAZE_TOOLTIP.new()
	tip.name = "GazeTooltip"
	cam.add_child(tip)
	# First run (no saved comfort settings yet): start the guided tutorial.
	if not FileAccess.file_exists(WristMenu.SETTINGS_PATH) and start_phase != "prelaunch":
		_checklist_index = 0
		$Presentation/ChecklistAssist.load(TUTORIAL_PATH)
	# Headset-gate evidence (VR_ACCEPTANCE.md, issue #49); writes on exit.
	var rec := VR_ACCEPTANCE.new()
	rec.name = "VrAcceptanceRecorder"
	rec.rig = _rig
	rec.xr_interface = _xr_interface
	$Presentation.add_child(rec)
	var mission := Mission.load_file(MISSION_PATH)
	_sequencer.mission = mission
	_sequencer.dynamics = _dynamics
	_runtime = SimRuntime.from_nodes(mission, _dynamics, _sequencer,
		{"electrical": $Systems/Electrical, "environmental_control": $Systems/EnvironmentalControl,
		"sequence_control": $Systems/SequenceControl,
		"guidance": $Systems/Guidance, "ace": $Systems/ACE, "retro": $Systems/Retro,
		"recovery": $Systems/Recovery, "ground_network": $Systems/GroundNetwork,
		"historical_comms": $Systems/HistoricalComms, "event_timer": $Systems/EventTimer}, _controls)
	_sequencer.start(start_phase)
	if start_phase != "prelaunch":
		_apply_start_controls(mission.data.get("orbit_start_controls", {}).get("controls", []))
	Bus.subscribe("elec.cabin_lights.on", func(on): _cabin_light.visible = bool(on))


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


var _checklist_index := -1


## C cycles through the mission procedures as a checklist prompt on the HUD.
func _next_checklist() -> void:
	_checklist_index = (_checklist_index + 1) % CHECKLISTS.size()
	$Presentation/ChecklistAssist.load(CHECKLISTS[_checklist_index])


func _try_start_xr() -> Node3D:
	_xr_interface = XRServer.find_interface("OpenXR")
	if _xr_interface == null or not _xr_interface.initialize():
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


func _process(_delta: float) -> void:
	var capcom: String = Bus.get_value("comms.capcom.text", "")
	var station: String = Bus.get_value("comms.station", "")
	var cue: String = Bus.get_value("comms.cue.id", "")
	if cue != "":
		var line: String = Bus.get_value("comms.line.event", "")
		cue = "  archive %s %s+%.0fs%s%s" % [cue, "on" if Bus.get_value("comms.cue.active", false) else "muted",
			Bus.get_value("comms.cue.offset_s", 0.0), (" " + line) if line != "" else "",
			"" if Bus.get_value("comms.cue.asset_ready", false) else " (no audio asset)"]
	_hud.text = "GET %s   rate %sx%s   %s   main bus %.1f V   alt %.0f nmi   %.0f ft/s   lat %.1f lon %.1f\nrates r/p/y %.2f %.2f %.2f deg/s   ACE %s   OAMS %.1f kg   %.1f g   [T liftoff  F5 save  F9 load]" % [
		SimClock.get_display(), SimClock.rate, "   PAUSED" if SimClock.paused else "",
		Bus.get_value("mission.phase", "?").to_upper(),
		Bus.get_value("elec.bus.main.volts", 0.0),
		Units.m_to_nmi(Bus.get_value("dyn.alt_m", 0.0)), Units.m_to_ft(Bus.get_value("dyn.speed_mps", 0.0)),
		Bus.get_value("dyn.lat_deg", 0.0), Bus.get_value("dyn.lon_deg", 0.0),
		Bus.get_value("guid.rate.roll", 0.0), Bus.get_value("guid.rate.pitch", 0.0), Bus.get_value("guid.rate.yaw", 0.0),
		"ON" if Bus.get_value("ace.active", false) else "off", Bus.get_value("prop.oams.qty_kg", 0.0),
		Bus.get_value("dyn.accel_g", 0.0)] + "\n%s   %s" % [("[" + station + "]") if station != "" else "[no station]", capcom + cue] \
		+ ("\nCHECKLIST %s %d/%d: %s" % [Bus.get_value("present.checklist.id", ""), Bus.get_value("present.checklist.step", 0),
			Bus.get_value("present.checklist.total", 0), Bus.get_value("present.checklist.text", "")] if Bus.get_value("present.checklist.id", "") != "" else "") \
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
			KEY_C:
				_next_checklist()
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
				if _runtime.save_checkpoint(_checkpoint_path):
					print("Main: checkpoint saved to ", _checkpoint_path)
				else:
					push_error("Main: checkpoint save failed: " + _runtime.last_checkpoint_error)
			KEY_F9:
				if _runtime.load_checkpoint(_checkpoint_path):
					print("Main: checkpoint restored")
				else:
					push_error("Main: checkpoint restore failed: " + _runtime.last_checkpoint_error)
