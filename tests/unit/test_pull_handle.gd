## Mechanical recock grip geometry, physical selection and restore contract.
extends GutTest

const HANDLE := preload("res://scenes/controls/pull_handle.tscn")
const CABIN := preload("res://scenes/cabin/cabin_blockout.tscn")
const CONTROL_POSITION := Vector3(0.085498, -0.113888, 0)
const FIXED_BEND := Vector3(0.063960, -0.158921, 0.004)


func before_each() -> void:
	Bus.reset()
	SimClock.reset()


func _handle() -> Node3D:
	var handle: Node3D = HANDLE.instantiate()
	handle.channel = "ctl.ecs.o2_recock"
	handle.label = "O2 HI RATE RECOCK"
	return add_child_autofree(handle)


func _installed() -> Dictionary:
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	var controls := CockpitLayout.load_default().build(cabin)
	assert_true(controls.has("O2Recock"), "source-mapped O2Recock is installed")
	return {"cabin": cabin, "controls": controls}


func _tube_end(mesh: MeshInstance3D, expected: Vector3) -> Vector3:
	var sum := Vector3.ZERO
	var count := 0
	var points: PackedVector3Array = mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for point in points:
		if point.distance_to(expected) < 0.001:
			sum += point
			count += 1
	assert_gte(count, 6, "inspect the actual cable end's polygon vertices")
	return sum / maxf(count, 1)


func test_grip_pull_and_return_preserve_fixed_cable_end_and_momentary_contact() -> void:
	var handle := _handle()
	var grip: Node3D = handle.get_node("Grip")
	var mesh: MeshInstance3D = grip.get_node("Mesh")
	var shaft: MeshInstance3D = handle.get_node("Shaft")
	var touch: Area3D = handle.get_node("Touch")
	var contact: BoxShape3D = handle.get_node("Touch/CollisionShape3D").shape
	var touch_rest := touch.transform
	assert_almost_eq(touch.position.z, 0.012, 0.000001)
	assert_almost_eq(contact.size.z, 0.012, 0.000001, "stationary contact spans both grip positions")
	assert_almost_eq(grip.position.z, 0.009, 0.000001)
	assert_eq(mesh.mesh.get_faces().size() / 3, 144, "the original 12-segment, six-sided elliptical tube remains")
	assert_eq(shaft.mesh.get_faces().size() / 3, 12, "only the upper cable segment is live")
	var bounds := mesh.mesh.get_aabb()
	assert_gt(bounds.size.x, 0.006, "narrow grip retains its source-fit width")
	assert_lt(bounds.size.x, 0.0068)
	assert_gt(bounds.size.y, 0.019)
	assert_lt(bounds.size.y, 0.0196)
	assert_almost_eq(handle.cable_anchor + CONTROL_POSITION, FIXED_BEND, Vector3.ONE * 0.000001)
	assert_almost_eq(_tube_end(shaft, handle.cable_anchor), handle.cable_anchor, Vector3.ONE * 0.000001)
	assert_almost_eq(_tube_end(shaft, Vector3(0, -0.008, 0.007)), Vector3(0, -0.008, 0.007), Vector3.ONE * 0.000001)
	assert_false(Bus.get_value(handle.channel))
	assert_eq(GazeTooltip.text_for(handle), "O2 HI RATE RECOCK\nRELEASED")
	watch_signals(handle)
	handle.actuate(1)
	assert_true(handle.pressed)
	assert_true(handle.value)
	assert_true(Bus.get_value(handle.channel), "pull command does not require electrical power")
	assert_eq(GazeTooltip.text_for(handle), "O2 HI RATE RECOCK\nPULLED")
	assert_almost_eq(grip.position.z, 0.015, 0.000001, "six-millimetre travel is the explicit presentation estimate")
	assert_eq(touch.transform, touch_rest, "grip movement cannot move contact away from the initiating finger")
	assert_almost_eq(_tube_end(shaft, handle.cable_anchor), handle.cable_anchor, Vector3.ONE * 0.000001)
	assert_almost_eq(_tube_end(shaft, Vector3(0, -0.008, 0.013)), Vector3(0, -0.008, 0.013), Vector3.ONE * 0.000001)
	handle.actuate(0)
	assert_signal_emit_count(handle, "activated", 1, "holding an already-pulled grip does not activate twice")
	handle.actuate(-1)
	assert_false(handle.pressed)
	assert_false(handle.value)
	assert_false(Bus.get_value(handle.channel))
	assert_eq(GazeTooltip.state_text(handle), "RELEASED")
	assert_almost_eq(grip.position.z, 0.009, 0.000001)
	assert_almost_eq(_tube_end(shaft, Vector3(0, -0.008, 0.007)), Vector3(0, -0.008, 0.007), Vector3.ONE * 0.000001)


