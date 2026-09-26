## The overhead DC-DC CONV breaker and selector (SEDR 300 X 10-61..10-62):
## the breaker's ON position supplies input power and arms the selector;
## PRI or SEC powers that converter, OFF removes the converters' output.
extends GutTest

const ELECTRICAL := preload("res://src/systems/electrical.gd")
const CABIN := preload("res://scenes/cabin/cabin_blockout.tscn")

var _elec: Node


func before_each() -> void:
	Bus.reset()
	SimClock.reset()
	_elec = ELECTRICAL.new()
	add_child_autofree(_elec)
	for i in range(1, 5):
		Bus.set_value("ctl.elec.main_batt_%d" % i, 1)


func _output() -> Array:
	_elec.tick(0.0)
	return [Bus.get_value("elec.dcdc.powered"), Bus.get_value("elec.dcdc.converter"),
		Bus.get_value("elec.load.dcdc_conv_pri.powered"), Bus.get_value("elec.load.dcdc_conv_sec.powered")]


func test_the_selector_picks_one_converter_and_off_removes_the_output() -> void:
	assert_eq(_output(), [true, 1, true, false], "unpublished controls read breaker ON and PRI")
	Bus.set_value("ctl.elec.dcdc_conv", 2)
	assert_eq(_output(), [true, 2, false, true], "SEC powers the standby converter only")
	Bus.set_value("ctl.elec.dcdc_conv", 0)
	assert_eq(_output(), [false, 0, false, false], "OFF")
	Bus.set_value("ctl.elec.dcdc_conv", 1)
	assert_eq(_output(), [true, 1, true, false], "PRI")


func test_the_breaker_arms_the_selector() -> void:
	Bus.set_value("ctl.elec.cb.dcdc_conv", false)
	for position in [0, 1, 2]:
		Bus.set_value("ctl.elec.dcdc_conv", position)
		assert_eq(_output(), [false, 0, false, false], "breaker open: no converter at position %d" % position)
	Bus.set_value("ctl.elec.cb.dcdc_conv", true)
	assert_eq(_output(), [true, 2, false, true])


func test_the_converters_follow_main_bus_power_and_leave_its_budget_unchanged() -> void:
	_elec.tick(0.0)
	var amps := float(Bus.get_value("elec.bus.main.amps"))
	Bus.set_value("ctl.elec.dcdc_conv", 0)
	_elec.tick(0.0)
	assert_almost_eq(float(Bus.get_value("elec.bus.main.amps")), amps, 1e-9,
		"converter input current is unsourced, so it carries no invented draw")
	Bus.set_value("ctl.elec.dcdc_conv", 1)
	for i in range(1, 5):
		Bus.set_value("ctl.elec.main_batt_%d" % i, 0)
	for s in ["sect1_pwr", "sect2_pwr"]:
		Bus.set_value("ctl.elec." + s, 0)
	assert_eq(_output()[0], false, "no main bus, no regulated output")


func test_the_live_selector_and_breaker_take_their_drawn_places() -> void:
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	var built := CockpitLayout.load_default().build(cabin)
	var sel: Node3D = built["DcdcConv"]
	var breaker: Node3D = built["CbDcdcConv"]
	var at := CabinOverheadEquipment.dcdc_conv_position_mm() / 1000.0
	assert_almost_eq(Vector2(sel.position.x, sel.position.y).distance_to(at), 0.0, 0.0005, "selector at its drawn knob")
	assert_eq(sel.get("knob_style"), "bar", "a black bar knob with side lugs, like the drawing")
	assert_null(sel.get_node_or_null("Knob/Mesh"), "the round knob is replaced")
	assert_not_null(sel.get_node_or_null("Knob/Bar"))
	assert_eq(sel.get("labels"), PackedStringArray(["SEC", "OFF", "PRI"]))
	assert_eq(Bus.get_value("ctl.elec.dcdc_conv"), 1, "starts at PRI")
	assert_true(breaker.get("closed"), "the breaker starts ON")
	assert_eq(breaker.get("face_style"), "overhead")
	assert_null(sel.get_parent().get_node_or_null("DcdcConvLabel"), "the bank ink carries DC-DC CONV")
	var detail: Node = sel.get_parent().get_node("OverheadEquipment")
	assert_eq(int(detail.get_meta("guarded_device_count", -1)), 0, "the drawn bar knob is not a guarded device")
	assert_eq(int(detail.get_meta("expected_live_rotary_count", 0)), 1)
	# Clockwise from SEC through OFF to PRI, as seen with the legend upright.
	sel.set_position_index(0)
	var sec := float(sel.knob_angle_deg())
	sel.set_position_index(2)
	assert_almost_eq(float(sel.knob_angle_deg()) - sec, 120.0, 1e-4)
	assert_eq(Bus.get_value("ctl.elec.dcdc_conv"), 1)
