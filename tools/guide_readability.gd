## Render the actual guide and exercise its GUI clicks. Run with a display:
## godot --xr-mode off --path . tools/guide_readability.tscn -- output_directory
## --headless runs the same input checks without screenshots.
extends Node

var main: Node
var out_dir: String
@onready var root: Window = get_tree().root


func _ready() -> void:
	call_deferred("_run")


func _frames(count: int = 5) -> void:
	for i in range(count):
		await get_tree().process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw


func _capture(name: String) -> void:
	await _frames()
	if DisplayServer.get_name() == "headless":
		return
	root.get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	print("Saved ", name)


func _click(button: Control) -> void:
	await _frames(2)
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


func _key(code: Key, logical_only := false, shifted := false) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = 0 if logical_only else code
		event.pressed = down
		event.shift_pressed = shifted
		root.push_input(event, true)
		await get_tree().process_frame
	await _frames()


func _check_shortcuts(guide: Node, comfort: Node) -> bool:
	var epoch: int = Bus.command_epoch
	var time: float = SimClock.get_seconds
	for logical_only in [false, true]:
		await _key(KEY_C, logical_only)
		if guide.is_shown():
			push_error("C did not close the checklist through Main's actual viewport")
			return false
		await _key(KEY_C, logical_only)
		if not guide._panel.visible:
			push_error("C did not reopen the checklist through Main's actual viewport")
			return false
	comfort.authentic = true
	comfort.update_from_bus()
	await _frames()
	if guide.is_shown() or not guide._reopen.visible:
		push_error("Authentic mode must hide the initial guide but keep its opening button")
		return false
	await _key(KEY_C)
	if not guide._panel.visible or not comfort.authentic:
		push_error("Explicit C must open the checklist without changing Authentic mode")
		return false
	await _capture("checklist_authentic_open")
	await _key(KEY_C)
	await _click(guide._reopen)
	if not guide._panel.visible:
		push_error("The visible Checklist button must also work in Authentic mode")
		return false
	await _key(KEY_C)
	await _key(KEY_C, true, true)
	if guide.selected_index != 1 or not guide.is_shown():
		push_error("Shift+C must select once and open a hidden guide")
		return false
	if Bus.command_epoch != epoch or SimClock.get_seconds != time:
		push_error("Checklist access must not command controls or advance the paused flight")
		return false
	comfort.authentic = false
	comfort.update_from_bus()
	guide.select_index(0)
	print("Checklist keyboard routing, Authentic opening and opening-button click passed")
	return true


func _follow_controls(path: String, stop_at_liftoff := false) -> bool:
	var proc := ProcedureRunner.load_json(path)
	var runner := ProcedureRunner.new(main._runtime)
	# Model a crew who leaves a simulation tick between actions. An automation
	# run can otherwise select AMBER and OFF in the same tick, unlike GUI input.
	for step in proc["steps"]:
		if stop_at_liftoff and step.get("event", "") == "liftoff":
			return true
		var one := proc.duplicate(true)
		one["preconditions"] = []
		one["steps"] = [step]
		if not runner.run(one):
			push_error("Crew checklist action failed: " + "\n".join(runner.failures))
			return false
		SimClock.advance(SimClock.FIXED_DT)
	return true


## Finish the orientation lesson through GUI Find, actual cockpit rays and
## keyboard attitude/menu inputs. No procedure runner operates these steps.
func _complete_familiarization() -> bool:
	var guide: Node = main._guide
	var assist: Node = guide.assist
	guide.select_index(0)
	guide.restart()
	SimClock.manual = true
	SimClock.paused = false
	for iteration in 80:
		if assist.progress()["done"]:
			await _capture("familiarization_complete")
			print("Full familiarization through GUI Find, cockpit wheel, attitude keys and wrist-menu key passed")
			return true
		var step: Dictionary = assist.current()
		var before: int = assist.step
		if assist.can_acknowledge():
			await _click(guide._continue)
		elif step.get("action", "") == "set_control":
			await _click(guide._find)
			await get_tree().physics_frame
			await get_tree().physics_frame
			var control: Node3D = main._controls[step["target"]]
			var camera: Camera3D = main._rig.get_node("Camera3D")
			var point := camera.unproject_position(control.get_node("Touch").global_position)
			if guide._panel.get_global_rect().has_point(point) or main._rig._control_at(point) != control:
				push_error("Find did not leave the actual target clickable: " + str(step["target"]))
				return false
			var wanted: int = control.labels.find(step["value"])
			for throw in 5:
				if control.position_index == wanted:
					break
				var event := InputEventMouseButton.new()
				event.position = point
				event.global_position = point
				event.button_index = MOUSE_BUTTON_WHEEL_UP if wanted > control.position_index else MOUSE_BUTTON_WHEEL_DOWN
				event.pressed = true
				root.push_input(event, true)
				await _frames(2)
			SimClock.advance(SimClock.FIXED_DT)
		elif step.get("target", "") == "guid.rate.pitch":
			var event := InputEventKey.new()
			event.keycode = KEY_K
			event.physical_keycode = KEY_K
			event.pressed = step.has("gt")
			Input.parse_input_event(event)
			Input.flush_buffered_events()
			main.get_node("HandControllerInput")._process(0.0)
			for tick in 100:
				SimClock.advance(0.1)
				if assist.step != before:
					break
		elif step.get("target", "") == "present.menu.visible":
			if not main._menu.is_shown():
				await _key(KEY_M)
			SimClock.advance(SimClock.FIXED_DT)
		else:
			push_error("Unhandled familiarization instruction: " + str(step))
			return false
		guide.refresh()
		if assist.step == before:
			push_error("Crew input did not verify familiarization step " + str(before))
			return false
	push_error("Familiarization exceeded its bounded input sequence")
	return false


