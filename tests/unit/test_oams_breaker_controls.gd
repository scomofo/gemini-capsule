## The sixteen source-numbered overhead breakers must interrupt the actual
## OAMS actuators, regardless of whether ACE or a timeline requested thrust.
extends GutTest

const CABIN := preload("res://scenes/cabin/cabin_blockout.tscn")
const SWITCH_BREAKER := preload("res://scenes/controls/switch_breaker.gd")


func before_each() -> void:
	Bus.reset()
	SimClock.reset()


func _installed_controls() -> Dictionary:
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	var layout := CockpitLayout.load_default()
	assert_true(layout.validate(cabin.datum), str(layout.errors))
	var controls := layout.build(cabin)
	await get_tree().process_frame
	return {"cabin": cabin, "controls": controls}


func _dynamics() -> Dynamics:
	var dynamics: Dynamics = add_child_autofree(Dynamics.new())
	Mission.load_default().start_in_orbit(dynamics)
	return dynamics


func _runtime() -> SimRuntime:
	var runtime := SimRuntime.build(self)
	autofree(runtime.dynamics)
	autofree(runtime.sequencer)
	autofree(runtime.cabin)
	for system in runtime.systems.values():
		autofree(system)
	runtime.sequencer.start("orbit_coast")
	await get_tree().process_frame
	return runtime


func _breaker(controls: Dictionary, tca: int) -> Node3D:
	return controls.get("CbOamsTca%d" % tca) as Node3D


func _channel(tca: int) -> String:
	return "ctl.elec.cb.oams_tca_%d" % tca


func test_source_numbered_controls_replace_the_sixteen_passive_heads() -> void:
	var built := await _installed_controls()
	var cabin: Node3D = built["cabin"]
	var controls: Dictionary = built["controls"]
	var positions := CabinOverheadEquipment.oams_control_positions_mm()
	var failures: Array[String] = []
	for tca in range(1, 17):
		var breaker := _breaker(controls, tca)
		if breaker == null:
			failures.append("missing TCA %d" % tca)
			continue
		var expected: Vector2 = positions[tca] / 1000.0
		if breaker.get_parent() != cabin.panel_node("OverheadPanel") \
				or not breaker.position.is_equal_approx(Vector3(expected.x, expected.y, 0)):
			failures.append("TCA %d moved from its approved head position" % tca)
		if breaker.get_script() != SWITCH_BREAKER or breaker.channel != _channel(tca) \
				or breaker.face_style != "overhead" or breaker.rated_amps != 0.0 or not breaker.closed:
			failures.append("TCA %d lost its lever/channel/style/unknown-rating/default contract" % tca)
		var touch: CollisionShape3D = breaker.get_node("Touch/CollisionShape3D")
		if touch.shape.size.x > 0.020 or touch.shape.size.y > 0.020:
			failures.append("TCA %d touch target overlaps the adjacent 18.6 mm head pitch" % tca)
		var lever: Node3D = breaker.get_node("Lever")
		if lever.rotation.x >= 0.0:
			failures.append("TCA %d lever is not up while closed" % tca)
		breaker.actuate(-1)
		if lever.rotation.x <= 0.0 or breaker.closed or bool(Bus.get_value(_channel(tca), true)):
			failures.append("TCA %d lever down does not open" % tca)
		breaker.actuate(1)
		if lever.rotation.x >= 0.0 or not breaker.closed:
			failures.append("TCA %d lever up does not close" % tca)
	var overhead: MeshInstance3D = cabin.panel_node("OverheadPanel").get_node("OverheadEquipment")
	assert_eq(overhead.get_meta("passive_head_count"), 36, "sixteen operative levers, eleven breakers, CTR LIGHT and the DC-DC CONV selector replace, rather than duplicate, passive heads")
	assert_eq(overhead.get_meta("head_style"), "lever")
	assert_eq(overhead.get_meta("expected_live_oams_breaker_count"), 16)
	assert_eq(failures, [] as Array[String], "all sixteen installed OAMS controls: " + str(failures))


