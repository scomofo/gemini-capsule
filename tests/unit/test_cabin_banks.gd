## Native bank detail must stay on the actual installed surfaces and must not
## add apparent interactions to systems that have not been implemented.
extends GutTest

const CABIN := preload("res://scenes/cabin/cabin_blockout.tscn")


func test_side_hardware_fits_its_installed_faces_without_new_input_targets() -> void:
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	var detail: MeshInstance3D = cabin.get_node("SideEquipment")
	assert_true(detail.get_meta("visual_only", false))
	assert_eq(detail.find_children("*", "CollisionObject3D", true, false).size(), 0)
	var accepted := []
	for p in cabin.datum.panels:
		if p["name"] in ["LeftCircuitBreakerPanel", "RightCircuitBreakerPanel", "WaterManagementPanel"]:
			accepted.append(p)
	var escaped := PackedVector3Array()
	var points := detail.mesh.get_faces()
	for point in points:
		var on_face := false
		for p in accepted:
			var local: Vector3 = cabin.panel_node(p["name"]).to_local(detail.to_global(point))
			if local.z >= -0.002 and local.z <= 0.055 and CabinPanelStructure.contains(p, Vector2(local.x, local.y)):
				on_face = true
				break
		if not on_face:
			escaped.append(point)
	assert_eq(escaped.size(), 0, "bank mesh vertices fit actual panel faces; first escape: " + str(escaped[0] if not escaped.is_empty() else "none"))
	assert_gt(points.size(), 1000, "probe inspects nonempty actual geometry")
	assert_lt(points.size() / 3, 15000, "bank detail stays within its static geometry budget")
	assert_eq(detail.mesh.get_surface_count(), 3, "bank hardware and captions share three draw surfaces (the lever banks use no hatch-metal caps)")


func test_overhead_hardware_fits_the_datum_and_remains_passive() -> void:
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	CockpitLayout.load_default().build(cabin)
	var mount: Node3D = cabin.panel_node("OverheadPanel")
	var detail: Node3D = mount.get_node("OverheadEquipment")
	assert_true(detail.get_meta("visual_only", false))
	assert_eq(detail.find_children("*", "CollisionObject3D", true, false).size(), 0)
	var live := _live_overhead_heads(cabin)
	var control_count := 0
	for child in mount.get_children():
		if child is ControlBase:
			control_count += 1
	assert_eq(int(detail.get_meta("passive_head_count", 0)), 36, "only the residual heads stay passive")
	assert_eq(live.size(), 16, "live controls occupy every individually numbered source TCA position")
	assert_eq(detail.get_meta("head_style", ""), "lever", "every drawn head is a lever switch/breaker")
	assert_eq(control_count, 30, "sixteen OAMS heads, eleven circuit breakers, the CTR LIGHT switch, the DC-DC CONV selector and the fifth recock grip are the live hardware")
	assert_eq(int(detail.get_meta("guarded_device_count", -1)), 0, "the DC-DC CONV bar knob is not a guarded device")
	assert_eq(int(detail.get_meta("expected_live_rotary_count", 0)), 1)
	var dcdc := mount.get_node_or_null("DcdcConv") as Node3D
	var dcdc_at := CabinOverheadEquipment.dcdc_conv_position_mm() / 1000.0
	assert_true(dcdc != null and Vector2(dcdc.position.x, dcdc.position.y).distance_to(dcdc_at) < 0.0005, "DC-DC CONV takes its drawn knob")
	assert_eq(int(detail.get_meta("passive_head_count", 0)) + live.size() + int(detail.get_meta("expected_live_toggle_count", 0))
		+ int(detail.get_meta("expected_live_breaker_count", 0)), 64,
		"all source heads remain represented")
	var ctr := mount.get_node_or_null("CabinLights") as Node3D
	var ctr_at := CabinOverheadEquipment.ctr_light_position_mm() / 1000.0
	assert_true(ctr != null and ctr.position.is_equal_approx(Vector3(ctr_at.x, ctr_at.y, 0)), "CTR LIGHT takes its drawn head")
	var breakers := CabinOverheadEquipment.live_breaker_positions_mm()
	assert_eq(breakers.size(), 11)
	for id in breakers:
		var breaker := mount.get_node_or_null(id) as Node3D
		var at: Vector2 = breakers[id] / 1000.0
		assert_true(breaker != null and Vector2(breaker.position.x, breaker.position.y).distance_to(at) < 0.0005,
			"%s takes its drawn head" % id)
	assert_eq(int(detail.get_meta("tethered_handle_count", 0)), 5)
	assert_eq(int(detail.get_meta("passive_tethered_handle_count", 0)), 4)
	assert_eq(int(detail.get_meta("expected_live_pull_handle_count", 0)), 1)
	var recock := mount.get_node_or_null("O2Recock") as Node3D
	assert_not_null(recock, "the source-resolved fifth handle has a live replacement")
	var profile: Dictionary
	for p in cabin.datum.panels:
		if p["name"] == "OverheadPanel":
			profile = p
	var meshes: Array[Node] = detail.find_children("*", "MeshInstance3D", true, false)
	if detail is MeshInstance3D:
		meshes.append(detail)
	for control: Node3D in live.values():
		meshes.append_array(control.find_children("*", "MeshInstance3D", true, false))
	if recock != null:
		meshes.append_array(recock.find_children("*", "MeshInstance3D", true, false))
	var escaped := 0
	var triangles := 0
	for mesh: MeshInstance3D in meshes:
		var points := mesh.mesh.get_faces()
		triangles += points.size() / 3
		for point in points:
			var local := mount.to_local(mesh.to_global(point))
			if not CabinPanelStructure.contains(profile, Vector2(local.x, local.y)):
				escaped += 1
	assert_eq(escaped, 0, "all overhead hardware including tethers fits the installed outline")
	assert_gt(triangles, 1000, "probe covers the generated bank")
	assert_lt(triangles, 20000, "overhead detail has a bounded geometry budget")