func _check_pad_start() -> bool:
	SimClock.manual = true
	var guide: Node = main._guide
	guide.set_capture_visible(true)
	guide.select_index(1)
	if not guide.is_shown():
		await _key(KEY_C)
	var epoch: int = Bus.command_epoch
	var time: float = SimClock.get_seconds
	if guide.offered_start_phase() != "prelaunch" or Bus.get_value("mission.phase") != "orbit_coast":
		push_error("Orbit start must offer the launch pad for the prelaunch guide")
		return false
	await _click(guide._start_flight)
	await _capture("checklist_new_flight_confirmation")
	await _click(guide._cancel_start)
	if Bus.get_value("mission.phase") != "orbit_coast" or Bus.command_epoch != epoch or SimClock.get_seconds != time:
		push_error("Cancelling a new flight must preserve the existing flight")
		return false
	var checkpoint := "user://guide_new_flight_test.json"
	main._checkpoint_path = checkpoint
	if not main._runtime.save_checkpoint(checkpoint):
		push_error("Could not create the new-flight checkpoint preservation fixture")
		return false
	var saved := FileAccess.get_file_as_string(checkpoint)
	var old: Node = main
	var tickers := SimClock.ticker_count()
	old.flight_restarted.connect(func(replacement): main = replacement)
	get_tree().current_scene = old
	await _click(guide._start_flight)
	await _click(guide._confirm_start)
	await _frames()
	if is_instance_valid(old) or get_tree().current_scene != main or SimClock.ticker_count() != tickers:
		push_error("New flight must replace the old scene and tickers completely")
		return false
	guide = main._guide
	if Bus.get_value("mission.phase") != "prelaunch" or bool(Bus.get_value("elec.bus.main.powered", true)) \
			or bool(Bus.get_value("mission.event.sep_booster", false)) or bool(Bus.get_value("mission.event.liftoff", false)):
		push_error("Fresh pad start must have cold power and no stale orbit event history")
		return false
	if guide.selected_index != 1 or not guide.is_shown() or not guide.assist.warning().is_empty():
		push_error("Pad start must reopen the requested prelaunch guide past its starting gate")
		return false
	if main._checkpoint_path != checkpoint or FileAccess.get_file_as_string(checkpoint) != saved:
		push_error("A new flight must preserve the saved checkpoint")
		return false
	DirAccess.remove_absolute(ProjectSettings.globalize_path(checkpoint))
	await _capture("checklist_prelaunch_ready")
	if not _follow_controls("res://assets/data/missions/gemini_4/procedures/prelaunch_power.json"):
		return false
	if not guide.assist.progress()["done"]:
		push_error("The crew must be able to finish the actual prelaunch electrical checklist")
		return false
	guide.select_index(2)
	if not guide.assist.warning().is_empty():
		push_error("Launch guide must continue the same powered prelaunch flight")
		return false
	if not _follow_controls("res://assets/data/missions/gemini_4/procedures/launch_insertion.json", true):
		return false
	await _key(KEY_T)
	SimClock.advance(SimClock.FIXED_DT)
	if Bus.get_value("mission.phase") != "launch" or not bool(Bus.get_value("mission.event.liftoff", false)):
		push_error("T must start liftoff after the crew's launch checklist")
		return false
	# The same action is available from the wrist menu for an orbit checklist.
	main._menu.comfort.authentic = true
	main._menu.comfort.update_from_bus()
	var preferences: Dictionary = main._menu.settings()
	guide.select_index(8)
	main._menu.activate("start_flight")
	main._menu.activate("cancel_start")
	if Bus.get_value("mission.phase") != "launch":
		push_error("Wrist CANCEL must preserve the flight")
		return false
	old = main
	old.flight_restarted.connect(func(replacement): main = replacement)
	main._menu.activate("start_flight")
	main._menu.activate("start_flight")
	await _frames()
	if is_instance_valid(old) or get_tree().current_scene != main or SimClock.ticker_count() != tickers:
		push_error("Repeated new-flight requests must replace, not accumulate, runtime owners")
		return false
	if Bus.get_value("mission.phase") != "orbit_coast" or not bool(Bus.get_value("elec.bus.main.powered", false)) \
			or main._guide.selected_index != 8 or not main._guide.is_shown() or main._menu.settings() != preferences:
		push_error("New orbit flight must restore power, the requested guide and the crew's comfort preferences")
		return false
	print("Confirmed pad start, checkpoint preservation, prelaunch completion and keyboard liftoff passed")
	print("Wrist new-orbit start, cancellation, repeated reset and comfort preservation passed")
	return true


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else "guide-screenshots"
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.size = Vector2i(1280, 720)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _frames()
	var comfort: Node = main._rig.get_node("Camera3D/Comfort")
	comfort.authentic = false
	comfort.update_from_bus()
	SimClock.advance(0.5)
	SimClock.paused = true
	var guide: Node = main._guide
	if not await _check_shortcuts(guide, comfort):
		get_tree().quit(1)
		return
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
	if not await _complete_familiarization():
		get_tree().quit(1)
		return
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
	xr_reader.queue_free()
	await _frames()
	print("Guide GUI clicks and read-only Find passed")
	if not await _check_pad_start():
		get_tree().quit(1)
		return
	get_tree().quit()
