## Entry point. Initialises OpenXR if a runtime is present, otherwise falls
## back to the desktop rig. Everything downstream talks to the rig through
## the same interface so systems and tests never know which one is active.
extends Node3D

const XR_RIG := preload("res://scenes/player/xr_rig.tscn")
const DESKTOP_RIG := preload("res://scenes/player/desktop_rig.tscn")
const HAND_CONTROLLER_INPUT := preload("res://src/interaction/hand_controller_input.gd")
const MISSION_PATH := "res://assets/data/missions/gemini_4/mission.json"

@onready var _cabin: Node3D = $CabinBlockout
@onready var _player_anchor: Node3D = $PlayerAnchor
@onready var _hud: Label = $Hud/Label
@onready var _cabin_light: OmniLight3D = $CabinLight
@onready var _dynamics: Dynamics = $Dynamics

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
	var hci := HAND_CONTROLLER_INPUT.new()
	hci.name = "HandControllerInput"
	if _xr_interface:
		hci.left_hand_path = _rig.get_node("LeftHand").get_path()
		hci.right_hand_path = _rig.get_node("RightHand").get_path()
	add_child(hci)
	Mission.load_file(MISSION_PATH).start_in_orbit(_dynamics)
	Bus.subscribe("elec.cabin_lights.on", func(on): _cabin_light.visible = bool(on))


## Every control and display comes from assets/data/cockpit/controls.csv.
func _populate_panels() -> void:
	var layout := CockpitLayout.load_default()
	if not layout.validate(_cabin.datum):
		for e in layout.errors:
			push_error("controls.csv: " + e)
	layout.build(_cabin)


func _try_start_xr() -> Node3D:
	_xr_interface = XRServer.find_interface("OpenXR")
	if _xr_interface == null or not _xr_interface.initialize():
		_xr_interface = null
		return null
	get_viewport().use_xr = true
	# VR headsets manage their own refresh; don't let the compositor vsync.
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	print("Main: OpenXR initialised")
	return XR_RIG.instantiate()


func _process(_delta: float) -> void:
	_hud.text = "GET %s   rate %sx%s   main bus %.1f V   alt %.0f nmi   %.0f ft/s   lat %.1f lon %.1f\nrates r/p/y %.2f %.2f %.2f deg/s   ACE %s   OAMS %.1f kg" % [
		SimClock.get_display(), SimClock.rate, "   PAUSED" if SimClock.paused else "",
		Bus.get_value("elec.bus.main.volts", 0.0),
		Units.m_to_nmi(Bus.get_value("dyn.alt_m", 0.0)), Units.m_to_ft(Bus.get_value("dyn.speed_mps", 0.0)),
		Bus.get_value("dyn.lat_deg", 0.0), Bus.get_value("dyn.lon_deg", 0.0),
		Bus.get_value("guid.rate.roll", 0.0), Bus.get_value("guid.rate.pitch", 0.0), Bus.get_value("guid.rate.yaw", 0.0),
		"ON" if Bus.get_value("ace.active", false) else "off", Bus.get_value("prop.oams.qty_kg", 0.0)]


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("sim_pause"):
		SimClock.paused = not SimClock.paused
	elif event.is_action_pressed("sim_time_faster"):
		SimClock.faster()
	elif event.is_action_pressed("sim_time_slower"):
		SimClock.slower()
	elif event.is_action_pressed("recenter") and _rig.has_method("recenter"):
		_rig.recenter()
