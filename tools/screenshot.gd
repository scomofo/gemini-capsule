## Renders the main scene from the command pilot eye point and saves PNGs.
## Usage: godot --path . tools/screenshot.tscn -- out_dir
## Needs a display (use xvfb-run on CI/headless machines).
extends Node

## Seat views: camera at the command pilot design eye, rotation only.
const VIEWS := {
	"forward": Vector3(0, 0, 0),
	"panel_close": Vector3(deg_to_rad(-12), deg_to_rad(12), 0),
	"left": Vector3(0, deg_to_rad(70), 0),
	"up": Vector3(deg_to_rad(60), 0, 0),
	"window": Vector3(deg_to_rad(52), 0, 0),
	"right": Vector3(0, deg_to_rad(-70), 0),
}

## Reference-photo viewpoints (docs/GEMINI4_SEAT_VIEW_REFERENCES.md) for
## qualitative side-by-side QA. Camera offset from the design eye in the
## cabin frame, rotation, and vertical FOV. The poses are estimates of the
## photographers' positions, not solved cameras: do not measure on them.
const REFERENCE_HATCH_OPEN_DEG := 90.0
const REFERENCE_VIEWS := {
	# S65-29642: crew awaiting liftoff, shot from above the open hatches
	# looking down at both seats.
	"ref_s65_29642_hatch_down": {"offset": Vector3(0.42, 1.10, -0.10), "rotation": Vector3(deg_to_rad(-85), 0, 0), "fov": 65.0},
	# S65-29650 / 65-H-274: fisheye from the forward end of the cabin
	# looking aft at both crew members and the panels.
	"ref_s65_29650_fisheye_aft": {"offset": Vector3(0.42, 0.55, -0.62), "rotation": Vector3(deg_to_rad(-25), PI, 0), "fov": 110.0},
	# S65-30548/9: in-flight, from the command pilot seat toward the pilot.
	"ref_s65_30548_across": {"offset": Vector3(-0.10, 0.05, 0.05), "rotation": Vector3(deg_to_rad(-5), deg_to_rad(-60), 0), "fov": 75.0},
}


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir := args[0] if args.size() > 0 else "screenshots"
	DirAccess.make_dir_recursive_absolute(out_dir)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	# Power the cabin so the lamps and cabin light are visible.
	var panel: Node = main.get_node("CabinBlockout").panel_node("LeftSwitchPanel")
	panel.get_node("MainBatt1").actuate(1)
	panel.get_node("MainBatt2").actuate(1)
	panel.get_node("MainBatt3").actuate(1)
	panel.get_node("MainBatt2").actuate(1)
	panel.get_node("SquibBatt1").actuate(1)
	panel.get_node("CabinLights").actuate(1)
	panel.get_node("AcePower").actuate(1)
	panel.get_node("AttControl").actuate(1)
	panel.get_node("AttControl").actuate(1)
	panel.get_node("LampTest").press()
	# Move into daylight, fly heads-down (rolled 180) so the hatch windows
	# face the Earth, then pitch the nose up 25 degrees so the FDAI shows it.
	var dyn: Dynamics = main.get_node("Dynamics")
	SimClock.advance(2400.0)
	dyn.align_lvlh()
	dyn.attitude.q = (dyn.attitude.q * Quaternion(Vector3(1, 0, 0), PI) * Quaternion(Vector3(0, 1, 0), deg_to_rad(25.0))).normalized()
	SimClock.advance(0.1)
	var cam: Camera3D = main.get_node("PlayerAnchor").get_child(0).get_node("Camera3D")
	main.get_node("Hud").visible = false   # captures show the cabin, not the debug text
	for view in VIEWS:
		cam.rotation = VIEWS[view]
		for i in range(4):
			await get_tree().process_frame
		var img := get_viewport().get_texture().get_image()
		img.save_png("%s/%s.png" % [out_dir, view])
		print("saved %s/%s.png" % [out_dir, view])
	var eye_fov := cam.fov
	# The reference photographs were taken with both hatches open.
	var cabin: Node3D = main.get_node("CabinBlockout")
	for side in [["HatchL", -1.0], ["HatchR", 1.0]]:
		var hinge: Node3D = cabin.get_node(side[0])
		hinge.basis = Basis(Vector3.RIGHT, -deg_to_rad(cabin.datum.hatch_tilt_deg)) \
			* Basis(Vector3.BACK, side[1] * deg_to_rad(REFERENCE_HATCH_OPEN_DEG))
	for view in REFERENCE_VIEWS:
		var v: Dictionary = REFERENCE_VIEWS[view]
		cam.position = v["offset"]
		cam.rotation = v["rotation"]
		cam.fov = v["fov"]
		for i in range(4):
			await get_tree().process_frame
		var img := get_viewport().get_texture().get_image()
		img.save_png("%s/%s.png" % [out_dir, view])
		print("saved %s/%s.png" % [out_dir, view])
	cam.position = Vector3.ZERO
	cam.fov = eye_fov
	get_tree().quit()