func test_each_installed_breaker_blocks_force_torque_fuel_and_indication() -> void:
	var built := await _installed_controls()
	var controls: Dictionary = built["controls"]
	var dynamics := _dynamics()
	var initial := dynamics.snapshot()
	var failures: Array[String] = []
	for tca in range(1, 17):
		var breaker := _breaker(controls, tca)
		if breaker == null:
			failures.append("missing TCA %d" % tca)
			continue
		var id := dynamics.table.by_tca("OAMS", tca)
		for other in dynamics.table.thrusters:
			Bus.set_value("prop.thruster.%s.cmd" % other, false)
			Bus.set_value("prop.thruster.%s.duty" % other, 1.0)
		dynamics.restore(initial)
		breaker.set_closed(true)
		Bus.set_value("prop.thruster.%s.cmd" % id, true)
		var fuel := dynamics.prop_oams
		dynamics.tick(0.02)
		if dynamics.last_force_body.length() < 1.0 or dynamics.prop_oams >= fuel \
				or not bool(Bus.get_value("prop.thruster.%s.on" % id, false)):
			failures.append("TCA %d does not fire closed" % tca)
		# Open during active thrust. The request remains true, and a nonzero
		# stored valve level must not bypass electrical isolation.
		breaker.set_closed(false)
		fuel = dynamics.prop_oams
		dynamics.tick(0.02)
		if dynamics.last_force_body.length() > 0.000001 or dynamics.last_torque.length() > 0.000001 \
				or dynamics.prop_oams != fuel or dynamics.level[id] != 0.0 \
				or bool(Bus.get_value("prop.thruster.%s.on" % id, true)) \
				or float(Bus.get_value("prop.thruster.%s.level" % id, 1.0)) != 0.0:
			failures.append("TCA %d still produces an actuator effect open" % tca)
		breaker.set_closed(true)
		dynamics.tick(0.02)
		if dynamics.last_force_body.length() < 1.0 or dynamics.prop_oams >= fuel:
			failures.append("TCA %d does not recover when closed again" % tca)
	assert_eq(failures, [] as Array[String], "every attitude and manoeuvre TCA is physically isolated: " + str(failures))


func test_both_seat_rays_select_each_breaker_without_a_neighbor_stealing_the_hit() -> void:
	var built := await _installed_controls()
	var cabin: Node3D = built["cabin"]
	var controls: Dictionary = built["controls"]
	var space := cabin.get_world_3d().direct_space_state
	var failures: Array[String] = []
	# Check both closed and opened banks. The touch volume covers the lever
	# tip in either throw; an open neighbour must not steal the oblique ray.
	for opened in [false, true]:
		for tca in range(1, 17):
			var breaker := _breaker(controls, tca)
			if breaker != null:
				breaker.set_closed(not opened)
		await get_tree().physics_frame
		await get_tree().process_frame
		for tca in range(1, 17):
			var breaker := _breaker(controls, tca)
			if breaker == null:
				failures.append("missing TCA %d" % tca)
				continue
			# Centre and both edges of the lever tip must select the intended
			# control from either design eye, without excluding any neighbour.
			var lever: Node3D = breaker.get_node("Lever")
			for side in [-1.0, 1.0]:
				var eye: Vector3 = cabin.datum.eye_point_cmd
				eye.x = absf(eye.x) * side
				for tip_x in [-0.0018, 0.0, 0.0018]:
					var target := lever.to_global(Vector3(tip_x, 0, CabinOverheadEquipment.LEVER_LENGTH))
					var query := PhysicsRayQueryParameters3D.create(cabin.to_global(eye), target)
					query.collide_with_areas = true
					query.collide_with_bodies = false
					var hit := space.intersect_ray(query)
					if hit.is_empty() or hit["collider"] != breaker.get_node("Touch"):
						failures.append("TCA %d opened%s eye%s x%s hit %s" % [tca, opened, side, tip_x,
							"nothing" if hit.is_empty() else str(hit["collider"].get_parent().name)])
	# The lever tip leans the passive heads' throw up (closed) or down (open)
	# and stays within the hardware depth the clearance gates were run with.
	var lean := CabinOverheadEquipment.LEVER_LENGTH * sin(deg_to_rad(CabinOverheadEquipment.LEVER_THROW_DEG))
	for tca in range(1, 17):
		var breaker := _breaker(controls, tca)
		if breaker == null:
			continue
		var lever: Node3D = breaker.get_node("Lever")
		for closed in [true, false]:
			breaker.set_closed(closed)
			var tip := breaker.to_local(lever.to_global(Vector3(0, 0, CabinOverheadEquipment.LEVER_LENGTH)))
			if absf(tip.y - (lean if closed else -lean)) > 0.000001:
				failures.append("TCA %d closed%s lever tip leans %.4f m" % [tca, closed, tip.y])
			var mesh: MeshInstance3D = lever.get_node("Mesh")
			var top := 0.0
			for point in mesh.mesh.get_faces():
				top = maxf(top, breaker.to_local(mesh.to_global(point)).z)
			if top > 0.0245:
				failures.append("TCA %d closed%s lever stands %.4f m proud" % [tca, closed, top])
		breaker.set_closed(true)
	assert_eq(failures, [] as Array[String], "real nearest-hit selection and lever throw: " + str(failures))


