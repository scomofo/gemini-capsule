extends GutTest

const MAIN := preload("res://scenes/main.tscn")
const READY := preload("res://src/operations/readiness.gd")
var main: Node
var ops: Node
var screen: SubViewport
var path := ""


func before_each() -> void:
	Bus.reset()
	SimClock.reset()
	SimClock.manual = true
	path = "user://ops-%s" % Time.get_ticks_usec()
	DirAccess.make_dir_absolute(ProjectSettings.globalize_path(path))
	main = MAIN.instantiate()
	main._checkpoint_path = path.path_join("flight.json")
	main._starting_preferences = {"mode": "assisted"}
	screen = SubViewport.new()
	screen.size = Vector2i(1024, 600)
	add_child_autofree(screen)
	screen.add_child(main)
	ops = main._ops
	SimClock.advance(0.04)


func after_each() -> void:
	await get_tree().process_frame
	for file in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path.path_join(file)))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func test_operations_from_guide_and_wrist_blocks_flight_controls() -> void:
	# The first process_frame signal precedes the rig's first _process.
	# Sample only after it has published all six neutral flight axes.
	await get_tree().process_frame
	await get_tree().process_frame
	for axis in main._guide.assist.FLIGHT_AXES:
		assert_true(Bus.has_channel(axis), axis)
	var t := SimClock.get_seconds
	var epoch := Bus.command_epoch
	main._guide._panel.find_child("Operations", true, false).pressed.emit()
	assert_true(ops.panel.visible)
	assert_false(main._guide.is_shown())
	ops._pause.pressed.emit()
	assert_true(SimClock.paused)
	ops._input(_key(KEY_P))
	assert_false(SimClock.paused)
	assert_false(main._controls.MainBatt1._interaction_allowed())
	for page in ops.PAGE_FILES:
		ops.open(page)
		await get_tree().process_frame
		await get_tree().process_frame
		assert_true(ops.pages[page].is_visible_in_tree(), page)
		assert_gte(ops.panel.position.y, 0.0, page)
		assert_lte(ops.panel.size.y, 600.0, page)
		assert_lte(ops.panel.size.x, 1024.0, page)
		if page == "Orbital lab":
			ops.pages[page]._go.pressed.emit()
		assert_eq(SimClock.paused, page == "Orbital lab", page)
	ops.close()
	assert_eq(Bus.command_epoch, epoch)
	assert_eq(SimClock.get_seconds, t)
	assert_true(main._controls.MainBatt1._interaction_allowed())
	main._menu.activate("operations")
	assert_true(ops.panel.visible)
	assert_eq(ops.page, "Missions")
	ops._input(_key(KEY_ESCAPE))
	assert_false(ops.panel.visible)


func _key(code: Key) -> InputEventKey:
	var k := InputEventKey.new()
	k.keycode = code
	k.pressed = true
	return k


func test_saves_and_drill_restore_with_an_inactive_warp() -> void:
	ops.open()
	var missions: Node = ops.pages.Missions
	assert_true(ops.slots().is_empty())
	ops.warp.duration = 1
	var drill: Node = ops.pages.Emergencies
	assert_true(drill.arm("uhf_1_loss"))
	SimClock.advance(0.1)
	missions._save()
	assert_eq(ops.slots().size(), 1)
	assert_eq(missions._slots.size(), 1)
	drill._end()
	ops.warp.duration = 0
	missions._load_selected()
	assert_true(ops.panel.visible, "restore requires confirmation")
	missions._load_selected()
	assert_false(ops.panel.visible)
	assert_eq(ops.warp.duration, 1)
	assert_eq(drill.current, "uhf_1_loss")
	assert_false(ops.warp.active())
	assert_false(ops.pages.Recorder.tape.suspended)
	main._controls.UhfSel.set_position_index(2)
	SimClock.advance(0.1)
	assert_eq(drill.current, "")
	assert_string_contains(drill.last, "Response")


