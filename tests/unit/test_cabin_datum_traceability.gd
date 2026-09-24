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
	"seat_back",
	"hatch_size",
	"hatch_centre_cmd",
	"hatch_tilt_deg",
	"window_offset_along",
]
# 2026-09-24 research adoptions that graduate OFF the owner list:
# - seat_pan_centre -> [estimated] (D1 eye-to-pan working estimate,
#   ΔY≈+0.43/ΔZ≈+0.65 m, ±0.10 m at minimum, assumption-dominated).
# - seat_back_centre -> [estimated] (blockout placement on the reclined torso
#   line; the value moved materially with the 52-deg recline and is not a
#   retained measurement).
# - window_size -> [drawing] (TN D-3669 / NASA Ames ~14x8 in aperture).
# seat_back_angle_deg STAYS [owner]: the 34-deg backrest-vs-thrust requirement
# is research (TN D-4031 Fig. 32, medium-high, NOT L0-closed) implemented by
# the derived seat_recline_deg; the 12-deg backrest-vs-spine offset remains an
# owner working value until 52-87155 confirms the installation.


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


func test_historically_sourced_rows() -> void:
	var rows := _sheet_rows()
	var sourced: Array[String] = []
	for f in rows:
		if rows[f] == "[drawing]" or rows[f] == "[measured]":
			sourced.append(f)
	sourced.sort()
	assert_eq(sourced, ["seat_forward_cant_deg", "seat_outboard_cant_deg",
		"window_size", "window_tilt_deg"],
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
	assert_lt(cmd.basis.y.x, -0.15, "command pilot seat leans outboard (-X)")
	assert_gt(pilot.basis.y.x, 0.15, "pilot seat leans outboard (+X)")
	assert_lt(cmd.basis.y.z, -0.10, "seat leans toward the nose")
	assert_almost_eq(cmd.basis.y.z, pilot.basis.y.z, 1e-6, "mirrored seats")
	var y := cmd.basis.y
	assert_almost_eq(rad_to_deg(atan2(-y.x, y.y)), 12.0, 0.2)
	assert_almost_eq(rad_to_deg(asin(-y.z)), 8.0, 0.2)
	assert_almost_eq(cmd.position.distance_to(d.eye_point_cmd), 0.0, 1e-6)


## TN D-4031 Fig. 32: the seat back is 34 deg from the thrust (cabin Z) axis.
## The 12-deg backrest-vs-spine offset and the 8-deg forward cant stay in the
## installation, so the whole-seat recline carries the requirement.
func test_seat_backrest_lands_34_deg_from_thrust_axis() -> void:
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	for seat_name in ["CommandPilotSeat", "PilotSeat"]:
		var back := cabin.get_node(seat_name + "/Back") as MeshInstance3D
		var dir: Vector3 = (back.global_basis * Vector3.UP).normalized()
		assert_almost_eq(rad_to_deg(acos(clampf(dir.z, -1.0, 1.0))), 34.0, 0.5,
			seat_name + ": backrest 34 deg from the thrust axis")


## Cabin-dimension research D1: the reclined pan crosses to the forward side
## of the eye (cabin -Z is the nose). Working estimate, not a measurement.
func test_seat_pan_sits_forward_of_eye() -> void:
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	var d: CabinDatum = cabin.datum
	for seat_name in ["CommandPilotSeat", "PilotSeat"]:
		var pan := cabin.get_node(seat_name + "/Pan") as MeshInstance3D
		var eye: Vector3 = d.eye_point_cmd
		eye.x = absf(eye.x) * (-1.0 if seat_name == "CommandPilotSeat" else 1.0)
		assert_lt(pan.global_position.z, eye.z - 0.3,
			seat_name + ": pan is several decimetres forward of the eye")