func test_translation_pair_loses_only_the_opened_tca() -> void:
	var built := await _installed_controls()
	var dynamics := _dynamics()
	var breaker := _breaker(built["controls"], 9)
	assert_not_null(breaker)
	if breaker == null:
		return
	breaker.set_closed(false)
	for tca in [9, 10]:
		Bus.set_value("prop.thruster.oams_%d.cmd" % tca, true)
	var fuel := dynamics.prop_oams
	var cg := dynamics.cg
	dynamics.tick(0.02)
	var level: float = dynamics.level["oams_10"]
	assert_almost_eq(dynamics.last_force_body, dynamics.table.force("oams_10") * level, Vector3.ONE * 0.00001,
		"direct translation request leaves the other TCA operating")
	assert_almost_eq(dynamics.last_torque, dynamics.table.torque("oams_10", cg) * level, Vector3.ONE * 0.00001,
		"unbalanced pair produces the remaining TCA's real torque")
	assert_lt(dynamics.prop_oams, fuel)
	assert_false(Bus.get_value("prop.thruster.oams_9.on"))
	assert_true(Bus.get_value("prop.thruster.oams_10.on"))


func test_ace_attitude_requests_cannot_bypass_open_breakers() -> void:
	var runtime := await _runtime()
	var controls := runtime.controls
	controls["MainBatt1"].position_index = 2
	controls["CtlPwrOams"].position_index = 1
	controls["AttControl"].position_index = controls["AttControl"].position_of_value(0) # DIRECT
	for tca in [5, 6]:
		var breaker := _breaker(controls, tca)
		assert_not_null(breaker)
		if breaker == null:
			return
		breaker.set_closed(false)
	Bus.set_value("ctl.hand_controller.pitch", 0.7)
	var fuel := runtime.dynamics.prop_oams
	SimClock.advance(0.04)
	assert_true(Bus.get_value("ace.active"), "request comes from a powered real ACE")
	assert_true(Bus.get_value("prop.thruster.oams_5.cmd"), "ACE still requests the selected pitch pair")
	assert_true(Bus.get_value("prop.thruster.oams_6.cmd"))
	assert_eq(runtime.dynamics.prop_oams, fuel, "opened pair uses no propellant")
	assert_almost_eq(runtime.dynamics.last_force_body.length(), 0.0, 0.000001)
	assert_almost_eq(runtime.dynamics.last_torque.length(), 0.0, 0.000001)
	_breaker(controls, 5).set_closed(true)
	SimClock.advance(0.04)
	assert_true(Bus.get_value("prop.thruster.oams_5.on"))
	assert_false(Bus.get_value("prop.thruster.oams_6.on"))
	assert_gt(runtime.dynamics.last_torque.length(), 1.0)
	assert_lt(runtime.dynamics.prop_oams, fuel)


