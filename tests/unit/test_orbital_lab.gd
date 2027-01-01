extends GutTest

const SIM := preload("res://src/operations/orbital/exercise.gd")


func before_each() -> void:
	Bus.reset()
	SimClock.reset()
	SimClock.manual = true


func test_all_flights_have_briefings_and_valid_seats() -> void:
	var missions := SIM.catalog()
	var seen := []
	for row in missions:
		assert_false(seen.has(row.id))
		seen.append(row.id)
		var sim := SIM.new(row.id)
		assert_eq(sim.objective(), row.objective)
		assert_false(sim.command(1,0))
		sim.run()
		assert_false(sim.command(-1,0))
		assert_false(sim.command(1,9))
		assert_false(sim.commands(0).is_empty())
		assert_false(sim.commands(1).is_empty())
		assert_ne(sim.objective(), "")
		sim.pause()
		sim.advance(1)
		assert_eq(sim.s.time, 0.0)
	assert_eq(seen, ["g3","g4","g5","g6","g8","g11","g12"])


func test_impulsive_burn_arming_prediction_and_return() -> void:
	var sim := SIM.new("g3")
	sim.run()
	for i in 3:
		sim.command(0, 0)
	sim.command(1, 1)
	sim.command(0, 1)
	assert_false(sim.s.armed, "Re-arm after changing the plan")
	sim.command(0, 4)
	assert_eq(sim.s.coast, 0.0)
	for i in 2:
		sim.command(0, 1)
	assert_almost_eq(sim.predicted_apogee(), 169.0, 1.0)
	sim.command(1, 0)
	sim.command(1, 1)
	sim.command(0, 4)
	sim.advance(12.0)
	assert_eq(sim.s.mode, "complete")
	sim.reset("g11")
	sim.run()
	for stage in [0,1]:
		for i in 6:
			sim.command(0, 3 if stage == 0 else 0)
		for i in 8:
			sim.command(0, 1 if stage == 0 else 2)
		sim.command(1, 1)
		sim.command(0, 4)
		sim.advance(12.0)
		assert_almost_eq(sim.s.apogee, [1374.0,297.0][stage], 10.0)
	assert_eq(sim.s.mode, "complete")
	assert_gt(sim.s.orbital_time, 10000.0)
	assert_almost_eq(sim.s.reserve, 82.0, 0.01)


func test_endurance_load_management() -> void:
	var sim := SIM.new("g5")
	sim.run()
	sim.advance(80.0)
	assert_eq(sim.s.mode, "failed")
	sim.reset("g5")
	sim.run()
	sim.command(0,0)
	for i in 80:
		if sim.s.pressure < 50 and not sim.s.heater or sim.s.pressure >= 78 and sim.s.heater:
			sim.command(1,0)
		if i == 41:
			sim.command(0,1)
		sim.advance(1)
	assert_eq(sim.s.mode, "complete")
	assert_gt(sim.s.battery, 0.0)


func test_rendezvous_rate_match_and_keepout_boundary() -> void:
	var sim := SIM.new("g6")
	sim.run()
	sim.command(1,0)
	sim.command(1,1)
	sim.advance(80)
	assert_almost_eq(sim.s.y, 3.0, 0.5)
	sim.command(0,2)
	sim.advance(5)
	assert_eq(sim.s.mode, "complete")
	assert_lt(sim.s.reserve, sim.data.budget)
	sim.reset("g6")
	sim.run()
	sim.advance(110.0)
	assert_eq(sim.s.mode, "failed")


func test_docking_and_attitude_consequences() -> void:
	var sim := SIM.new("g8")
	sim.run()
	sim.command(1,0)
	sim.command(1,1)
	sim.command(0,3)
	sim.advance(62)
	assert_true(sim.s.docked)
	assert_true(sim.s.fault)
	var combined_rate: float = sim.s.spin
	sim.advance(1)
	var delta: float = sim.s.spin - combined_rate
	sim.command(0,0)
	assert_false(sim.s.docked)
	var initial: float = sim.s.spin
	sim.advance(1)
	assert_almost_eq((sim.s.spin-initial)/delta,2.8,0.001)
	sim.command(1,0)
	assert_true(sim.s.isolated)
	sim.command(0,1)
	sim.advance(4)
	assert_eq(sim.s.mode, "complete")
	assert_gt(sim.s.y,0.0)