func test_tca_numerals_are_printed_below_their_live_levers() -> void:
	var cabin := _new_cabin()
	await get_tree().process_frame
	var mount: Node3D = cabin.panel_node("OverheadPanel")
	var detail := mount.get_node("OverheadEquipment") as MeshInstance3D
	var live := _live_overhead_heads(cabin)
	var numerals := CabinOverheadEquipment.tca_numeral_positions()
	assert_eq(live.size(), 16)
	assert_eq(numerals.size(), 16)
	assert_eq(int(detail.get_meta("tca_numeral_count", 0)), 16)
	var ink := PackedVector3Array()
	for point in detail.mesh.get_faces():
		if absf(point.z - 0.0018) < 0.0002:
			ink.append(point)
	for row in CabinOverheadEquipment.LIVE_OAMS_ROW_TCAS:
		var caption_y := CabinOverheadEquipment._point(Vector2(0, CabinOverheadEquipment.ROW_BOUNDS[row + 1] - 26.0)).y
		for tca in CabinOverheadEquipment.LIVE_OAMS_ROW_TCAS[row]:
			var control: Node3D = live.get(tca)
			assert_not_null(control, "TCA %d is live" % tca)
			if control == null:
				continue
			var at: Vector2 = numerals[tca]
			assert_lt(absf(at.x - control.position.x), 0.009, "TCA %d numeral stays under its own head" % tca)
			# The nut's lower flat, plus half the 3.4 mm numeral.
			var flat := CabinOverheadEquipment.NUT_RADIUS * sqrt(3.0) / 2.0
			assert_lt(at.y - control.position.y, -(flat + 0.0017), "TCA %d numeral clears the hex nut" % tca)
			assert_gt(at.y - 0.0017, caption_y, "TCA %d numeral stays above its row caption line" % tca)
			var printed := 0
			var highest := -INF
			for point in ink:
				if Vector2(point.x, point.y).distance_to(at) < 0.003:
					printed += 1
					highest = maxf(highest, point.y)
			assert_gt(printed, 0, "TCA %d numeral is printed in the bank ink" % tca)
			assert_lt(highest, control.position.y - flat, "TCA %d numeral ink stays below the nut's flat" % tca)
			assert_eq(control.find_children("*", "Label3D", true, false).size(), 0, "TCA %d carries no floating label" % tca)
			assert_null(mount.get_node_or_null(str(control.name) + "Label"), "TCA %d has no layout caption" % tca)


func _new_cabin(angle: float = 0.0) -> Node3D:
	var cabin: Node3D = CABIN.instantiate()
	cabin.datum = CabinDatum.new()
	cabin.datum.hatch_open_deg = angle
	add_child_autofree(cabin)
	CockpitLayout.load_default().build(cabin)
	return cabin


