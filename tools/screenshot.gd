## Renders the main scene from the command pilot eye point and saves PNGs.
## Usage: godot --path . tools/screenshot.tscn -- out_dir [reference]
## With "reference", only the reference-photo views are rendered.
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
## the seat-view comparison (docs/SEAT_VIEW_OVERLAY.md): camera position,
## look target and image-up in the cabin frame, and vertical FOV. The poses
## are hand-fitted to landmarks, not solved cameras: do not measure on them.
const REFERENCE_HATCH_OPEN_DEG := 90.0
const REFERENCE_VIEWS := {
	# S65-29642: crew awaiting liftoff. Both face image-right, turned
	# slightly toward the camera, with the centre hatch sill along the top:
	# the camera is in the right hatch opening, forward of the helmets,
	# looking aft and inboard beneath the sill.
	"ref_s65_29642_hatch_down": {"position": Vector3(0.62, 0.50, -0.35), "target": Vector3(-0.10, 0.20, 0.05), "up": Vector3(0, 1, 0), "fov": 47.0, "open_deg": REFERENCE_HATCH_OPEN_DEG},
	# S65-29650 / 65-H-274: fisheye from the white room, on the hatch side
	# and toward the nose, which is at the bottom of the frame.
	"ref_s65_29650_fisheye_aft": {"position": Vector3(0.0, 1.60, -1.20), "target": Vector3(0.0, 0.20, 0.0), "up": Vector3(0, 0, 1), "fov": 120.0, "open_deg": REFERENCE_HATCH_OPEN_DEG},
	# S65-30548/9: in flight, from the command pilot's seat across to the
	# pilot; the right hatch window frame is at the top left of the photo.
	"ref_s65_30548_across": {"position": Vector3(-0.10, -0.05, -0.20), "target": Vector3(0.42, 0.40, -0.05), "up": Vector3(0, 1, 0), "fov": 49.0, "open_deg": 0.0},
}


# Detents, not relative actuations. A changed default or move to another
# panel must not change what the camera captures.
const FLIGHT_CONTROLS := {
	"MainBatt1": "ON", "MainBatt2": "ON", "MainBatt3": "ON", "SquibBatt1": "ON",
	"CabinLights": "WHT", "CtlPwrOams": "ATT", "PlatformMode": "SEF",
	"AttControl": "RATE CMD", "SeqLightsTest": "OFF",
}


func _pose_controls(main: Node) -> bool:
	for id in FLIGHT_CONTROLS:
		var control: Node = main._controls.get(id)
		if control == null or not control.has_method("set_position_index"):
			push_error("Missing review control " + id)
			return false
		var detent: int = control.labels.find(FLIGHT_CONTROLS[id])
		if detent < 0:
			push_error("Missing detent for " + id)
			return false
		control.set_position_index(detent)
		if control.position_index != detent or Bus.get_value(control.channel) != control.value_at(detent):
			push_error("Unexpected switch position for " + id)
			return false
	return true


func _hatches(cabin: Node3D, degrees: float) -> void:
	for side in [["HatchL", -1.0], ["HatchR", 1.0]]:
		var hinge: Node3D = cabin.get_node(side[0])
		hinge.basis = Basis(Vector3.RIGHT, -deg_to_rad(cabin.datum.hatch_tilt_deg)) \
			* Basis(Vector3.BACK, -side[1] * deg_to_rad(degrees))


var _resolution: Vector2i
var _failed := false


