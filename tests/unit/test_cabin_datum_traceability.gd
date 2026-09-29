## M1C accept criterion: every geometry value the scene takes from
## CabinDatum is traceable to reference/datum_sheet.md with a confidence
## tag, and the sourced seat installation cant is applied to the seats.
extends GutTest

const SHEET := "res://reference/datum_sheet.md"
const CABIN := preload("res://scenes/cabin/cabin_blockout.tscn")
const TAGS := ["[measured]", "[drawing]", "[derived]", "[owner]", "[estimated]"]
const OWNER_FIELDS := [
	"eye_point_cmd",
	"seat_spacing",
	"seat_back_angle_deg",
	"seat_pan",
	"seat_pan_centre",
	"seat_back",
	"seat_back_centre",
	"hatch_size",
	"hatch_centre_cmd",
	"hatch_tilt_deg",
	"window_offset_along",
	"window_narrow_end_inboard",
]


func _sheet_rows() -> Dictionary:
	var f := FileAccess.open(SHEET, FileAccess.READ)
	assert_not_null(f, "open datum sheet")
	var text := f.get_as_text()
	var start := text.find("## Cabin datum traceability")
	assert_gt(start, 0, "traceability section present")
	var rows := {}
	for line in text.substr(start).split("\n"):
		if not line.begins_with("| `"):
			continue
		var cells := line.split("|")
		var field := cells[1].strip_edges().trim_prefix("`").trim_suffix("`")
		rows[field] = cells[3].strip_edges()
	return rows


func _datum_fields() -> Array[String]:
	var out: Array[String] = []
	for p in CabinDatum.new().get_property_list():
		if p["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE and p["usage"] & PROPERTY_USAGE_EDITOR:
			out.append(p["name"])
	return out


func test_every_datum_field_has_a_tagged_row() -> void:
	var rows := _sheet_rows()
	var fields := _datum_fields()
	assert_gt(fields.size(), 15, "exported datum fields found")
	for f in fields:
		assert_true(rows.has(f), "datum_sheet.md traceability row for %s" % f)
		if rows.has(f):
			assert_true(TAGS.has(rows[f]), "%s has a confidence tag (%s)" % [f, rows[f]])
	for f in rows:
		assert_true(fields.has(f), "sheet row %s names a real datum field" % f)


func test_historically_sourced_rows_are_the_seat_cant_and_window() -> void:
	var rows := _sheet_rows()
	var sourced: Array[String] = []
	for f in rows:
		if rows[f] == "[drawing]" or rows[f] == "[measured]":
			sourced.append(f)
	sourced.sort()
	assert_eq(sourced, ["seat_forward_cant_deg", "seat_outboard_cant_deg", "window_size"],
		"update this list when a row graduates to [drawing] or [measured]")


func test_owner_working_datums() -> void:
	var rows := _sheet_rows()
	for f in OWNER_FIELDS:
		assert_eq(rows[f], "[owner]", "%s is the owner working datum" % f)
	assert_eq(rows["panels"], "[estimated]", "panorama-fit layout is not a new owner measurement")


func test_seat_installation_cant_matches_sedr() -> void:
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	var d: CabinDatum = cabin.datum
	assert_almost_eq(d.seat_outboard_cant_deg, 12.0, 1e-9)
	assert_almost_eq(d.seat_forward_cant_deg, 8.0, 1e-9)
	var cmd: Node3D = cabin.get_node("CommandPilotSeat")
	var pilot: Node3D = cabin.get_node("PilotSeat")
	# The seat node is the seated body: the ejection-rail frame (the SEDR cants)
	# then the recline about the eye. Take the recline back out to read the cants.
	var unrecline := Basis(Vector3.RIGHT, -deg_to_rad(d.seat_recline_deg()))
	var cmd_rail := cmd.basis * unrecline
	var pilot_rail := pilot.basis * unrecline
	assert_lt(cmd_rail.y.x, -0.15, "command pilot seat leans outboard (-X)")
	assert_gt(pilot_rail.y.x, 0.15, "pilot seat leans outboard (+X)")
	assert_lt(cmd_rail.y.z, -0.10, "seat leans toward the nose")
	assert_almost_eq(cmd_rail.y.z, pilot_rail.y.z, 1e-6, "mirrored seats")
	var y := cmd_rail.y
	assert_almost_eq(rad_to_deg(atan2(-y.x, y.y)), 12.0, 0.2)
	assert_almost_eq(rad_to_deg(asin(-y.z)), 8.0, 0.2)
	assert_almost_eq(cmd.position.distance_to(d.eye_point_cmd), 0.0, 1e-6)
