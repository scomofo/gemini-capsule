## Exercise the actual viewport and save screenshots with a display.
## godot --xr-mode off --path . tools/operations_acceptance.tscn -- output_dir
extends Node

var main: Node
var folder: String
var failed := false
@onready var screen := get_tree().root


func _ready() -> void:
	_run.call_deferred()


func _frames(n := 3) -> void:
	for i in n:
		await get_tree().process_frame


func _check(passed: bool, label: String) -> void:
	if not passed:
		failed = true
		push_error("Operations UI failure · " + label)


func _capture(label: String) -> void:
	await _frames()
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		_check(screen.get_texture().get_image().save_png(folder.path_join(label + ".png")) == OK, label)


func _click(item: Control) -> void:
	var point := item.get_global_rect().get_center()
	for down in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.position = point
		ev.global_position = point
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = down
		screen.push_input(ev, true)
		await _frames(1)
	await _frames(2)


func _key(code: Key) -> void:
	for down in [true, false]:
		var ev := InputEventKey.new()
		ev.physical_keycode = code
		ev.keycode = code
		ev.pressed = down
		screen.push_input(ev, true)
		await _frames(1)
	await _frames(2)


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0] if args.size() else "user://operations-check"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	SimClock.manual = true
	screen.size = Vector2i(1280, 720)
	main = load("res://scenes/main.tscn").instantiate()
	main._checkpoint_path = folder.path_join("operations-smoke.json")
	main._starting_preferences = {"mode": "assisted"}
	add_child(main)
	await _frames()
	var epoch := Bus.command_epoch
	var console: Node = main._ops
	await _click(main._guide._panel.find_child("Operations", true, false))
	_check(console.panel.visible, "Open from guide")
	if failed:
		get_tree().quit(1)
		return
	await _key(KEY_P)
	_check(SimClock.paused, "Pause while inspecting")
	await _key(KEY_P)
	_check(not SimClock.paused, "Resume while inspecting")
	for page in console.PAGE_FILES:
		await _click(console._nav[page])
		_check(console.page == page, "Navigate to " + page)
		if failed:
			get_tree().quit(1)
			return
		_check(screen.get_visible_rect().encloses(console.panel.get_global_rect()), "Fit " + page)
		_check(console._status.size.y >= 20, "Readable status on " + page)
		if page == "Orbital lab":
			var lab: Node = console.pages[page]
			lab.launch("g8")
			await _click(lab._go)
			_check(SimClock.paused, "Exercise clock")
		await _capture(page)
		if page == "Tracking":
			await _click(console.pages.Tracking._mode_buttons[1])
			await _capture("Landing")
	_check(not SimClock.paused, "Release capsule clock")
	await _key(KEY_ESCAPE)
	_check(not console.panel.visible and main._guide.is_shown(), "Return to cockpit")
	_check(epoch == Bus.command_epoch, "Navigation must leave spacecraft controls untouched")
	await _key(KEY_F3)
	_check(console.panel.visible and console.page == "Missions", "F3 opens missions")
	if not failed:
		var page: Node = console.pages.Missions
		page._length.select(1)
		page._length.item_selected.emit(1)
		await _click(page._start)
		_check(page._pending == "new", "Confirm before replacing flight")
		# The original node leaves the tree on the deferred replacement.
		main.flight_restarted.connect(func(scene): main = scene)
		await _click(page._start)
		_check(main._sequencer.phase == "prelaunch", "New pad flight")
		_check(main._ops.warp.duration == 1, "One-orbit preset")
		_check(main._guide.assist.path == main.FULL_FLIGHT, "Continuous checklist")
		main._ops.open("Readiness")
		_check(main._ops.pages.Readiness._id == "Sect1Pwr", "Locate agrees with the first pad step")
		main._ops.close()
		await _capture("Prelaunch")
	if not failed:
		print("Operations pages, input isolation, time controls and verified new flight passed")
	get_tree().quit(1 if failed else 0)
