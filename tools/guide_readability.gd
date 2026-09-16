## Render the actual guide and exercise its GUI clicks. Run with a display:
## godot --xr-mode off --path . tools/guide_readability.tscn -- output_directory
extends Node

var main: Node
var out_dir: String
@onready var root: Window = get_tree().root


func _ready() -> void:
	call_deferred("_run")


func _frames(count: int = 5) -> void:
	for i in range(count):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw


func _capture(name: String) -> void:
	await _frames()
	root.get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	print("Saved ", name)


func _click(button: Control) -> void:
	var point := button.get_global_rect().get_center()
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = point
		event.global_position = point
		event.pressed = down
		root.push_input(event, true)
		await get_tree().process_frame
	await _frames()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else "guide-screenshots"
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.size = Vector2i(1280, 720)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _frames()
	main._rig.get_node("Camera3D/Comfort").authentic = false
	main._rig.get_node("Camera3D/Comfort").update_from_bus()
	SimClock.advance(0.5)
	SimClock.paused = true
	var guide: Node = main._guide
	await _capture("checklist_1280")
	var epoch: int = Bus.command_epoch
	for i in range(3):
		await _click(guide._continue)
	if main.get_node("Presentation/ChecklistAssist").step != 3:
		push_error("GUI Continue did not reach the first control")
		get_tree().quit(1)
		return
	await _click(guide._find)
	if not main._rig.is_inspecting() or epoch != Bus.command_epoch:
		push_error("Find failed to inspect without actuation")
		get_tree().quit(1)
		return
	await _capture("battery_control_zoom")
	main._rig.set_zoom_factor(9.5)
	await _capture("battery_fine_print")
	main._rig.end_inspection()
	root.size = Vector2i(1024, 600)
	guide.restart()
	await _capture("checklist_1024")
	guide.select_index(1)
	await _capture("checklist_starting_conditions")
	guide.toggle()
	await _capture("checklist_collapsed")
	main._rig.set_zoom_factor(2.0)
	await _capture("free_zoom")
	main._rig.end_inspection()
	guide.set_capture_visible(false)
	var xr_reader: Node = load("res://src/presentation/cockpit_guide.gd").new()
	add_child(xr_reader)
	xr_reader.setup(main.get_node("Presentation/ChecklistAssist"), main._controls,
		main._rig, main._rig.get_node("Camera3D"), true, guide.catalog)
	xr_reader.read_control("RcsActivate")
	await _capture("xr_reading_card_desktop_preview")
	print("Guide GUI clicks and read-only Find passed")
	get_tree().quit()