func test_open_breaker_state_and_isolation_survive_checkpoint_round_trip() -> void:
	var runtime := await _runtime()
	var breaker := _breaker(runtime.controls, 9)
	assert_not_null(breaker)
	if breaker == null:
		return
	breaker.set_closed(false)
	var saved: Variant = SimRuntime.from_json(SimRuntime.to_json(runtime.snapshot()))
	breaker.set_closed(true)
	assert_true(runtime.restore(saved), runtime.last_checkpoint_error)
	assert_false(breaker.closed, "restored physical handle is open")
	assert_false(Bus.get_value(_channel(9)), "restored control bus is open")
	assert_gt(breaker.get_node("Lever").rotation.x, 0.0, "restored lever is down")
	# A direct request after restore still passes through the actuator gate.
	Bus.set_value("prop.thruster.oams_9.cmd", true)
	runtime.dynamics.level["oams_9"] = 0.8
	var fuel := runtime.dynamics.prop_oams
	runtime.dynamics.tick(0.02)
	assert_eq(runtime.dynamics.prop_oams, fuel)
	assert_almost_eq(runtime.dynamics.last_force_body.length(), 0.0, 0.000001)
	assert_false(Bus.get_value("prop.thruster.oams_9.on"))
	assert_eq(runtime.dynamics.level["oams_9"], 0.0, "stale saved valve level cannot leak thrust")


func test_missing_legacy_channels_default_closed_and_do_not_gate_rcs() -> void:
	var dynamics := _dynamics()
	assert_false(Bus.has_channel(_channel(1)))
	Bus.set_value("prop.thruster.oams_1.cmd", true)
	dynamics.tick(0.02)
	assert_gt(dynamics.last_force_body.length(), 1.0, "older headless scenarios retain closed-breaker behavior")
	Bus.set_value("prop.thruster.oams_1.cmd", false)
	Bus.set_value(_channel(1), false)
	# Dynamics-only isolation fixture: the separate RCS system is preactivated.
	Bus.set_value("seq.rcs_activated", true)
	Bus.set_value("ctl.prop.rcs_a", 1)
	Bus.set_value("ctl.prop.rcs_b", 1)
	Bus.set_value("prop.thruster.rcsa_1.cmd", true)
	dynamics.tick(0.02)
	assert_eq(dynamics.level["oams_1"], 0.0)
	assert_true(Bus.get_value("prop.thruster.rcsa_1.on"), "matching RCS TCA number has a separate circuit")
	assert_gt(dynamics.last_force_body.length(), 1.0)


func test_legacy_checkpoint_reconciles_missing_new_breaker_state() -> void:
	var runtime := await _runtime()
	var breaker := _breaker(runtime.controls, 9)
	assert_not_null(breaker)
	if breaker == null:
		return
	var legacy := runtime.snapshot()
	legacy["controls"].erase("CbOamsTca9")
	legacy["bus"].erase(_channel(9))
	breaker.set_closed(false)
	assert_true(runtime.restore(legacy), runtime.last_checkpoint_error)
	assert_true(breaker.closed, "legacy omission restores the new breaker's default closed handle")
	assert_true(bool(Bus.get_value(_channel(9), true)), "legacy omission agrees with closed actuator gate")
	assert_lt(breaker.get_node("Lever").rotation.x, 0.0, "restored lever is up")
	# Some headless/sparse saves have the command channel but no rendered
	# control dictionary. Its saved state must still reach the physical lever.
	legacy["bus"][_channel(9)] = false
	assert_true(runtime.restore(legacy), runtime.last_checkpoint_error)
	assert_false(breaker.closed, "bus-only snapshot restores the matching open handle")
	assert_false(Bus.get_value(_channel(9)))
