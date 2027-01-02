## Read-only tracking calculations. Only capture() touches live mission objects.
## Forecasts use independent RK4/J2 orbits and the mission's sidereal clock.
extends RefCounted

const COAST := ["orbit_coast", "retro_prep"]
const DAY := 86400.0
const TRACK_STEP := 12.0
const ENTRY := preload("res://src/operations/navigation/entry_projection.gd")
## Confirmed onboard map updates, NASA GT04-TEC (printed page numbers).
## Day of June 1965 follows from launch UTC and the time of each radio call.
const FIXES := [
	{"day": 3, "hour": 16, "minute": 34, "lon": -157, "page": 14, "call": "01:36:30"},
	{"day": 4, "hour": 5, "minute": 53, "lon": -3, "page": 103, "call": "14:14:54"},
	{"day": 5, "hour": 23, "minute": 18, "lon": 82, "page": 255, "call": "55:07:48"},
	{"day": 7, "hour": 12, "minute": 10, "lon": -124, "page": 342, "call": "91:33:19"},
]


static func capture(rt: SimRuntime) -> Dictionary:
	var dyn := rt.dynamics
	var path := Orbit.new()
	path.r = dyn.orbit.r.mul(1.0)
	path.v = dyn.orbit.v.mul(1.0)
	path.use_j2 = dyn.orbit.use_j2
	var network: Dictionary = rt.systems.ground_network.cfg
	var sites := []
	for site in network.stations:
		var row: Dictionary = site.duplicate()
		row.unit = unit(site.lon_deg, site.lat_deg)
		sites.append(row)
	var orbiting: bool = rt.sequencer.phase in COAST and path.altitude() > dyn.aero.cfg.atmosphere_top_m \
			and path.r.cross(path.v).length() > 1e8 and path.v.length() < sqrt(2.0 * Orbit.MU / path.r.length())
	var fire: Dictionary = rt.systems.retro.config
	var phases := rt.mission.phases()
	var entry := dyn.mass_props.compute("reentry", dyn.propellant)
	return {
		"orbit": path, "orbiting": orbiting, "get_s": SimClock.get_seconds, "jd": SimClock.julian_date(),
		"phase_start": rt.sequencer.phase_entry_get, "burn_complete": Bus.get_value("retro.complete", false),
		"phase": rt.sequencer.phase, "events": rt.sequencer.fired.duplicate(), "sites": sites,
		"mask": deg_to_rad(network.min_elevation_deg), "aero": dyn.aero,
		"retro_mass": dyn.mass_props.compute("retro", dyn.propellant).mass, "entry_mass": entry.mass,
		"alpha": deg_to_rad(dyn.aero.trim_alpha_deg(entry.cg)), "retro": fire.duplicate(true),
		"ignitions": phases.retrofire.events.duplicate(),
		"deployment": phases.main_descent.events.duplicate(),
		"target": rt.mission.data.landing_target.duplicate(),
	}


static func unit(lon_deg: float, lat_deg: float) -> Vector3:
	var a := deg_to_rad(lon_deg)
	var b := deg_to_rad(lat_deg)
	return Vector3(cos(b) * cos(a), cos(b) * sin(a), sin(b))


static func coordinates(ecef: Vector3) -> Vector2:
	var geo := Frames.ecef_to_geodetic(ecef)
	return Vector2(rad_to_deg(geo.lon), rad_to_deg(geo.lat))


static func range_km(a: Vector2, b: Vector2) -> float:
	return Orbit.RE * 0.001 * unit(a.x, a.y).angle_to(unit(b.x, b.y))


static func sunlight(jd: float) -> Vector3:
	return Frames.eci_to_ecef(Ephemeris.sun_direction(jd), jd)


## Positive in sunlight. Geometric cylindrical shadow, no refraction.
static func shadow_margin(ecef: Vector3, sun: Vector3) -> float:
	if ecef.dot(sun) >= 0:
		return ecef.length() - Orbit.RE
	return ecef.cross(sun).length() - Orbit.RE


## Earth central angle from station to a vehicle at the elevation mask.
static func footprint(radius: float, mask: float) -> float:
	return maxf(0.0, acos(clampf(cos(mask) * Orbit.RE / maxf(Orbit.RE, radius), -1.0, 1.0)) - mask)


static func coverage(pos: Vector3, sites: Array, mask: float, individual := false) -> Dictionary:
	var best := -2.0
	var id := ""
	var norm := pos.normalized()
	var edge := cos(footprint(pos.length(), mask))
	var margins := {}
	for site in sites:
		var cosine := norm.dot(site.unit)
		if individual:
			margins[site.id] = cosine - edge
		if cosine >= best:
			best = cosine
			id = site.id
	return {"margin": best - edge, "station": id if best >= edge else "", "margins": margins}


