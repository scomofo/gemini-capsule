extends GutTest

const MAIN := preload("res://scenes/main.tscn")
const GUIDE := preload("res://src/presentation/cockpit_guide.gd")
var main: Node
var guide: Node
var controls: Dictionary


func before_each() -> void:
	Bus.reset()
	SimClock.reset()
	SimClock.manual = true
	main = MAIN.instantiate()
	main._starting_checklist_path = main.FULL_FLIGHT
	main._starting_checkpoint = main.CHECKPOINT_DIR + "retro_prep.json"
	main._starting_preferences = {"mode": "assisted"}
	main._checkpoint_path = "user://retro-checks-%d.json" % Time.get_ticks_usec()
	var screen := SubViewport.new()
	screen.size = Vector2i(1024, 600)
	add_child_autofree(screen)
	screen.add_child(main)
	guide = main._guide
	controls = main._controls
	_tick()


func after_each() -> void:
	# Let the scene dispose of the old checklist rows and cabin probe.
	await get_tree().process_frame


func _tick() -> void:
	SimClock.advance(SimClock.FIXED_DT)
	guide.refresh()


func test_inhibited_firing_points_to_the_missing_switch_without_actuating_it() -> void:
	var monitor = guide._retro
	assert_true(monitor.panel.visible)
	assert_eq(monitor.heading.text, "RETROFIRE READY")
	assert_string_contains(monitor.detail.text, "Lift guard")
	var step: int = guide.assist.step
	controls.RetroSquib3.set_position_index(0)
	_tick()
	assert_eq(monitor.heading.text, "RETROFIRE INHIBITED")
	assert_eq(monitor.detail.text, "RETRO SQUIB 3 is SAFE")
	assert_string_contains(monitor._lights[2].text, "SAFE")
	assert_eq(Bus.get_value("present.checklist.next_control"), "RetroSquib3")
	assert_eq(main.get_node("Presentation/ChecklistHighlight")._target, "RetroSquib3")
	assert_string_contains(guide._action.text, "Set RETRO SQUIB 3 to ARM")
	var epoch := Bus.command_epoch
	var now := SimClock.get_seconds
	guide._find.pressed.emit()
	assert_eq(guide._reader_id, "RetroSquib3")
	monitor.checks.pressed.emit()
	assert_eq(guide._view, "retrofire")
	assert_string_contains(guide._report_body.text, "Manual circuit")
	assert_true(guide._retro_locate.visible)
	guide._retro_locate.pressed.emit()
	assert_eq(guide._reader_id, "RetroSquib3")
	assert_eq(guide.assist.step, step)
	assert_eq(Bus.command_epoch, epoch)
	assert_eq(SimClock.get_seconds, now)
	controls.RetroSquib3.set_position_index(1)
	_tick()
	assert_eq(monitor.heading.text, "RETROFIRE READY")
	assert_eq(guide._reader_id, "")
	assert_eq(Bus.get_value("present.checklist.next_control"), "ManFireRetro")
	assert_false(Bus.get_value("seq.cmd.retro_fire", false))


func test_breaker_and_crew_checks_are_distinct_and_hold_is_advisory() -> void:
	controls.CbSeqFeed8.set_closed(false)
	_tick()
	assert_eq(guide._retro.state.target, "CbSeqFeed8")
	assert_false(guide._retro.state.manual)
	controls.CbSeqFeed8.set_closed(true)
	controls.CtlPwrRcsA.set_position_index(1) # OFF
	_tick()
	assert_eq(guide._retro.heading.text, "RETROFIRE HOLD")
	assert_true(guide._retro.state.manual)
	assert_eq(guide._retro.state.target, "CtlPwrRcsA")
	controls.ManFireRetro.set_guard_open(true)
	controls.ManFireRetro.press()
	_tick()
	assert_true(Bus.get_value("seq.cmd.retro_fire"))
	assert_false(guide._retro.panel.visible)
	controls.ManFireRetro.release()
	_tick()
	guide.show_view("retrofire")
	assert_string_contains(guide._report_body.text, "Ignition at GET")


func test_active_timer_does_not_require_the_manual_breaker() -> void:
	controls.ArmAutoRetro.press()
	_tick()
	controls.ArmAutoRetro.release()
	controls.CbSeqFeed8.set_closed(false)
	_tick()
	assert_true(guide._retro.state.automatic)
	assert_false(guide._retro.state.manual)
	assert_true(guide._retro.state.ready)
	assert_eq(guide._retro.heading.text, "AUTO RETRO ARMED")
	assert_string_contains(guide._retro.detail.text, "T−")
	assert_eq(guide._retro.state.target, "")
	assert_false(guide._find.visible)
	controls.CtlPwrRcsB.set_position_index(1)
	_tick()
	assert_false(guide._retro.state.ready)
	assert_string_contains(guide._retro.detail.text, "Ignition T−")
	assert_string_contains(guide._retro.detail.text, "RCS B control power")
	controls.RetroSquib4.set_position_index(0)
	_tick()
	assert_eq(guide._retro.heading.text, "RETROFIRE INHIBITED")
	assert_false(guide._retro.state.automatic)


func test_monitor_follows_assistance_capture_and_xr_visibility() -> void:
	guide.toggle()
	assert_true(guide._retro.panel.visible)
	guide.set_capture_visible(false)
	assert_false(guide._retro.panel.visible)
	guide.set_capture_visible(true)
	var xr := GUIDE.new()
	add_child_autofree(xr)
	xr.flight = main._flight
	xr.setup(guide.assist, controls, main._rig, main._rig.get_node("Camera3D"), true, guide.catalog)
	xr.select_index(xr.catalog.size() - 1)
	xr.show_view("retrofire")
	assert_true(xr._retro.xr.visible)
	assert_string_contains(xr._retro.xr.text, "RETROFIRE READY")
	Bus.set_value("present.comfort.authentic", true)
	assert_false(guide._retro.panel.visible)
	assert_false(xr._retro.xr.visible)
	Bus.set_value("present.comfort.authentic", false)
	assert_true(guide._retro.panel.visible)
	assert_true(xr._retro.xr.visible)