func test_late_isolation_or_fast_contact_fails_and_practice_is_available() -> void:
	for mode in [0,1,2]:
		var sim := SIM.new("g8")
		sim.run()
		sim.command(1, 0)
		sim.command(1, 1)
		sim.command(0, 3)
		if mode == 0:
			sim.command(0, 0)
		if mode == 2:
			sim.command(0, 4)
		sim.advance(65)
		sim.command(0,0)
		sim.advance(20)
		assert_eq(sim.s.mode, "complete" if mode == 2 else "failed")


func test_first_eva_and_tether() -> void:
	var sim := SIM.new("g4")
	sim.run()
	sim.command(1,0)
	assert_false(sim.s.out)
	sim.command(0,0)
	sim.command(1,0)
	sim.command(0,0)
	assert_true(sim.s.hatch)
	sim.command(0,1)
	sim.advance(22)
	sim.command(1,3)
	sim.command(1,4)
	assert_true(sim.s.work)
	sim.command(0,3)
	for i in 16:
		sim.advance(1)
		assert_lte(sim.s.x, sim.s.rope + 0.121)
	sim.command(1,0)
	sim.command(0,0)
	assert_eq(sim.s.mode,"complete")


func test_worksite_traverse_requires_slack_restraints_and_ingress() -> void:
	var sim := SIM.new("g12")
	sim.run()
	sim.command(0,0)
	sim.command(1,0)
	sim.command(1,1)
	sim.advance(2)
	sim.command(1,1)
	sim.advance(2)
	assert_eq(sim.s.clip, 1)
	sim.command(0,1)
	sim.advance(9)
	for i in 4:
		sim.command(1,1)
		sim.advance(1)
	assert_eq(sim.s.clip,5)
	sim.command(1,3)
	assert_false(sim.s.work)
	sim.command(0,4)
	sim.command(1,3)
	assert_true(sim.s.work)
	sim.command(0,4)
	for i in 5:
		sim.command(1,2)
		sim.advance(1)
	sim.command(1,0)
	sim.command(0,0)
	assert_eq(sim.s.mode,"complete")


func test_same_crew_timing_replays_identically_across_frame_rates() -> void:
	var a := SIM.new("g8")
	var b := SIM.new("g8")
	for lab in [a,b]:
		lab.run()
		lab.command(1,0)
		lab.command(1,1)
	a.advance(3.0)
	for i in 180:
		b.advance(1.0/60.0)
	assert_eq(a.s, b.s)


func test_direct_crew_link_exchanges_only_the_pilot_seat() -> void:
	var link := preload("res://src/operations/orbital/crew_link.gd")
	var host := link.new()
	var guest := link.new()
	var local := SIM.new("g4")
	var other := SIM.new("g5")
	assert_false(link.private_ipv4("example.org"))
	assert_false(link.private_ipv4("11.0.0.1"))
	assert_true(link.private_ipv4("192.168.1.123"))
	assert_true(host.listen("127.0.0.1",0))
	assert_true(guest.join("127.0.0.1",host.code,host._listener.get_local_port()))
	local.run()
	local.command(0,0)
	for i in 90:
		guest.poll(other,0.01)
		host.poll(local,0.01)
		if guest.connected:
			break
		await get_tree().process_frame
	assert_true(host.connected)
	assert_true(guest.connected)
	assert_eq(guest.display.data.id,"g4")
	guest.submit(0)
	for i in 90:
		host.poll(local,0.01)
		guest.poll(other,0.01)
		if guest.display.s.get("out",false):
			break
		await get_tree().process_frame
	assert_true(local.s.out)
	assert_true(guest.display.s.out)
	assert_true(local.s.hatch)
	assert_eq(other.s.mode, "brief", "The receiver's own flight stays untouched")
	host.new_round()
	guest.submit(0)
	for i in 5:
		guest.poll(other,0.01)
		host.poll(local,0.01)
		await get_tree().process_frame
	assert_true(local.s.out, "Old round inputs must be discarded")
	guest.close()
	host.close()