func test_warp_hands_back_at_or_before_one_fixed_tick_and_stops_on_fault() -> void:
	var warp: Node = ops.warp
	var stop := SimClock.get_seconds + 3.0
	assert_true(warp.start({"label": "Quiet coast", "at": stop}))
	assert_eq(SimClock.rate, 10.0)
	for i in 10:
		if not warp.active():
			break
		SimClock.frame(0.10)
	assert_false(warp.active())
	assert_almost_eq(SimClock.get_seconds, stop, 0.021)
	assert_eq(SimClock.rate, 1.0)
	ops._input(_key(KEY_F4))
	assert_true(warp.active())
	assert_true(ops.pages.Emergencies.arm("uhf_1_loss"))
	assert_false(warp.active())
	assert_eq(SimClock.rate, 1.0)
	assert_false(warp.start({"label": "Bad", "at": stop + 100}))
	ops.pages.Emergencies._end()
	ops._input(_key(KEY_F4))
	assert_true(warp.active())
	ops._input(_key(KEY_F4))
	assert_false(warp.active())
	assert_eq(SimClock.rate, 1.0)
	assert_true(warp.start({"label": "Input test", "at": stop + 30}))
	Bus.set_value("ctl.hand_controller.pitch", 0.1)
	SimClock.frame(0.02)
	assert_false(warp.active())
	assert_eq(SimClock.rate, 1.0)


func test_search_pass_transcript_play_seek_and_ground_silence() -> void:
	ops.open("Radio")
	var radio: Node = ops.pages.Radio
	assert_eq(radio.matches.size(), 26)
	var time := SimClock.get_seconds
	radio._phase.select(2)
	radio._filter()
	assert_gt(radio.matches.size(), 1)
	radio._source.select(2)
	radio._filter()
	assert_eq(radio.matches.size(), 1)
	assert_eq(radio._pass.id, "GT4_NET_03A")
	var line: Array = radio.audio._captions[radio._pass.id][1]
	radio._subject.text = line[3]
	radio._filter()
	assert_eq(radio.matches.size(), 1)
	radio._clip(line)
	assert_eq(radio.audio._current_action.from_s, line[0])
	assert_eq(radio.audio._current_action.until_s, line[1])
	radio._position.value = 31
	radio._seek(true)
	assert_eq(radio.audio._current_action.from_s, 31.0)
	assert_eq(SimClock.get_seconds, time)
	radio.audio._stop_action()
	radio._mode(1)
	Bus.set_value("comms.station", "CRO")
	Bus.set_value("comms.in_coverage", true)
	Bus.set_value("aero.blackout", false)
	Bus.set_value("elec.load.uhf_1.powered", true)
	radio._process(1)
	assert_string_contains(radio.live_text(), "Sim CAPCOM")
	assert_eq(radio.history.size(), 1)
	assert_string_contains(radio.history[0], "kilometres")
	Bus.set_value("aero.blackout", true)
	assert_eq(radio.live_text(), "")
	Bus.set_value("aero.blackout", false)
	SimClock.rate = 10
	assert_eq(radio.live_text(), "")
	SimClock.rate = 1
	radio.restored()
	assert_eq(radio.live_text(), "")
	assert_true(radio.history.is_empty())


func test_mix_controls_and_haptics_are_local_to_the_device() -> void:
	var p: Node = ops.pages.Experience
	p._controls.vibration[0].value = 0
	p._controls.effects[0].value = 0.5
	p._controls.ambience[0].value = 0.7
	p._controls.visual[0].value = 0
	p._controls.radio[0].value = 0
	p._process(0.5)
	assert_true(FileAccess.file_exists(p._path))
	assert_eq(Haptics.intensity, 0.0)
	assert_eq(p.audio.effects_level, 0.5)
	assert_almost_eq(p.audio.ambience_level, 0.7, 0.001)
	assert_eq(main.get_node("Presentation/CabinPresentation").visual_level, 0.0)
	assert_lt(p.audio._action.volume_db, -70.0)
	assert_gt(p.audio._positions.size(), 20)
	assert_eq(p._camera.h_offset, 0.0)
	p._defaults()
	assert_eq(p.settings, p.DEFAULTS)


func test_ready_checks_distinguish_crew_holds_from_lost_power() -> void:
	Bus.set_value("mission.phase", "reentry")
	Bus.set_value("ctl.seq.landing_arm", 0)
	var r := READY.status(main._controls)
	assert_string_contains(r.title, "INHIBITED")
	assert_eq(r.target, "LandingArm")
	Bus.set_value("ctl.seq.landing_arm", 1)
	Bus.set_value("elec.bus.oams_squib_1.powered", true)
	Bus.set_value("dyn.alt_m", 20000)
	r = READY.status(main._controls)
	assert_string_contains(r.title, "HOLD")
	Bus.set_value("dyn.alt_m", 12000)
	r = READY.status(main._controls)
	assert_true(r.ready)
	assert_eq(r.target, "HiAltDrogue")