func _live_overhead_heads(cabin: Node3D) -> Dictionary:
	var live := {}
	var positions := CabinOverheadEquipment.oams_control_positions_mm()
	for child in cabin.panel_node("OverheadPanel").get_children():
		if not child is ControlBase:
			continue
		for tca in positions:
			var p: Vector2 = positions[tca] / 1000.0
			if child.position.distance_to(Vector3(p.x, p.y, 0)) < 0.000001:
				live[tca] = child
	return live


func _obstacles(cabin: Node3D, ignored: Array[Node] = []) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for candidate in cabin.find_children("*", "MeshInstance3D", true, false):
		var mesh := candidate as MeshInstance3D
		# Transparent authoring markers enclose the sightline origins.
		if mesh in ignored or mesh.name == "DesignEyePoint" or not mesh.is_visible_in_tree():
			continue
		result.append({"node": mesh, "path": str(cabin.get_path_to(mesh)),
			"transform": mesh.global_transform, "inverse": mesh.global_transform.affine_inverse(),
			"faces": mesh.mesh.get_faces(), "bounds": mesh.mesh.get_aabb(),
			"solid_box": mesh.mesh is BoxMesh})
	return result


func _segment_hits(obstacle: Dictionary, start: Vector3, end: Vector3) -> bool:
	var a: Vector3 = obstacle["inverse"] * start
	var b: Vector3 = obstacle["inverse"] * end
	var bounds: AABB = obstacle["bounds"]
	if obstacle["solid_box"] and bounds.has_point(b):
		return true
	if bounds.intersects_segment(a, b) == null and not bounds.has_point(a) and not bounds.has_point(b):
		return false
	var faces: PackedVector3Array = obstacle["faces"]
	for i in range(0, faces.size(), 3):
		if Geometry3D.segment_intersects_triangle(a, b, faces[i], faces[i + 1], faces[i + 2]) != null:
			return true
	return false


func _overhead_samples() -> Dictionary:
	var samples := {}
	var length := CabinOverheadEquipment.LEVER_LENGTH
	var throw := deg_to_rad(CabinOverheadEquipment.LEVER_THROW_DEG)
	for row in CabinOverheadEquipment.ROW_X.size():
		for column in CabinOverheadEquipment.ROW_X[row].size():
			var p := CabinOverheadEquipment._point(Vector2(
				CabinOverheadEquipment.ROW_X[row][column], CabinOverheadEquipment.ROW_Y[row]))
			var id := "row%d/head%d" % [row + 1, column + 1]
			if Vector2i(row, column) == CabinOverheadEquipment.CTR_LIGHT_HEAD:
				samples[id] = Vector3(p.x, p.y, 0.012) # the live CTR LIGHT toggle
				continue
			# Each passive lever's tip, in its drawn pose.
			var lean := float(CabinOverheadEquipment.PASSIVE_POSE.get(Vector2i(row, column), 1)) \
				* CabinOverheadEquipment.legend_up(row)
			var theta := throw * signf(lean)
			samples[id] = Vector3(p.x, p.y + length * sin(theta),
				CabinOverheadEquipment.LEVER_PIVOT_Z + length * cos(theta))
	# The live DC-DC CONV bar knob: its top face centre and both bar ends.
	var dcdc := CabinOverheadEquipment._point(CabinOverheadEquipment.DCDC_CONV_AT)
	samples["dcdc/knob"] = Vector3(dcdc.x, dcdc.y, 0.012)
	for side in [-1.0, 1.0]:
		samples["dcdc/end%s" % side] = Vector3(dcdc.x, dcdc.y + side * 0.009, 0.012)
		var rail_x := CabinOverheadEquipment._point(Vector2(52 if side < 0 else 735, 0)).x
		for station in [218, 258, 475, 715, 765]:
			var y := CabinOverheadEquipment._point(Vector2(0, station)).y
			samples["rail%s/station%d" % [side, station]] = Vector3(rail_x, y, 0.021)
	samples["dcdc/lug"] = Vector3(dcdc.x + 0.0075, dcdc.y, 0.006)
	var starts := [84, 206, 374, 558, 678]
	var ends := [132, 253, 369, 489, 612]
	for i in 5:
		var loop := CabinOverheadEquipment._point(Vector2(starts[i], 1000))
		var end := CabinOverheadEquipment._point(Vector2(ends[i], 1206))
		var bend := CabinOverheadEquipment._point(Vector2(ends[i], 1138))
		samples["tether%d/loop" % i] = Vector3(loop.x, loop.y + 0.009, 0.0105)
		samples["tether%d/bend" % i] = Vector3(bend.x, bend.y, 0.0055)
		samples["tether%d/end" % i] = Vector3(end.x, end.y, 0.007)
	return samples


