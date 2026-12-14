## Mission profile data (assets/data/missions/<id>/mission.json) plus the
## ascent profile. Pure data and initial-condition helpers; the running
## state machine is MissionSequencer.
class_name Mission
extends RefCounted

var data: Dictionary = {}
var ascent: Dictionary = {}
var path: String = ""


static func load_file(p: String) -> Mission:
	var m := Mission.new()
	m.path = p
	var f := FileAccess.open(p, FileAccess.READ)
	assert(f != null, "cannot open " + p)
	var parsed = JSON.parse_string(f.get_as_text())
	assert(parsed is Dictionary, "bad mission JSON " + p)
	m.data = parsed
	if m.data.has("ascent_profile"):
		var af := FileAccess.open(m.data["ascent_profile"], FileAccess.READ)
		if af:
			m.ascent = JSON.parse_string(af.get_as_text())
	return m


static func load_default() -> Mission:
	return load_file("res://assets/data/missions/gemini_4/mission.json")


func id() -> String:
	return data.get("id", "unknown")


func phases() -> Dictionary:
	return data.get("phases", {})


## Configure [param dyn] and SimClock at orbital insertion from the
## documented elements (direct orbit start).
func start_in_orbit(dyn: Node) -> void:
	var ins: Dictionary = data["insertion"]
	SimClock.liftoff_jd = float(data["liftoff_jd"])
	SimClock.get_seconds = float(ins["get_s"])
	dyn.orbit.set_from_apsides(
		float(ins["perigee_km"]) * 1000.0, float(ins["apogee_km"]) * 1000.0,
		deg_to_rad(float(ins["inclination_deg"])), deg_to_rad(float(ins["raan_deg"])),
		deg_to_rad(float(ins["argp_deg"])), deg_to_rad(float(ins["true_anomaly_deg"])))
	_load_propellant(dyn)
	dyn.driven = false
	dyn.set_configuration(data.get("configuration", "orbit"))
	dyn.align_lvlh()


## Configure [param dyn] and SimClock on the pad, GET = -[param hold_s].
func start_on_pad(dyn: Node, hold_s: float = 10.0) -> void:
	SimClock.liftoff_jd = float(data["liftoff_jd"])
	SimClock.get_seconds = -hold_s
	_load_propellant(dyn)
	dyn.set_configuration("launch")
	var s := ascent_state(0.0)
	dyn.set_state_eci(s["r"], s["v"], s["q"])
	dyn.driven = true
	dyn._publish()


func _load_propellant(dyn: Node) -> void:
	for sys in ["OAMS", "RCS_A", "RCS_B", "RETRO"]:
		dyn.propellant[sys] = float(data["propellant"].get(sys, 0.0))


func insertion_get() -> float:
	return float(ascent.get("insertion_get_s", 0.0))


## Interpolated ascent row at GET [param t].
func ascent_row(t: float) -> Dictionary:
	var rows: Array = ascent["rows"]
	if t <= float(rows[0]["t_s"]):
		return rows[0]
	for k in range(1, rows.size()):
		var b: Dictionary = rows[k]
		if t <= float(b["t_s"]):
			var a: Dictionary = rows[k - 1]
			var f := (t - float(a["t_s"])) / (float(b["t_s"]) - float(a["t_s"]))
			var out := {}
			for key in a:
				out[key] = lerpf(float(a[key]), float(b[key]), f)
			return out
	return rows[-1]


## ECI position, velocity (Vec3d) and attitude for the scripted ascent at
## GET [param t]. The profile is Earth-relative; the inertial state adds the
## Earth's rotation. Attitude: nose along the relative velocity, crew-down
## toward nadir [estimated: launch roll program not modelled].
func ascent_state(t: float) -> Dictionary:
	var row := ascent_row(t)
	var jd: float = float(data["liftoff_jd"]) + t / 86400.0
	var lat := deg_to_rad(float(row["lat_deg"]))
	var lon := deg_to_rad(float(row["lon_deg"]))
	var alt := float(row["alt_m"])
	# Spherical Earth of radius Orbit.RE, matching the propagator's altitude
	# definition (|r| - RE); profile latitudes are geocentric.
	var rad := Orbit.RE + alt
	var r_ecef := Vec3d.new(rad * cos(lat) * cos(lon), rad * cos(lat) * sin(lon), rad * sin(lat))
	# Relative velocity in ENU: azimuth from the profile, flight-path angle.
	var az := deg_to_rad(float(ascent["launch_azimuth_deg"]))
	var fpa := deg_to_rad(float(row["fpa_deg"]))
	var v := float(row["speed_rel_mps"])
	var v_enu := Vec3d.new(v * cos(fpa) * sin(az), v * cos(fpa) * cos(az), v * sin(fpa))
	var east := Vec3d.new(-sin(lon), cos(lon), 0.0)
	var north := Vec3d.new(-sin(lat) * cos(lon), -sin(lat) * sin(lon), cos(lat))
	var up := Vec3d.new(cos(lat) * cos(lon), cos(lat) * sin(lon), sin(lat))
	var v_ecef := east.mul(v_enu.x).add(north.mul(v_enu.y)).add(up.mul(v_enu.z))
	# ECEF -> ECI: rotate by GMST and add omega x r.
	var g := Frames.gmst_rad(jd)
	var cg := cos(g); var sg := sin(g)
	var r_eci := Vec3d.new(cg * r_ecef.x - sg * r_ecef.y, sg * r_ecef.x + cg * r_ecef.y, r_ecef.z)
	var v_rot := Vec3d.new(cg * v_ecef.x - sg * v_ecef.y, sg * v_ecef.x + cg * v_ecef.y, v_ecef.z)
	var w := Frames.EARTH_ROTATION_RATE
	var v_eci := v_rot.add(Vec3d.new(-w * r_eci.y, w * r_eci.x, 0.0))
	# Pitch in the plane spanned by local up and the launch heading. This is
	# equivalent to projecting nadir off the flight path away from vertical,
	# but also defines roll at zero speed and straight up. Estimated until a
	# measured launch roll program is available.
	var heading := east.mul(sin(az)).add(north.mul(cos(az)))
	var track := Vector3(cg * heading.x - sg * heading.y, sg * heading.x + cg * heading.y, heading.z)
	var radial := r_eci.normalized().to_v3()
	var x_axis := track * cos(fpa) + radial * sin(fpa)
	var z_axis := track * sin(fpa) - radial * cos(fpa)
	var basis := Basis(x_axis, z_axis.cross(x_axis), z_axis)
	return {"r": r_eci, "v": v_eci, "q": basis.orthonormalized().get_rotation_quaternion(), "accel_g": float(row["accel_g"]), "alt_m": alt}