func _capture(path: String) -> void:
	for i in 4:
		await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	if image == null or image.get_size() != _resolution or image.save_png(path) != OK:
		push_error("Capture failed or viewport changed, expected %s for %s" % [_resolution, path])
		_failed = true
	else:
		print("saved ", path)


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir := args[0] if args.size() > 0 else "screenshots"
	DirAccess.make_dir_recursive_absolute(out_dir)
	SimClock.manual = true
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	# Check the uploaded transform on a real renderer. A headless dummy
	# returns identity for all MultiMesh instances.
	var battery: Node3D = main._controls["MainBatt1"]
	var flange: Node3D = battery.get_node("Flange")
	var batch := battery.get_parent().get_node_or_null("FlangeInstances") as MultiMeshInstance3D
	var aligned := false
	if batch != null:
		for i in batch.multimesh.instance_count:
			var xf := batch.global_transform * batch.multimesh.get_instance_transform(i)
			if xf.is_equal_approx(flange.global_transform):
				aligned = true
	if not aligned:
		push_error("Battery flange moved during instancing")
		get_tree().quit(1)
		return
	_resolution = Vector2i(get_viewport().get_visible_rect().size)
	print("Viewport ", _resolution, " ", RenderingServer.get_current_rendering_method())
	var reference_only := args.size() > 1 and args[1] == "reference"
	if not reference_only:
		await _capture(out_dir.path_join("first_load.png"))
		var comfort: Node = main._rig.get_node("Camera3D/Comfort")
		var original: bool = comfort.authentic
		comfort.authentic = true
		comfort.update_from_bus()
		await _capture(out_dir.path_join("authentic.png"))
		comfort.authentic = original
		comfort.update_from_bus()
	if not _pose_controls(main):
		get_tree().quit(1)
		return
	# Move into daylight, fly heads-down (rolled 180) so the hatch windows
	# face the Earth, then pitch the nose up 25 degrees so the FDAI shows it.
	var dyn: Dynamics = main.get_node("Dynamics")
	# Staged review pose, avoiding 120,000 unrelated systems ticks.
	dyn.orbit.propagate(2400.0 - SimClock.get_seconds, 1.0)
	SimClock.get_seconds = 2400.0
	dyn.align_lvlh()
	dyn.attitude.q = (dyn.attitude.q * Quaternion(Vector3(1, 0, 0), PI) * Quaternion(Vector3(0, 1, 0), deg_to_rad(25.0))).normalized()
	SimClock.advance(0.1)
	if not main.get_node("CabinLight").visible or not Bus.get_value("guid.indicator.valid", false):
		push_error("Expected a powered cabin and a valid attitude sample")
		get_tree().quit(1)
		return
	print("Seat views GET %.2f, controls %s" % [SimClock.get_seconds, FLIGHT_CONTROLS])
	var cam: Camera3D = main.get_node("PlayerAnchor").get_child(0).get_node("Camera3D")
	main.get_node("Hud").visible = false   # captures show the cabin, not the debug text
	main.get_node("Presentation/CockpitGuide").set_capture_visible(false)
	for view in ([] if reference_only else VIEWS.keys()):
		cam.rotation = VIEWS[view]
		await _capture(out_dir.path_join(view + ".png"))
	var eye_fov := cam.fov
	var cabin: Node3D = main.get_node("CabinBlockout")
	for view in REFERENCE_VIEWS:
		var v: Dictionary = REFERENCE_VIEWS[view]
		_hatches(cabin, v.open_deg)
		cam.global_position = cabin.to_global(v["position"])
		cam.look_at(cabin.to_global(v["target"]), cabin.global_basis * v["up"])
		cam.fov = v["fov"]
		await _capture(out_dir.path_join(view + ".png"))
	cam.position = Vector3.ZERO
	cam.rotation = Vector3.ZERO
	cam.fov = eye_fov
	if reference_only:
		get_tree().quit(1 if _failed else 0)
		return
	# Supplemental geometry review with neutral diffuse light. The six seated
	# flight views above retain their original camera and lighting. These are
	# inspection poses, not solved NASM cameras or flight-lighting evidence.
	_hatches(cabin, REFERENCE_HATCH_OPEN_DEG)
	var environment: Environment = main.get_node("WorldEnvironment").environment
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.8, 0.8, 0.8)
	environment.ambient_light_energy = 0.65
	for light in main.find_children("*", "DirectionalLight3D", true, false):
		light.visible = false
	var inspection_light := OmniLight3D.new()
	inspection_light.position = Vector3(0, 0.9, 0.25)
	inspection_light.light_energy = 0.7
	inspection_light.omni_range = 3.0
	main.add_child(inspection_light)
	var inspections := {
		"inspection_forward_assembly": {"position": Vector3(0, 0.28, 0.28), "target": Vector3(0, 0.06, -0.65), "fov": 65.0},
		"inspection_centre_equipment": {"position": Vector3(0, 0.22, -0.03), "target": Vector3(0, 0.19, -0.69), "fov": 65.0},
		# The wing and bank poses follow the 2026-09-27 wing / side-plate move.
		"inspection_right_equipment": {"position": Vector3(0.42, 0.295, -0.11), "target": Vector3(0.42, 0.155, -0.65), "fov": 56.0},
		"inspection_left_bank": {"position": Vector3(-0.16, 0.18, -0.26), "target": Vector3(-0.63, 0.06, -0.4564), "fov": 56.0},
		"inspection_right_bank": {"position": Vector3(0.16, 0.18, -0.26), "target": Vector3(0.63, 0.06, -0.4564), "fov": 56.0},
		"inspection_overhead": {"position": Vector3(0, 0.30, 0.20), "target": Vector3(0, 0.615, -0.3556), "fov": 65.0},
		# Inside the open hatch leaves so the physical leaves do not obscure
		# the seat review. Both close views retain the full cabin geometry.
		"inspection_seats_and_sills": {"position": Vector3(0, 0.40, -0.40), "target": Vector3(0, 0.06, 0.28), "fov": 80.0},
		"inspection_command_seat": {"position": Vector3(-0.36, 0.35, -0.45), "target": Vector3(-0.42, 0.12, 0.30), "fov": 70.0},
		"inspection_pilot_seat": {"position": Vector3(0.36, 0.35, -0.45), "target": Vector3(0.42, 0.12, 0.30), "fov": 70.0},
	}
	for view in inspections:
		var pose: Dictionary = inspections[view]
		cam.global_position = pose["position"]
		cam.look_at(pose["target"], Vector3.UP)
		cam.fov = pose["fov"]
		await _capture(out_dir.path_join(view + ".png"))
	# Closed-leaf review from both unchanged design eyes. The installed
	# overhead must be inspected with the real leaves present, not only
	# through open museum-style hatches or from a centred floating camera.
	_hatches(cabin, 0.0)
	var overhead: Node3D = cabin.panel_node("OverheadPanel")
	for seat in [["command", -1.0], ["pilot", 1.0]]:
		var eye: Vector3 = cabin.datum.eye_point_cmd
		eye.x = absf(eye.x) * float(seat[1])
		cam.global_position = cabin.to_global(eye)
		cam.look_at(overhead.global_position, Vector3.UP)
		cam.fov = 65.0
		await _capture(out_dir.path_join("inspection_closed_%s_overhead.png" % seat[0]))
	get_tree().quit(1 if _failed else 0)