func test_both_seated_eyes_see_the_complete_overhead_bank_with_leaves_closed() -> void:
	var cabin := _new_cabin()
	var detail := cabin.panel_node("OverheadPanel").get_node("OverheadEquipment") as MeshInstance3D
	var recock := cabin.panel_node("OverheadPanel").get_node_or_null("O2Recock") as Node3D
	assert_not_null(recock, "visibility checks include the actual moving fifth handle")
	if recock == null:
		return
	var samples := _overhead_samples()
	assert_eq(samples.size(), 93, "all 64 heads, 4 DC-DC CONV knob points, 10 rail stations and 15 tether points are checked")
	var live := _live_overhead_heads(cabin)
	assert_eq(live.size(), 16, "visibility uses real live replacement controls")
	var sample_controls := {}
	for row in CabinOverheadEquipment.LIVE_OAMS_ROW_TCAS:
		var tcas: Array = CabinOverheadEquipment.LIVE_OAMS_ROW_TCAS[row]
		for index in tcas.size():
			if live.has(tcas[index]):
				sample_controls["row%d/head%d" % [row + 1, index + 2]] = live[tcas[index]]
	for head in CabinOverheadEquipment.LIVE_BREAKER_HEADS:
		var breaker: Node = cabin.panel_node("OverheadPanel").get_node_or_null(CabinOverheadEquipment.LIVE_BREAKER_HEADS[head])
		assert_not_null(breaker, "visibility uses the live %s lever" % CabinOverheadEquipment.LIVE_BREAKER_HEADS[head])
		if breaker != null:
			sample_controls["row%d/head%d" % [head.x + 1, head.y + 1]] = breaker
	var dcdc_knob := cabin.panel_node("OverheadPanel").get_node_or_null("DcdcConv") as Node3D
	assert_not_null(dcdc_knob, "visibility uses the live DC-DC CONV knob")
	for pulled in [false, true]:
		recock.set_value(pulled)
		var obstacles := _obstacles(cabin, [cabin.panel_mesh("OverheadPanel")])
		for side in [-1.0, 1.0]:
			var eye: Vector3 = cabin.datum.eye_point_cmd
			eye.x = absf(eye.x) * side
			eye = cabin.to_global(eye)
			for id in samples:
				var target := detail.to_global(samples[id])
				var owner: Node = detail
				if sample_controls.has(id):
					owner = sample_controls[id]
					var lever := (owner as Node3D).get_node("Lever") as Node3D
					target = lever.to_global(Vector3(0, 0, CabinOverheadEquipment.LEVER_LENGTH))
				elif id.begins_with("dcdc/") and dcdc_knob != null:
					# Sample the knob in its current pose, in its own frame.
					owner = dcdc_knob
					var dcdc_centre := CabinOverheadEquipment._point(CabinOverheadEquipment.DCDC_CONV_AT)
					var offset: Vector3 = samples[id] - Vector3(dcdc_centre.x, dcdc_centre.y, 0)
					target = dcdc_knob.get_node("Knob").to_global(offset)
				elif id == "tether4/loop":
					owner = recock.get_node("Grip")
					target = (owner as Node3D).to_global(Vector3(0, 0.009, 0.0015))
				var blockers: Array[String] = []
				for obstacle in obstacles:
					# Ignore only this target's own geometry. Live neighbors remain
					# blockers, and live targets must also clear the passive bank.
					var mesh: Node = obstacle["node"]
					if mesh == owner or owner.is_ancestor_of(mesh):
						continue
					# The fifth bend is the shared joint between its live upper
					# shaft and retained passive lower cable, not a neighbor.
					if id == "tether4/bend" and mesh == recock.get_node("Shaft"):
						continue
					if _segment_hits(obstacle, eye, target):
						blockers.append(obstacle["path"])
				assert_eq(blockers, [] as Array[String], "seat%s pulled%s %s: installed structure hides bank detail" % [side, pulled, id])


