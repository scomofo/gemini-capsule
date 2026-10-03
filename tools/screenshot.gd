## Renders the main scene from the command pilot eye point and saves PNGs.
## Usage: godot --path . tools/screenshot.tscn -- out_dir [reference|reference-variants]
## With "reference", only the reference-photo views are rendered.
## "reference-variants" also repeats the in-flight pose with open hatches.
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
	"ref_s65_29642_hatch_down": {"position": Vector3(0.62, 0.50, -0.35), "target": Vector3(-0.10, 0.20, 0.05), "up": Vector3(0, 1, 0), "fov": 47.0, "hatch_deg": 90.0, "photo": "S65-29642"},
	# S65-29650 / 65-H-274: fisheye from the white room, on the hatch side
	# and toward the nose, which is at the bottom of the frame.
	"ref_s65_29650_fisheye_aft": {"position": Vector3(0.0, 1.60, -1.20), "target": Vector3(0.0, 0.20, 0.0), "up": Vector3(0, 0, 1), "fov": 120.0, "hatch_deg": 90.0, "photo": "S65-29650"},
	# S65-30548/9: in flight, from the command pilot's seat across to the
	# pilot; the right hatch window frame is at the top left of the photo.
	"ref_s65_30548_across": {"position": Vector3(-0.10, -0.05, -0.20), "target": Vector3(0.42, 0.40, -0.05), "up": Vector3(0, 1, 0), "fov": 49.0, "hatch_deg": 0.0, "photo": "S65-30548"},
}


func _ready() -> void:
	# A matched comparison must not fly on while rendering successive states.
	SimClock.manual = true
	var args := OS.get_cmdline_user_args()
	var out_dir := args[0] if args.size() > 0 else "screenshots"
	DirAccess.make_dir_recursive_absolute(out_dir)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	# Power the cabin so the lamps and cabin light are visible.
	#
	# Which panel a control sits on is read from controls.csv rather than
	# written here. These switches used to be on LeftSwitchPanel together;
	# the source-backed layout put the batteries on the right switch plate
	# (since merged into RightCircuitBreakerPanel, as sheet 4 draws it) and
	# AttControl on the Pedestal, and this tool went on asking the old panel
	# for them until it crashed on a null node. A screenshot tool that
	# duplicates the panel layout will break every time the layout is
	# corrected, which is the opposite of what it is for.
	var cabin_root: Node = main.get_node("CabinBlockout")
	var panel_of := _control_panels()
	for entry in [["MainBatt1", 1], ["MainBatt2", 1], ["MainBatt3", 1],
			["SquibBatt1", 1], ["CabinLights", 1], ["CtlPwrOams", 1], ["PlatformMode", 2], ["AttControl", 1]]:
		_actuate(cabin_root, panel_of, str(entry[0]), int(entry[1]))
	_press(cabin_root, panel_of, "LampTest")
	# Move into daylight, fly heads-down (rolled 180) so the hatch windows
	# face the Earth, then pitch the nose up 25 degrees so the FDAI shows it.
	var dyn: Dynamics = main.get_node("Dynamics")
	SimClock.advance(2400.0)
	dyn.align_lvlh()
	dyn.attitude.q = (dyn.attitude.q * Quaternion(Vector3(1, 0, 0), PI) * Quaternion(Vector3(0, 1, 0), deg_to_rad(25.0))).normalized()
	SimClock.advance(0.1)
	var cam: Camera3D = main.get_node("PlayerAnchor").get_child(0).get_node("Camera3D")
	main.get_node("Hud").visible = false   # captures show the cabin, not the debug text
	main.get_node("Presentation/CockpitGuide").set_capture_visible(false)
	var variants := args.size() > 1 and args[1] == "reference-variants"
	var reference_only := variants or (args.size() > 1 and args[1] == "reference")
	for view in ([] if reference_only else VIEWS.keys()):
		cam.rotation = VIEWS[view]
		for i in range(4):
			await get_tree().process_frame
		var img := get_viewport().get_texture().get_image()
		img.save_png("%s/%s.png" % [out_dir, view])
		print("saved %s/%s.png" % [out_dir, view])
	var eye_fov := cam.fov
	var cabin: Node3D = main.get_node("CabinBlockout")
	var reference_views := REFERENCE_VIEWS.duplicate(true)
	if variants:
		var open: Dictionary = REFERENCE_VIEWS["ref_s65_30548_across"].duplicate(true)
		open["hatch_deg"] = REFERENCE_HATCH_OPEN_DEG
		reference_views["ref_s65_30548_across_open90"] = open
	var records := []
	for view in reference_views:
		var v: Dictionary = reference_views[view]
		# Prelaunch/simulator photographs use open leaves. The in-flight
		# counterpart uses closed leaves; preserve the old 90-degree setup
		# as a labelled comparison at the identical camera, never a datum fit.
		_set_hatches(cabin, v["hatch_deg"])
		cam.global_position = cabin.to_global(v["position"])
		cam.look_at(cabin.to_global(v["target"]), cabin.global_basis * v["up"])
		cam.fov = v["fov"]
		for i in range(4):
			await get_tree().process_frame
		var img := get_viewport().get_texture().get_image()
		var path := "%s/%s.png" % [out_dir, view]
		img.save_png(path)
		var photo := "res://reference/NASA-IMG/%s.jpg" % v["photo"]
		records.append({"file": str(view) + ".png", "sha256": FileAccess.get_sha256(path),
			"get_s": SimClock.get_seconds,
			"photo": photo, "photo_sha256": FileAccess.get_sha256(photo),
			"size": [img.get_width(), img.get_height()], "fov_deg": cam.fov,
			"position_cabin": _xyz(v["position"]), "target_cabin": _xyz(v["target"]), "up_cabin": _xyz(v["up"]),
			"camera_global": _pose(cam.global_transform), "hatch_deg": v["hatch_deg"],
			"hatch_left": _pose(cabin.get_node("HatchL").transform),
			"hatch_right": _pose(cabin.get_node("HatchR").transform)})
		print("saved " + path)
	var record := FileAccess.open(out_dir.path_join("reference-captures.json"), FileAccess.WRITE)
	record.store_string(JSON.stringify({"version": 1, "renderer": RenderingServer.get_current_rendering_method(),
		"engine": Engine.get_version_info()["string"], "get_s": SimClock.get_seconds,
		"datum_sha256": FileAccess.get_sha256("res://src/cabin/cabin_datum.gd"),
		"script_sha256": FileAccess.get_sha256("res://tools/screenshot.gd"),
		"camera_confidence": "hand-fitted; not a solved metric camera", "captures": records}, "\t"))
	record.close()
	cam.position = Vector3.ZERO
	cam.rotation = Vector3.ZERO
	cam.fov = eye_fov
	if reference_only:
		get_tree().quit()
		return
	_set_hatches(cabin, REFERENCE_HATCH_OPEN_DEG)
	# Supplemental geometry review with neutral diffuse light. The six seated
	# flight views above retain their original camera and lighting. These are
	# inspection poses, not solved NASM cameras or flight-lighting evidence.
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
		for i in range(4):
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out_dir, view])
		print("saved %s/%s.png" % [out_dir, view])
	# Closed-leaf review from both unchanged design eyes. The installed
	# overhead must be inspected with the real leaves present, not only
	# through open museum-style hatches or from a centred floating camera.
	for hatch_name in ["HatchL", "HatchR"]:
		var hinge: Node3D = cabin.get_node(hatch_name)
		hinge.basis = Basis(Vector3.RIGHT, -deg_to_rad(cabin.datum.hatch_tilt_deg))
	var overhead: Node3D = cabin.panel_node("OverheadPanel")
	for seat in [["command", -1.0], ["pilot", 1.0]]:
		var eye: Vector3 = cabin.datum.eye_point_cmd
		eye.x = absf(eye.x) * float(seat[1])
		cam.global_position = cabin.to_global(eye)
		cam.look_at(overhead.global_position, Vector3.UP)
		cam.fov = 65.0
		for i in range(4):
			await get_tree().process_frame
		var path := "%s/inspection_closed_%s_overhead.png" % [out_dir, seat[0]]
		get_viewport().get_texture().get_image().save_png(path)
		print("saved " + path)
	get_tree().quit()


