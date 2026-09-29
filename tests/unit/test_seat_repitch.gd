## The seat body is reclined so the backrest's long axis lies 34 degrees from the
## thrust (cabin Z) axis (NASA TN D-4031 p. 18, Fig. 32), inside the unchanged
## 12 deg outboard / 8 deg forward installation frame, about the fixed design eye.
extends GutTest

const CABIN := preload("res://scenes/cabin/cabin_blockout.tscn")
const SEATS := [["CommandPilotSeat", -1.0], ["PilotSeat", 1.0]]


func _cabin() -> Node3D:
	var cabin: Node3D = CABIN.instantiate()
	cabin.datum = CabinDatum.new()
	return add_child_autofree(cabin)


func test_recline_is_the_stated_angle() -> void:
	# 90 - 34 (from thrust) - 12 (backrest lean in the seat) + 8 (forward cant)
	assert_almost_eq(CabinDatum.new().seat_recline_deg(), 52.0, 1e-6)


func test_backrest_long_axis_is_34_degrees_from_thrust_axis() -> void:
	var cabin := _cabin()
	for s in SEATS:
		var seat: Node3D = cabin.get_node(s[0])
		var back: Node3D = seat.get_node("Back")
		var axis := (seat.basis * back.basis * Vector3.UP).normalized()
		var angle := rad_to_deg(axis.angle_to(Vector3.BACK))
		assert_almost_eq(angle, 34.0, 0.01, "%s backrest is %.2f deg from +Z" % [s[0], angle])
		# It leans aft (toward the heat shield), not toward the nose.
		assert_gt(axis.z, 0.0, s[0] + " backrest leans aft")


func test_installation_cants_are_unchanged() -> void:
	var d := CabinDatum.new()
	for side in [-1.0, 1.0]:
		var expected := Basis(Vector3.BACK, -side * deg_to_rad(12.0)) * Basis(Vector3.RIGHT, -deg_to_rad(8.0))
		assert_true(d.seat_installation_basis(side).is_equal_approx(expected), "cant frame side %s" % side)


func test_eye_stays_and_pan_crosses_to_the_nose_side_of_it() -> void:
	var cabin := _cabin()
	for s in SEATS:
		var seat: Node3D = cabin.get_node(s[0])
		var eye: Node3D = seat.get_node("DesignEyePoint")
		assert_almost_eq(eye.global_position.distance_to(Vector3(absf(cabin.datum.eye_point_cmd.x) * s[1], 0.20, 0.0)), 0.0, 1e-6)
		var pan: Node3D = seat.get_node("Pan")
		var offset := pan.global_position - eye.global_position
		# D3: a 34-degree-reclined torso puts the pan forward (-Z) of and below the eye.
		assert_lt(offset.z, 0.0, s[0] + " pan is forward of the eye")
		assert_lt(offset.y, 0.0, s[0] + " pan is below the eye")


func test_shoulder_pivot_follows_the_reclined_body() -> void:
	var d := CabinDatum.new()
	var shoulder := d.shoulder_cmd()
	# Seat-local (0.10, -0.22, 0.18) through the body basis, from the fixed eye.
	assert_almost_eq(shoulder.distance_to(d.eye_point_cmd + d.seat_body_basis(-1.0) * d.shoulder_offset), 0.0, 1e-6)
	# Reclining moves the shoulder toward the panels relative to the upright frame.
	var upright := d.eye_point_cmd + d.seat_installation_basis(-1.0) * d.shoulder_offset
	assert_lt(shoulder.z, upright.z, "shoulder moved toward the nose")


func test_reclined_seat_overlaps_the_box_solids_by_no_more_than_the_estimated_slack() -> void:
	# The 12 deg outboard cant swings the lower seat inboard, so the pan and back are
	# 0.42 m wide. A wider seat, or a longer torso without a narrower one, puts the
	# guards and back rails several centimetres into the centre console.
	var cabin := _cabin()
	var solids: Array[MeshInstance3D] = []
	for root in ["Panels", "PanelStructure", "SideEquipment"]:
		for m in cabin.get_node(root).find_children("*", "MeshInstance3D", true, false):
			if m.mesh is BoxMesh and not String(m.name).begins_with("Lip"):
				solids.append(m)
	assert_gt(solids.size(), 5, "box solids found")
	for s in SEATS:
		var seat: Node3D = cabin.get_node(s[0])
		var worst := 0.0
		for sm in seat.find_children("*", "MeshInstance3D", true, false):
			for v in sm.mesh.get_faces():
				var w: Vector3 = sm.global_transform * v
				for om in solids:
					var l: Vector3 = om.global_transform.affine_inverse() * w
					var half: Vector3 = om.mesh.size * 0.5
					worst = maxf(worst, minf(half.x - absf(l.x), minf(half.y - absf(l.y), half.z - absf(l.z))))
		assert_lt(worst, 0.03, "%s sinks %.1f cm into a box solid" % [s[0], worst * 100.0])