func _triangle_box(a: Vector3, b: Vector3, c: Vector3, box: AABB) -> bool:
	# Separating-axis test: 3 box axes, triangle normal, and 9 edge cross axes.
	# This catches a face cutting through the volume with all vertices outside.
	var centre := box.get_center()
	var half := box.size * 0.5
	a -= centre
	b -= centre
	c -= centre
	var axes: Array[Vector3] = [Vector3.RIGHT, Vector3.UP, Vector3.BACK, (b - a).cross(c - a)]
	for edge in [b - a, c - b, a - c]:
		for axis in [Vector3.RIGHT, Vector3.UP, Vector3.BACK]:
			axes.append(edge.cross(axis))
	for axis in axes:
		if axis.length_squared() < 1e-30:
			continue
		var radius := half.dot(axis.abs())
		var low := minf(a.dot(axis), minf(b.dot(axis), c.dot(axis)))
		var high := maxf(a.dot(axis), maxf(b.dot(axis), c.dot(axis)))
		if low > radius + 1e-10 or high < -radius - 1e-10:
			return false
	return true


func _envelope_intersects(obstacle: Dictionary, envelope: AABB, envelope_transform: Transform3D) -> bool:
	var to_box: Transform3D = envelope_transform.affine_inverse() * obstacle["transform"]
	if not envelope.intersects(to_box * obstacle["bounds"]):
		return false
	# Also catch an envelope wholly enclosed by a filled box, without an
	# external face crossing. Hollow frame/vessel AABBs are not filled solids.
	if obstacle["solid_box"]:
		var centre_in_obstacle: Vector3 = obstacle["inverse"] * (envelope_transform * envelope.get_center())
		if (obstacle["bounds"] as AABB).has_point(centre_in_obstacle):
			return true
	var faces: PackedVector3Array = obstacle["faces"]
	for i in range(0, faces.size(), 3):
		if _triangle_box(to_box * faces[i], to_box * faces[i + 1], to_box * faces[i + 2], envelope):
			return true
	return false


func test_full_overhead_assembly_clears_hatches_spine_and_vessel_through_opening() -> void:
	for angle in [0.0, 15.0, 30.0, 45.0, 60.0, 75.0, 90.0]:
		var cabin := _new_cabin(angle)
		var panel: MeshInstance3D = cabin.panel_mesh("OverheadPanel")
		var detail := cabin.panel_node("OverheadPanel").get_node("OverheadEquipment") as MeshInstance3D
		var envelope := panel.mesh.get_aabb()
		var mount: Node3D = cabin.panel_node("OverheadPanel")
		for control: Node3D in _live_overhead_heads(cabin).values():
			control.set_closed(false)
		var recock := mount.get_node_or_null("O2Recock") as Node3D
		assert_not_null(recock, "clearance includes the complete live pull handle")
		if recock != null:
			recock.pull()
		for mesh: MeshInstance3D in mount.find_children("*", "MeshInstance3D", true, false):
			var to_panel := panel.global_transform.affine_inverse() * mesh.global_transform
			for point in mesh.mesh.get_faces():
				envelope = envelope.expand(to_panel * point)
		# The entire 55 mm plate and all hardware are enclosed, including rails
		# and tether stems. Grow by 1 mm to require a real construction gap.
		envelope = envelope.grow(0.001)
		if angle == 0.0:
			# A disjoint mesh test alone could also pass for an assembly wholly
			# outside the vessel. Its convex envelope must remain inside it.
			for i in 8:
				var point := cabin.to_local(panel.to_global(envelope.get_endpoint(i)))
				assert_true(point.z > cabin.datum.forward_z and point.z < cabin.datum.aft_z)
				assert_lt(Vector2(point.x, point.y).length(), cabin.datum.radius_at(point.z),
					"overhead envelope stays inside the vessel")
		var blockers: Array[String] = []
		for obstacle in _obstacles(cabin, [panel, detail]):
			var path: String = obstacle["path"]
			if not (path.begins_with("Hatch") or path.begins_with("PressureVessel") or path == "PanelStructure/HatchCentreSpine"):
				continue
			if _envelope_intersects(obstacle, envelope, panel.global_transform):
				blockers.append(path)
		assert_eq(blockers, [] as Array[String], "%s degrees: full bank volume must clear moving leaves and fixed structure" % angle)


