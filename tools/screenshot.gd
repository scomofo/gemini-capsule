## Renders the main scene from the command pilot eye point and saves PNGs.
## Usage: godot --path . tools/screenshot.tscn -- out_dir
## Needs a display (use xvfb-run on CI/headless machines).
extends Node

const VIEWS := {
	"forward": Vector3(0, 0, 0),
	"panel_close": Vector3(deg_to_rad(-12), deg_to_rad(12), 0),
	"left": Vector3(0, deg_to_rad(70), 0),
	"up": Vector3(deg_to_rad(60), 0, 0),
	"window": Vector3(deg_to_rad(52), 0, 0),
	"right": Vector3(0, deg_to_rad(-70), 0),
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
	for view in VIEWS:
		cam.rotation = VIEWS[view]
		for i in range(4):
			await get_tree().process_frame
		var img := get_viewport().get_texture().get_image()
		img.save_png("%s/%s.png" % [out_dir, view])
		print("saved %s/%s.png" % [out_dir, view])
	get_tree().quit()
