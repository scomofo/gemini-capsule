## Optional whole-flight GUT scenario. Run from the project root after import:
## godot --headless --xr-mode off --path . -s addons/gut/gut_cmdln.gd -gdir= -gtest=res://tools/test_guided_flight.gd -gexit
## Outside the default suite because the full cockpit at 50 Hz takes several
## minutes. Only the current crew input is scripted. All waits, transitions,
## accepted commands and rate changes belong to the running simulation.
extends GutTest

const MAIN := preload("res://scenes/main.tscn")
const FULL := "res://assets/data/missions/gemini_4/full_flight.json"
const FRAME := 0.06

var _run_dir := ""


func after_each() -> void:
	# Let the cockpit release queued guide rows after synchronous stepping.
	await get_tree().process_frame
	if _run_dir.is_empty():
		return
	# Include any transaction files left behind by a failed save.
	for file in DirAccess.get_files_at(_run_dir):
		assert_eq(DirAccess.remove_absolute(_run_dir.path_join(file)), OK)
	assert_eq(DirAccess.remove_absolute(_run_dir), OK)


func test_guided_pad_to_splashdown_with_save_and_retry() -> void:
	Bus.reset()
	SimClock.reset()
	SimClock.manual = true
	var path := "user://guided-flight-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	var directory := ProjectSettings.globalize_path(path)
	if DirAccess.make_dir_absolute(directory) != OK:
		fail_test("Could not create an isolated flight directory")
		return
	_run_dir = directory
	var main: Node = MAIN.instantiate()
	main.start_phase = "prelaunch"
	main._starting_checklist_path = FULL
	main._starting_preferences = {"mode": "guided"}
	main._checkpoint_path = path.path_join("flight.json")
	add_child_autofree(main)
	main._menu.settings_path = path.path_join("comfort.json")
	main.get_node("Presentation/VrAcceptanceRecorder").out_dir = path
	# The test runs synchronously, without a wall-clock audio playback loop.
	main.get_node("Presentation/AudioDirector").action_enabled = false
	main._update_messages(0.0)
	var guide: Node = main._guide.assist
	var flight: Node = main._flight
	assert_true(guide.auto_advance_waits)
	assert_eq(guide.path, FULL)
	assert_eq(flight.retry_count(), 0)

	var runner := ProcedureRunner.new(main._runtime)
	var visited := []
	var saved := false
	var retried := false
	for i in guide.proc.steps.size():
		var st: Dictionary = guide.current()
		if st.is_empty():
			break
		var start: int = guide.step
		var t0 := SimClock.get_seconds
		print("GET %s  %s×  %s  %s" % [SimClock.get_display(), SimClock.rate, guide.title(), guide.step_text()])
		if guide.can_fast_forward():
			assert_true(guide.fast_forwarding)
			assert_eq(SimClock.rate, 10.0)
		if st.get("target") == "mission.event.beco":
			# Change the selected guide and advance time to prove both restore.
			assert_true(guide.fast_forwarding)
			assert_true(flight.save(main._checkpoint_path))
			SimClock.frame(0.1)
			main._guide.select_index(0)
			assert_true(main._load_flight(main._checkpoint_path))
			_check_resume(guide, start, t0)
			saved = true
		if st.get("target") == "AttControl" and st.get("value") == "RE-ENT":
			assert_true(flight.can_retry())
			SimClock.frame(0.1)
			flight.retry()
			_check_resume(guide, start, t0)
			retried = true
		match st.get("action", ""):
			"set_control", "press_control":
				assert_eq(SimClock.rate, 1.0, st.target)
				visited.append(st.target)
				runner._do(st, "crew action")
				SimClock.frame(FRAME)
			"inject_mission_event":
				assert_eq(st.event, "liftoff")
				assert_eq(SimClock.rate, 1.0)
				main._menu.activate("start_flight")
				SimClock.frame(FRAME)
		var limit := float(st.get("timeout_s", st.get("seconds", 0.5))) + 1.0
		while guide.step == start and SimClock.get_seconds - t0 < limit and not SimClock.paused:
			SimClock.frame(FRAME)
		if guide.step <= start:
			fail_test("Stalled on %s at GET %s" % [guide.step_text(), SimClock.get_display()])
			return
	assert_true(runner.failures.is_empty(), str(runner.failures))
	assert_true(saved and retried)
	assert_eq(flight.retry_count(), 7)
	assert_true(guide.progress().done)
	assert_eq(Bus.get_value("mission.phase"), "splashdown")
	assert_true(Bus.get_value("mission.event.para_jett", false))
	assert_eq(SimClock.rate, 1.0)
	assert_has(visited, "Sect1Pwr")
	for control in ["SepSpcft", "RcsActivate", "SepAdapt", "ManFireRetro", "JettRetro",
			"StartComp", "HiAltDrogue", "Para", "LandingAtt", "ParaJett"]:
		assert_eq(visited.count(control), 1, control)
	print(flight.debrief())


func _check_resume(guide: Node, step: int, at_get: float) -> void:
	assert_almost_eq(SimClock.get_seconds, at_get, 0.001)
	assert_eq(guide.step, step)
	assert_eq(guide.path, FULL)
	assert_eq(SimClock.rate, 1.0)
