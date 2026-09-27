## One fingertip crossing actuates one control, even where close pitch puts
## the tip inside several touch volumes (ControlBase._neighbour_is_nearer).
extends GutTest

const CABIN := preload("res://scenes/cabin/cabin_blockout.tscn")
const TOGGLE := preload("res://scenes/controls/toggle_switch.tscn")


func _tip_at(point: Vector3) -> Interactor:
	var tip: Interactor = add_child_autofree(Interactor.new())
	tip.global_position = point
	return tip


func test_only_the_nearest_of_three_close_toggles_takes_the_crossing() -> void:
	var panel: Node3D = add_child_autofree(Node3D.new())
	var switches: Array = []
	for i in 3:
		var sw: Node3D = TOGGLE.instantiate()
		sw.channel = "ctl.test.arbitration_%d" % i
		sw.position = Vector3((i - 1) * 0.021, 0, 0)
		panel.add_child(sw)
		switches.append(sw)
	var middle: Node3D = switches[1]
	var tip := _tip_at(middle.get_node("Touch").global_position + Vector3(0.004, 0, 0))
	tip.velocity = Vector3(0, 1, 0)
	for sw in switches:
		assert_true(sw._reaches(tip.global_position, 0.012), "the 12 mm tip reaches all three volumes")
		sw._on_area_entered(tip)
	assert_eq(switches.map(func(sw): return sw.position_index), [0, 1, 0],
		"only the toggle nearest the tip moves")


func test_a_direct_call_without_contact_is_not_arbitrated() -> void:
	var panel: Node3D = add_child_autofree(Node3D.new())
	var sw: Node3D = TOGGLE.instantiate()
	panel.add_child(sw)
	var other: Node3D = TOGGLE.instantiate()
	other.position = Vector3(0.021, 0, 0)
	panel.add_child(other)
	var tip := _tip_at(Vector3(1, 1, 1))
	tip.velocity = Vector3(0, 1, 0)
	sw._on_area_entered(tip)
	assert_eq(sw.position_index, 1)


func test_each_wing_control_wins_a_tip_at_its_own_touch_centre() -> void:
	var cabin: Node3D = CABIN.instantiate()
	cabin.datum = CabinDatum.new()
	add_child_autofree(cabin)
	CockpitLayout.load_default().build(cabin)
	var failures: Array[String] = []
	for panel_name in ["LeftInstrumentPanel", "RightInstrumentPanel"]:
		for child in cabin.panel_node(panel_name).get_children():
			var control := child as ControlBase
			if control == null or control._touch == null:
				continue
			var tip := _tip_at(control._touch.global_position)
			if control._neighbour_is_nearer(tip):
				failures.append("%s/%s" % [panel_name, control.name])
			tip.free()
	assert_eq(failures, [] as Array[String], "wing controls lose their own centre to a neighbour")


func test_side_panel_controls_win_their_own_centre_and_levers_do_not_share_volumes() -> void:
	# The side panels are at the sheet scale (~24 mm lever pitch): each
	# control still wins a tip at its own touch centre, and neighbouring
	# lever switch/breakers' touch boxes and pinch reaches do not meet.
	var cabin: Node3D = CABIN.instantiate()
	cabin.datum = CabinDatum.new()
	add_child_autofree(cabin)
	CockpitLayout.load_default().build(cabin)
	var failures: Array[String] = []
	var levers := 0
	for panel_name in CabinSideEquipment.SIDE_PANELS:
		var children: Array[Node] = cabin.panel_node(panel_name).get_children()
		for child in children:
			var control := child as ControlBase
			if control == null or control._touch == null:
				continue
			var tip := _tip_at(control._touch.global_position)
			if control._neighbour_is_nearer(tip):
				failures.append("%s/%s loses its centre" % [panel_name, control.name])
			tip.free()
			if control.get("face_style") != "standard":
				continue
			levers += 1
			var box: Vector3 = (control.get_node("Touch/CollisionShape3D").shape as BoxShape3D).size
			for other in children:
				if other == control or other.get("face_style") != "standard":
					continue
				var d: Vector3 = (other as Node3D).position - control.position
				if absf(d.x) < box.x and absf(d.y) < box.y:
					failures.append("%s and %s touch volumes overlap" % [control.name, other.name])
				if Vector2(d.x, d.y).length() < 2.0 * float(control.get("grab_radius")):
					failures.append("%s and %s pinch reaches overlap" % [control.name, other.name])
	assert_eq(levers, 19, "the side panels' live lever switch/breakers (18 left, ACME INV right) are checked")
	assert_eq(failures, [] as Array[String], "side-panel touch arbitration at the sheet scale")


func test_beacon_tm_tape_bank_toggles_win_their_centres_without_shared_volumes() -> void:
	# The nine drawn BEACON / TM / TAPE toggles sit ~24 mm apart in a row and
	# ~47 mm between rows (sheet 3); their compact touch boxes must not meet.
	var cabin: Node3D = CABIN.instantiate()
	cabin.datum = CabinDatum.new()
	add_child_autofree(cabin)
	var built := CockpitLayout.load_default().build(cabin)
	var ids := ["BeaconResc", "BeaconCAdpt", "BeaconCRnty", "TmCalib", "TmStby", "TmMode",
		"TapePlybk", "AntSel", "HfAnt"]
	var failures: Array[String] = []
	for id in ids:
		var control: ControlBase = built[id]
		var tip := _tip_at(control._touch.global_position)
		if control._neighbour_is_nearer(tip):
			failures.append("%s loses its centre" % id)
		tip.free()
		var box := _touch_box(control)
		for child in cabin.panel_node("CentreInstrumentPanel").get_children():
			var other := child as ControlBase
			if other == null or other == control or other._touch == null:
				continue
			var other_box := _touch_box(other)
			var d: Vector3 = other._touch.global_position - control._touch.global_position
			if absf(d.x) < (box.x + other_box.x) / 2.0 and absf(d.y) < (box.y + other_box.y) / 2.0:
				failures.append("%s and %s touch volumes overlap" % [id, other.name])
	assert_eq(failures, [] as Array[String], "bank touch arbitration at the sheet pitch")


func _touch_box(control: ControlBase) -> Vector3:
	for child in control._touch.get_children():
		var shape := child as CollisionShape3D
		if shape != null and shape.shape is BoxShape3D:
			return (shape.shape as BoxShape3D).size
	return Vector3.ZERO
