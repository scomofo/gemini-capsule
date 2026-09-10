## Source-constrained Gemini IV spacecraft/stage-II relative-state initializer.
##
## This reproduces the Mission Report's postflight separation model before the
## station-keeping burns are evaluated. It deliberately does not fit later
## range/range-rate checkpoints. The absolute orbital orientation is still the
## mission fixture's estimated direct-start orientation; only the relative
## separation construction is improved here.
class_name Gemini4SeparationRelativeState
extends RefCounted

const SOURCE_PATH := "res://reference/gemini4_separation_relative_state_reconstruction.json"
const FT_TO_M := Gemini4StationkeepingFreeDynamics.FT_TO_M
const NMI_TO_M := Gemini4StationkeepingFreeDynamics.NMI_TO_M
const G0 := 9.80665

var source: Dictionary = {}


static func load_default() -> Gemini4SeparationRelativeState:
	var r := Gemini4SeparationRelativeState.new()
	var f := FileAccess.open(SOURCE_PATH, FileAccess.READ)
	assert(f != null, "cannot open " + SOURCE_PATH)
	var parsed = JSON.parse_string(f.get_as_text())
	assert(parsed is Dictionary, "bad json " + SOURCE_PATH)
	r.source = parsed
	return r


## Initialize both vehicles from one common reported insertion orbit at the
## reported separation epoch, then apply the postflight reconstruction's
## velocity increments. The stage-II magnitude is intentionally supplied by
## the caller so diagnostics can run the 2 and 3 ft/s source endpoints without
## selecting a value from later checkpoint residuals.
func apply(dyn: Dynamics, harness: Gemini4StationkeepingFreeDynamics,
		mission: Mission, stage_ii_delta_v_ft_s: float) -> Dictionary:
	var facts: Dictionary = source["source_facts"]
	var stage_range: Array = facts["stage_ii_separation_delta_v_ft_s"]
	assert(stage_ii_delta_v_ft_s >= float(stage_range[0]) - 1e-9)
	assert(stage_ii_delta_v_ft_s <= float(stage_range[1]) + 1e-9)

	var ins: Dictionary = mission.data["insertion"]
	var s2: Dictionary = facts["stage_ii_insertion_orbit"]
	var base := Orbit.new()
	base.use_j2 = true
	base.set_from_apsides(
		float(s2["perigee_nmi"]) * NMI_TO_M,
		float(s2["apogee_nmi"]) * NMI_TO_M,
		deg_to_rad(float(ins["inclination_deg"])),
		deg_to_rad(float(ins["raan_deg"])),
		deg_to_rad(float(ins["argp_deg"])),
		deg_to_rad(float(ins["true_anomaly_deg"])))

	var separation_get := float(facts["spacecraft_separation_get_s"])
	var coast := separation_get - float(ins["get_s"])
	assert(coast >= 0.0)
	if coast > 0.0:
		base.propagate(coast, 0.25)

	# Reuse the same explicitly approximate separation attitude already accepted
	# by the station-keeping source program. TCA 9/10 force on the spacecraft is
	# +body-X in the source-backed runtime map.
	var lvlh := _lvlh_body_basis(base)
	var first_event: Dictionary = harness.program.events[0]
	assert(String(first_event["row_id"]) == "GT4-SK-001", "first station-keeping event must be GT4-SK-001")
	var sep_att := harness.program.body_basis_for_event(first_event, lvlh, lvlh, true)
	assert(bool(sep_att["resolved"]))
	var sep_basis: Basis = sep_att["basis"]
	var separation_axis := Vec3d.from_v3(sep_basis.x.normalized())

	var sc_delta_v := float(facts["spacecraft_separation_delta_v_ft_s"]) * FT_TO_M
	var s2_delta_v := stage_ii_delta_v_ft_s * FT_TO_M

	dyn.orbit.r = _copy_vec(base.r)
	dyn.orbit.v = base.v.add(separation_axis.mul(sc_delta_v))
	dyn.orbit.use_j2 = true

	harness.target = Orbit.new()
	harness.target.use_j2 = true
	harness.target.r = _copy_vec(base.r)
	# Collinear/opposed stage-II contribution is an explicit reconstruction
	# hypothesis. Running both source magnitude endpoints exposes its uncertainty.
	harness.target.v = base.v.sub(separation_axis.mul(s2_delta_v))

	SimClock.get_seconds = separation_get
	Bus.set_value("time.get_s", separation_get)
	dyn.attitude.align_to(sep_basis)
	dyn.attitude.omega = Vector3.ZERO
	dyn.driven = false

	# The 4.1 ft/s spacecraft increment represents the same physical separation
	# firing as Table 4-IV row 001. Do not command it a second time.
	harness.preapplied_burn_rows = ["GT4-SK-001"]
	var embedded_propellant_kg := _embedded_separation_propellant_kg(harness)
	dyn.propellant["OAMS"] = maxf(0.0, float(dyn.propellant["OAMS"]) - embedded_propellant_kg)
	# Propellant is part of the truth state: keep mass, CG and inertia coherent
	# immediately, before the next maneuver uses them for force/torque response.
	dyn.update_mass()

	var dr := dyn.orbit.r.sub(harness.target.r)
	var dv := dyn.orbit.v.sub(harness.target.v)
	var sc_elements := dyn.orbit.elements()
	var s2_elements := harness.target.elements()
	return {
		"get_s": separation_get,
		"relative_range_m": dr.length(),
		"relative_speed_ft_s": dv.length() / FT_TO_M,
		"spacecraft_delta_v_ft_s": float(facts["spacecraft_separation_delta_v_ft_s"]),
		"stage_ii_delta_v_ft_s": stage_ii_delta_v_ft_s,
		"stage_ii_direction": "collinear_opposite_spacecraft_separation_axis_derived_hypothesis",
		"preapplied_burn_rows": harness.preapplied_burn_rows.duplicate(),
		"embedded_oams_propellant_kg": embedded_propellant_kg,
		"spacecraft_apogee_nmi": (float(sc_elements["a"]) * (1.0 + float(sc_elements["e"])) - Orbit.RE) / NMI_TO_M,
		"spacecraft_perigee_nmi": (float(sc_elements["a"]) * (1.0 - float(sc_elements["e"])) - Orbit.RE) / NMI_TO_M,
		"stage_ii_apogee_nmi": (float(s2_elements["a"]) * (1.0 + float(s2_elements["e"])) - Orbit.RE) / NMI_TO_M,
		"historical_checkpoint_fit": false,
		"absolute_orientation": "estimated_direct_start_orientation",
	}


func _lvlh_body_basis(o: Orbit) -> Basis:
	var l := Frames.lvlh_basis_in_eci(o.r.to_v3(), o.v.to_v3())
	return Basis(l.x, l.z.cross(l.x), l.z).orthonormalized()


func _copy_vec(v: Vec3d) -> Vec3d:
	return Vec3d.new(v.x, v.y, v.z)


## Preserve mass/propellant bookkeeping when GT4-SK-001 is embedded in the
## initial state instead of physically replayed. This uses the same runtime
## nominal thrust/Isp and source row duration as the omitted burn; it is a
## bookkeeping equivalence, not a new flight measurement.
func _embedded_separation_propellant_kg(harness: Gemini4StationkeepingFreeDynamics) -> float:
	var first: Dictionary = harness.program.events[0]
	var duration := 0.0
	for component in first["components"]:
		duration = maxf(duration, float(component["burn_s"]))
	var used := 0.0
	for component in first["components"]:
		for id in component["runtime_ids"]:
			var t: Dictionary = harness.program.table.thrusters[String(id)]
			used += float(t["thrust"]) / (float(t["isp"]) * G0) * duration
	return used