func test_only_outward_finger_crossing_pulls_and_far_click_springs_back() -> void:
	var handle := _handle()
	assert_eq(handle._touch_direction(Vector3(0, 0, 1)), 1)
	assert_eq(handle._touch_direction(Vector3(0, 0, -1)), 0)
	assert_eq(handle._touch_direction(Vector3(0, 1, 0)), 0)
	assert_eq(handle._touch_direction(Vector3.ZERO), 0)
	handle.far_hold_s = 0.05
	handle.actuate_far(0)
	assert_true(handle.value, "click pulls the mechanical grip")
	# Await the same engine timer queue as ControlBase, rather than GUT's
	# frame-delta waiter, which can resume before timers after a slow frame.
	await get_tree().create_timer(0.12).timeout
	assert_false(handle.value, "the existing far-field hold contract releases the spring-return grip")
	assert_false(Bus.get_value(handle.channel))
	assert_almost_eq(handle.get_node("Grip").position.z, 0.009, 0.000001)


func test_actual_fingertip_stays_in_contact_through_grip_motion_until_withdrawn() -> void:
	var handle := _handle()
	var touch: Area3D = handle.get_node("Touch")
	var finger := Interactor.new()
	finger.position = Vector3(0, 0, -0.020)
	add_child_autofree(finger)
	# Motion direction is controlled by the fixture; collisions, overlap
	# transitions and ControlBase callbacks still come from real physics.
	finger.set_physics_process(false)
	finger.velocity = Vector3(0, 0, 0.01)
	assert_almost_eq((finger.get_child(0) as CollisionShape3D).shape.radius, 0.012, 0.000001,
		"exercise the standard fingertip, not a larger interaction proxy")
	watch_signals(handle)
	for frame in 2:
		await get_tree().physics_frame
		await get_tree().process_frame
	assert_false(touch.overlaps_area(finger))
	finger.position.z = -0.005
	for frame in 5:
		await get_tree().physics_frame
		await get_tree().process_frame
		if frame >= 1:
			assert_true(handle.value, "grip animation cannot manufacture a fingertip exit")
			assert_true(touch.overlaps_area(finger), "a stationary initiating fingertip remains in contact")
	assert_true(Bus.get_value(handle.channel), "held mechanical contact remains asserted for a later powered recock")
	assert_signal_emit_count(handle, "activated", 1)
	assert_eq(Bus.get_value("player.last_touch_channel"), handle.channel)
	finger.position.z = 0.003
	for frame in 2:
		await get_tree().physics_frame
		await get_tree().process_frame
	assert_true(handle.value, "continuing the physical outward pull retains contact")
	assert_signal_emit_count(handle, "activated", 1, "grip motion does not synthesize a second entry")
	finger.position.x = 0.030
	for frame in 3:
		await get_tree().physics_frame
		await get_tree().process_frame
	assert_false(touch.overlaps_area(finger))
	assert_false(handle.value, "actual fingertip withdrawal releases the mechanical contact")
	assert_false(handle.pressed)
	assert_false(Bus.get_value(handle.channel))
	assert_almost_eq(handle.get_node("Grip").position.z, 0.009, 0.000001)


func test_installed_handle_replaces_only_the_fifth_loop_and_retains_lower_cable_and_caption() -> void:
	var built := _installed()
	if not built["controls"].has("O2Recock"):
		return
	var cabin: Node3D = built["cabin"]
	var handle: Node3D = built["controls"]["O2Recock"]
	var panel: Node3D = cabin.panel_node("OverheadPanel")
	var passive: MeshInstance3D = panel.get_node("OverheadEquipment")
	assert_eq(handle.get_parent(), panel)
	assert_eq(handle.channel, "ctl.ecs.o2_recock")
	assert_almost_eq(handle.position, CONTROL_POSITION, Vector3.ONE * 0.000001)
	assert_eq(passive.get_meta("tethered_handle_count"), 5)
	assert_eq(passive.get_meta("passive_tethered_handle_count"), 4)
	assert_eq(passive.get_meta("expected_live_pull_handle_count"), 1)
	assert_eq(passive.get_meta("passive_head_count"), 37)
	assert_eq(passive.get_meta("expected_live_oams_breaker_count"), 16)
	assert_null(panel.get_node_or_null("O2RecockLabel"), "batched source caption owns the wording without a duplicate label")
	var old_loop_vertices := 0
	var lower_cable_vertices := 0
	var caption_vertices := 0
	var cable_end := CabinOverheadEquipment._point(Vector2(612, 1206))
	var caption := CabinOverheadEquipment._point(CabinOverheadEquipment.RECOCK_CAPTION)
	var outline := CabinOverheadEquipment.outline()
	for point in passive.mesh.get_faces():
		var p := panel.to_local(passive.to_global(point))
		if absf(p.x - CONTROL_POSITION.x) < 0.0035 and absf(p.y - CONTROL_POSITION.y) < 0.010 \
				and p.z > 0.005:
			old_loop_vertices += 1
		if absf(p.x - FIXED_BEND.x) < 0.001 and p.y < FIXED_BEND.y + 0.0001 \
				and p.y > cable_end.y + 0.003 and p.z > 0.003:
			lower_cable_vertices += 1
		# The zone right of the live cable holds only the printed caption;
		# WATER SEAL sits left of the cable, clear of these glyphs.
		if absf(p.x - caption.x) < 0.012 and absf(p.y - caption.y) < 0.010 \
				and p.z > 0.0015 and p.z < 0.0025:
			caption_vertices += 1
			assert_true(Geometry2D.is_point_in_polygon(Vector2(p.x, p.y), outline),
				"caption stays inside the drawn border")
	assert_eq(old_loop_vertices, 0, "the moving grip does not duplicate its passive predecessor")
	assert_gt(lower_cable_vertices, 12, "lower bend-to-mount hardware stays passive")
	assert_gt(caption_vertices, 20, "source caption has actual printed glyph geometry in the clear right-hand area")


