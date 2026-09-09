## Entry point. Initialises OpenXR if a runtime is present, otherwise falls
## back to the desktop rig. Everything downstream talks to the rig through
## the same interface so systems and tests never know which one is active.
extends Node3D

const XR_RIG := preload("res://scenes/player/xr_rig.tscn")
const DESKTOP_RIG := preload("res://scenes/player/desktop_rig.tscn")

@onready var _cabin: CabinBlockout = $CabinBlockout
@onready var _player_anchor: Node3D = $PlayerAnchor
@onready var _hud: Label = $Hud/Label

var _xr_interface: XRInterface
var _rig: Node3D


func _ready() -> void:
	# The cabin datum owns crew placement. Player rigs only compensate for the
	# user's tracked/seated height; they must never move cabin geometry.
	_player_anchor.position = _cabin.get_command_pilot_seat_anchor()
	_rig = _try_start_xr()
	if _rig == null:
		_rig = DESKTOP_RIG.instantiate()
		print("Main: no OpenXR runtime, using desktop rig")
	_rig.set("design_eye_height", _cabin.design_eye_height)
	_player_anchor.add_child(_rig)
	Bus.set_value("player.rig", "xr" if _xr_interface else "desktop")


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
	_hud.text = "GET %s   rate %sx%s   M1A ESTIMATED GEOMETRY" % [
		SimClock.get_display(), SimClock.rate, "   PAUSED" if SimClock.paused else ""]


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("sim_pause"):
		SimClock.paused = not SimClock.paused
	elif event.is_action_pressed("sim_time_faster"):
		SimClock.faster()
	elif event.is_action_pressed("sim_time_slower"):
		SimClock.slower()
	elif event.is_action_pressed("recenter") and _rig.has_method("recenter"):
		_rig.recenter()