func _set_hatches(cabin: Node3D, degrees: float) -> void:
	for side in [["HatchL", -1.0], ["HatchR", 1.0]]:
		var hinge: Node3D = cabin.get_node(side[0])
		hinge.basis = Basis(Vector3.RIGHT, -deg_to_rad(cabin.datum.hatch_tilt_deg)) \
			* Basis(Vector3.BACK, -side[1] * deg_to_rad(degrees))


func _xyz(v: Vector3) -> Array:
	return [v.x, v.y, v.z]


func _pose(t: Transform3D) -> Dictionary:
	return {"origin": _xyz(t.origin), "basis": [_xyz(t.basis.x), _xyz(t.basis.y), _xyz(t.basis.z)]}


## Control name -> panel name, read from the cockpit data contract so this
## tool follows the layout instead of restating it.
func _control_panels() -> Dictionary:
	var out := {}
	var f := FileAccess.open("res://assets/data/cockpit/controls.csv", FileAccess.READ)
	if f == null:
		push_warning("screenshot: cannot read controls.csv; cabin will be unpowered")
		return out
	var first := true
	while not f.eof_reached():
		var row := f.get_csv_line()
		if first:
			first = false
			continue
		if row.size() >= 2 and row[0] != "":
			out[row[0]] = row[1]
	f.close()
	return out


func _control_node(cabin: Node, panel_of: Dictionary, control: String) -> Node:
	if not panel_of.has(control):
		push_warning("screenshot: %s is not in controls.csv; skipping" % control)
		return null
	var panel: Node = cabin.panel_node(str(panel_of[control]))
	if panel == null:
		push_warning("screenshot: panel %s not built; skipping %s" % [panel_of[control], control])
		return null
	var node := panel.get_node_or_null(NodePath(control))
	if node == null:
		push_warning("screenshot: %s not found on %s; skipping" % [control, panel_of[control]])
	return node


func _actuate(cabin: Node, panel_of: Dictionary, control: String, value: int) -> void:
	var node := _control_node(cabin, panel_of, control)
	if node != null and node.has_method("actuate"):
		node.actuate(value)


func _press(cabin: Node, panel_of: Dictionary, control: String) -> void:
	var node := _control_node(cabin, panel_of, control)
	if node != null and node.has_method("press"):
		node.press()