func test_both_eyes_see_every_upper_ecs_toggle_and_lamp_below_closed_hatches() -> void:
	var cabin := _new_cabin()
	var mount: Node3D = cabin.panel_node("CentreInstrumentPanel")
	var detail := mount.get_node("CentreEquipment") as MeshInstance3D
	var obstacles := _obstacles(cabin, [detail, cabin.panel_mesh("CentreInstrumentPanel")])
	var samples := {}
	# The re-registered bank (sheet 3, mm on the sourced face): SUIT FAN, the
	# eight passive toggles and the seven lamps, at their final positions.
	var toggles: Array = [Vector2(-118.8, 437.3)] + CabinCentreEquipment.UPPER_TOGGLES_MM
	for p: Vector2 in toggles:
		samples["toggle x=%s" % p.x] = Vector3(p.x / 1000.0, p.y / 1000.0, 0.024)
	for p: Vector2 in CabinCentreEquipment.UPPER_LAMPS_MM:
		samples["lamp x=%s" % p.x] = Vector3(p.x / 1000.0, p.y / 1000.0, 0.025)
	assert_eq(samples.size(), 16)
	for side in [-1.0, 1.0]:
		var eye: Vector3 = cabin.datum.eye_point_cmd
		eye.x = absf(eye.x) * side
		eye = cabin.to_global(eye)
		for id in samples:
			var target := mount.to_global(samples[id] + Vector3(0.0, 0.0, CabinCentreEquipment.UPPER_BANK_OFFSET.z))
			var blockers: Array[String] = []
			for obstacle in obstacles:
				if _segment_hits(obstacle, eye, target):
					blockers.append(obstacle["path"])
			assert_eq(blockers, [] as Array[String], "seat%s ECS %s: installed structure hides equipment" % [side, id])


func test_complete_upper_ecs_group_clears_leaves_and_returns_through_opening() -> void:
	for angle in [0.0, 15.0, 30.0, 45.0, 60.0, 75.0, 90.0]:
		var cabin := _new_cabin(angle)
		var mount: Node3D = cabin.panel_node("CentreInstrumentPanel")
		# Bounds cover the subplate, screws, toggles and lamps, including the
		# artwork's support face. The old bank truly crossed the closed leaves;
		# successful head-centre rays alone failed to detect that collision.
		# Final positions on the sourced face: the re-registered bank spans
		# x -133.5 to 124.3 mm and y 423.5 to 488.7 mm (sheet 3).
		var lo := Vector2(-0.1344, 0.4230)
		var hi := Vector2(0.1344, 0.4890)
		var envelope := AABB(Vector3(lo.x, lo.y, -0.001 + CabinCentreEquipment.UPPER_BANK_OFFSET.z),
			Vector3(hi.x - lo.x, hi.y - lo.y, 0.027)).grow(0.001)
		if angle == 0.0:
			var detail := mount.get_node("CentreEquipment") as MeshInstance3D
			var inspected := 0
			var escaped := 0
			# The upper group is translated UPPER_BANK_OFFSET.z (60 mm) proud of
			# the face; the meter cases below it stop at 19.5 mm. On the
			# compressed sourced face the two overlap in height, so select the
			# group by depth. Confirm the conservative volume contains real faces.
			for point in detail.mesh.get_faces():
				if point.z > CabinCentreEquipment.UPPER_BANK_OFFSET.z - 0.002:
					inspected += 1
					if not envelope.has_point(point):
						escaped += 1
			assert_gt(inspected, 1000, "clearance covers the actual nonempty ECS mesh")
			assert_eq(escaped, 0, "ECS clearance envelope contains every upper-group vertex")
		var blockers: Array[String] = []
		for obstacle in _obstacles(cabin):
			if not obstacle["path"].begins_with("Hatch"):
				continue
			if _envelope_intersects(obstacle, envelope, mount.global_transform):
				blockers.append(obstacle["path"])
		assert_eq(blockers, [] as Array[String], "%s degrees: complete upper ECS envelope clears hatch structure" % angle)


func test_clearance_probe_detects_a_face_crossing_without_enclosed_vertices() -> void:
	var volume := AABB(Vector3(-0.1, -0.1, -0.1), Vector3.ONE * 0.2)
	assert_true(_triangle_box(Vector3(-2, -2, 0), Vector3(2, -2, 0), Vector3(0, 2, 0), volume))
	assert_false(_triangle_box(Vector3(-2, -2, 1), Vector3(2, -2, 1), Vector3(0, 2, 1), volume))
