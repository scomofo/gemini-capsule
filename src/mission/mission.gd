## Loads a mission profile from assets/data/missions/*.json and initialises
## the clock and the dynamics state for a phase. M2 supports "orbit"
## (start at insertion). Launch, retro and re-entry phases arrive in M4.
class_name Mission
extends RefCounted

var data: Dictionary = {}


static func load_file(path: String) -> Mission:
	var m := Mission.new()
	var f := FileAccess.open(path, FileAccess.READ)
	assert(f != null, "cannot open " + path)
	var parsed = JSON.parse_string(f.get_as_text())
	assert(parsed is Dictionary, "bad mission JSON " + path)
	m.data = parsed
	return m


## Configure [param dyn] (a Dynamics node) and SimClock at orbital insertion.
func start_in_orbit(dyn: Node) -> void:
	var ins: Dictionary = data["insertion"]
	SimClock.liftoff_jd = float(data["liftoff_jd"])
	SimClock.get_seconds = float(ins["get_s"])
	dyn.orbit.set_from_apsides(
		float(ins["perigee_km"]) * 1000.0, float(ins["apogee_km"]) * 1000.0,
		deg_to_rad(float(ins["inclination_deg"])), deg_to_rad(float(ins["raan_deg"])),
		deg_to_rad(float(ins["argp_deg"])), deg_to_rad(float(ins["true_anomaly_deg"])))
	for sys in ["OAMS", "RCS_A", "RCS_B"]:
		dyn.propellant[sys] = float(data["propellant"][sys])
	dyn.set_configuration(data.get("configuration", "orbit"))
	dyn.align_lvlh()