static func _sample(path: Orbit, state: Dictionary, dt: float, individual := false) -> Dictionary:
	var jd: float = state.jd + dt / DAY
	var pos := Frames.eci_to_ecef(path.r.to_v3(), jd)
	var point := coverage(pos, state.sites, state.mask, individual)
	point.shadow = shadow_margin(pos, sunlight(jd))
	if individual:
		point.coord = coordinates(pos)
	return point


## Refine warp targets to the far side of the transition within one clock
## tick. A linear interpolation of the elevation can stop short of AOS.
static func _crossing(path: Orbit, state: Dictionary, dt: float, field: String, rising: bool) -> float:
	var lo := -TRACK_STEP
	var hi := 0.0
	var probe := Orbit.new()
	probe.use_j2 = path.use_j2
	while hi - lo > SimClock.FIXED_DT * 0.5:
		var mid := 0.5 * (lo + hi)
		probe.r = path.r
		probe.v = path.v
		probe.step(mid)
		if (_sample(probe, state, dt + mid)[field] >= 0) == rising:
			hi = mid
		else:
			lo = mid
	return state.get_s + dt + hi


## Individual passes may overlap. Report them separately from network-wide
## transitions, which are the only events that can change radio coverage.
static func _passes(passes: Dictionary, last: Dictionary, now: Dictionary, start: float) -> void:
	for id in now:
		if (last[id] >= 0) == (now[id] >= 0):
			continue
		if not passes.has(id):
			passes[id] = {}
		var event := "aos" if now[id] >= 0 else "los"
		if not passes[id].has(event):
			passes[id][event] = start + TRACK_STEP * last[id] / (last[id] - now[id])


## Return absolute GETs, so callers can compare them to observed transitions
## even at accelerated rates. A station handover is not a gap in coverage.
static func coast(state: Dictionary, events_only := false) -> Dictionary:
	var points := PackedVector2Array()
	var second := PackedVector2Array()
	var events := {}
	var result := {"first": points, "second": second, "events": events, "passes": {}}
	if not state.orbiting:
		return result
	var path := Orbit.new()
	path.r = state.orbit.r
	path.v = state.orbit.v
	path.use_j2 = state.orbit.use_j2
	var period := path.period()
	if not is_finite(period) or period < 1 or period > 10000.0:
		return result
	result.period = period
	var last := _sample(path, state, 0.0, not events_only)
	if not events_only:
		points.append(last.coord)
	var dt := 0.0
	while dt < 2.0 * period:
		path.step(TRACK_STEP)
		if path.altitude() < float(state.aero.cfg.atmosphere_top_m):
			break
		var now := _sample(path, state, dt + TRACK_STEP, not events_only)
		if (last.margin >= 0) != (now.margin >= 0):
			var event := "aos" if now.margin >= 0 else "los"
			if not events.has(event):
				events[event] = _crossing(path, state, dt + TRACK_STEP, "margin", now.margin >= 0)
				events[event + "_station"] = now.station if event == "aos" else last.station
		if (last.shadow >= 0) != (now.shadow >= 0):
			var event := "sunrise" if now.shadow >= 0 else "sunset"
			if not events.has(event):
				events[event] = _crossing(path, state, dt + TRACK_STEP, "shadow", now.shadow >= 0)
		if events_only and events.size() == 6:
			break
		if not events_only:
			_passes(result.passes, last.margins, now.margins, state.get_s + dt)
			if dt + TRACK_STEP <= period:
				points.append(now.coord)
			else:
				if second.is_empty():
					second.append(last.coord)
				second.append(now.coord)
		dt += TRACK_STEP
		last = now
	return result


## One circular reference revolution through a reported ascending node.
## Its shape uses the ascent orbit's mean radius and inclination.
static func historical_track(mission: Mission, index := 1) -> PackedVector2Array:
	var ins: Dictionary = mission.data.insertion
	var fix: Dictionary = FIXES[index]
	var h: float = 500.0 * (ins.perigee_km + ins.apogee_km)
	var jd := Frames.julian_date(1965, 6, fix.day, fix.hour, fix.minute, 0)
	var orbit := Orbit.new()
	orbit.set_from_apsides(h, h, deg_to_rad(ins.inclination_deg), Frames.gmst_rad(jd) + deg_to_rad(fix.lon), 0, 0)
	var track := PackedVector2Array()
	var dt := orbit.period() / 240
	for i in 241:
		track.append(coordinates(Frames.eci_to_ecef(orbit.r.to_v3(), jd + i * dt / DAY)))
		orbit.step(dt)
	return track


## The worker never reads live SceneTree, SimClock or Bus data, even during a
## restore. Suspend the landing solution at high warp as its ignition time
## could be many minutes out of date before the crew could act on it.
static func compute(state: Dictionary, delay: float, pitch: float, yaw: float, lift: int) -> Dictionary:
	var out := coast(state)
	if state.get("warping", false):
		out.landing = {"message": "Landing forecast resumes at 10× or slower."}
	else:
		out.landing = ENTRY.project(state, delay, pitch, yaw, lift)
	out.get_s = state.get_s
	out.phase = state.phase
	return out