func test_both_seat_rays_select_grip_at_rest_and_pulled_without_disturbing_oams() -> void:
	var built := _installed()
	if not built["controls"].has("O2Recock"):
		return
	var cabin: Node3D = built["cabin"]
	var controls: Dictionary = built["controls"]
	var handle: Node3D = controls["O2Recock"]
	var space := cabin.get_world_3d().direct_space_state
	var failures: Array[String] = []
	for pulled in [false, true]:
		handle.set_value(pulled)
		await get_tree().physics_frame
		await get_tree().process_frame
		for side in [-1.0, 1.0]:
			var eye: Vector3 = cabin.datum.eye_point_cmd
			eye.x = absf(eye.x) * side
			for point in [Vector3.ZERO, Vector3(-0.0026, 0, 0), Vector3(0.0026, 0, 0), Vector3(0, 0.006, 0)]:
				var target: Vector3 = handle.get_node("Grip").to_global(point)
				var query := PhysicsRayQueryParameters3D.create(cabin.to_global(eye), target)
				query.collide_with_areas = true
				query.collide_with_bodies = false
				var hit := space.intersect_ray(query)
				if hit.is_empty() or hit["collider"] != handle.get_node("Touch"):
					failures.append("pulled%s seat%s point%s hit%s" % [pulled, side, point,
						"nothing" if hit.is_empty() else str(hit["collider"].get_parent().name)])
		for tca in range(1, 17):
			var breaker: Node3D = controls["CbOamsTca%d" % tca]
			assert_true(breaker.closed, "recock does not actuate adjacent overhead breakers")
			assert_true(Bus.get_value(breaker.channel))
	assert_eq(failures, [] as Array[String], "actual nearest-hit selection from both installed seats")


func test_checkpoint_value_restores_grip_contact_and_cable_without_another_activation() -> void:
	var runtime := SimRuntime.build(self)
	autofree(runtime.cabin)
	autofree(runtime.dynamics)
	autofree(runtime.sequencer)
	for system in runtime.systems.values():
		autofree(system)
	runtime.sequencer.start("orbit_coast")
	assert_true(runtime.controls.has("O2Recock"))
	if not runtime.controls.has("O2Recock"):
		return
	var handle: Node3D = runtime.controls["O2Recock"]
	var released := runtime.snapshot()
	watch_signals(handle)
	handle.pull()
	var pulled := runtime.snapshot()
	handle.release()
	assert_true(runtime.restore(pulled), runtime.last_checkpoint_error)
	assert_true(handle.value)
	assert_true(handle.pressed)
	assert_true(Bus.get_value(handle.channel))
	assert_almost_eq(handle.get_node("Grip").position.z, 0.015, 0.000001)
	assert_almost_eq(_tube_end(handle.get_node("Shaft"), handle.cable_anchor), handle.cable_anchor, Vector3.ONE * 0.000001)
	assert_signal_emit_count(handle, "activated", 1, "restore updates state without a crew action")
	handle.release()
	assert_false(Bus.get_value(handle.channel), "a restored pulled grip can be released normally")
	handle.pull()
	assert_true(runtime.restore(released), runtime.last_checkpoint_error)
	assert_false(handle.value)
	assert_false(handle.pressed)
	assert_false(Bus.get_value(handle.channel))
	assert_almost_eq(handle.get_node("Grip").position.z, 0.009, 0.000001)
	assert_signal_emit_count(handle, "activated", 2)