func test_page_restores_its_pause_and_keeps_crew_inputs_separate() -> void:
	var lab := preload("res://src/operations/orbital_lab.gd").new()
	add_child_autofree(lab)
	lab.setup(self)
	lab.launch("g4")
	assert_false(SimClock.paused)
	var before := Bus.command_epoch
	lab._go.pressed.emit()
	assert_true(SimClock.paused)
	lab._seats[0][0].pressed.emit()
	lab._seats[1][0].pressed.emit()
	assert_true(lab.model.s.hatch)
	assert_true(lab.model.s.out)
	lab.launch("g5")
	assert_eq(lab.model.data.id,"g4", "No silent reset")
	lab._keep()
	lab.hide()
	assert_false(SimClock.paused)
	assert_eq(lab.model.s.mode,"paused")
	lab._command(1,0)
	assert_true(lab.model.s.out)
	SimClock.paused = true
	lab.show()
	lab._play()
	lab.hide()
	assert_true(SimClock.paused, "Keep a pre-existing pause")
	assert_eq(Bus.command_epoch,before)
	assert_eq(SimClock.get_seconds,0.0)
	lab.show()
	lab.launch("g5")
	lab._replace()
	assert_eq(lab.model.data.id,"g5")
	assert_eq(lab.model.s.mode,"brief")


func test_crew_result_and_reset_dont_disconnect_the_pilot() -> void:
	var lab := preload("res://src/operations/orbital_lab.gd").new()
	add_child_autofree(lab)
	lab.setup(self)
	lab._toggle_link()
	for key in ["Host IP","1","0",".","0",".","0",".","4","⌫","1","Code","2","1","3","4","5","6"]:
		lab._digit(key)
	assert_eq(lab._host.text,"10.0.0.1")
	assert_eq(lab._invite.text,"213456")
	assert_true(lab.link.listen("127.0.0.1",0))
	lab.link.connected = true
	lab._play()
	assert_true(SimClock.paused)
	lab._command(1,1)
	assert_eq(lab.model.s.count,0,"Commander cannot fire a pilot control")
	lab.model._end(true,"Dock confirmed")
	lab._render()
	assert_eq(lab.link.role,"host")
	assert_false(SimClock.paused)
	lab._play()
	assert_eq(lab.model.s.mode,"running")
	assert_true(SimClock.paused)
	assert_eq(lab.link.role,"host")
	SimClock.paused = true
	lab.hide()
	assert_true(SimClock.paused,"A later external pause takes ownership")
	assert_eq(lab.link.role,"local")


func test_crew_display_rejects_invalid_remote_gauges() -> void:
	var link := preload("res://src/operations/orbital/crew_link.gd").new()
	var local := SIM.new()
	link.role = "pilot"
	for row in SIM.catalog():
		var state := SIM.new(row.id).s
		var packet := {"id":row.id,"round":1,"sequence":link._sequence + 1,"s":state}
		assert_true(link._handle(local,packet),row.id)
		var invalid := packet.duplicate(true)
		invalid.sequence += 1
		invalid.s.mode = "unknown"
		assert_false(link._handle(local,invalid))
		invalid.s.mode = "running"
		match row.kind:
			"eva": invalid.s.line = 6
			"burn": invalid.s.stage = 8
			"approach": invalid.s.x = 1e7
			"endurance": invalid.s.battery = 103.0
		assert_false(link._handle(local,invalid))
	link.close()
