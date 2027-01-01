## A deliberately narrower model than the six-degree-of-freedom simulation.
## Pure, expendable projection. No extra Dynamics/SimClock owners or commands.
extends RefCounted

const PRE_BURN := ["orbit_coast", "retro_prep"]
const POST_BURN := ["retrofire", "coast_to_entry", "reentry", "chute_descent",
		"main_descent", "emergency_main_descent"]


static func _point(path: Orbit, jd: float, age: float) -> Vector2:
	var geo := Frames.ecef_to_geodetic(Frames.eci_to_ecef(path.r.to_v3(), jd + age / 86400.0))
	return Vector2(rad_to_deg(geo.lon), rad_to_deg(geo.lat))


## Model each motor at the centre of its impulse. The nominal BEF attitude
## uses the same yaw/pitch order as Guidance, held inertially during firing.
static func _burn(path: Orbit, state: Dictionary, pitch: float, yaw: float) -> Dictionary:
	var trim: Dictionary = state.retro.retro_attitude
	var attitude := Quaternion(Vector3.BACK, deg_to_rad(trim.yaw_deg + yaw)) \
			* Quaternion(Vector3.UP, deg_to_rad(trim.pitch_deg + pitch))
	var body: Array = state.retro.direction_body
	var axis := Frames.lvlh_to_eci(attitude * Vector3(body[0], body[1], body[2]), path.r.to_v3(), path.v.to_v3())
	var ve: float = state.retro.isp_s * Units.G0
	var mass: float = state.retro_mass
	var stamp := 0.0
	var total := 0.0
	var motors: Array = state.retro.motors.duplicate()
	motors.sort_custom(func(a, b): return state.ignitions[a.id] < state.ignitions[b.id])
	for motor in motors:
		var centre: float = state.ignitions[motor.id] + 0.5 * motor.burn_s
		path.step(centre - stamp)
		var spent: float = motor.thrust_n * motor.burn_s / ve
		var dv := ve * log(mass / (mass - spent))
		path.v = path.v.add(Vec3d.from_v3(axis).mul(dv))
		total += dv
		mass -= spent
		stamp = centre
	return {"elapsed": stamp, "delta_v": total}


## Same quadratic inflation and reefing law as Recovery, evaluated against
## hypothetical deployment times instead of reading or setting event channels.
static func _canopy(age: float, chute: Dictionary) -> float:
	if age <= 0.0:
		return 0.0
	var delay: float = chute.disreef_after_s
	var area: float = chute.reefed_cd_s_m2
	if age < delay:
		return area * pow(minf(1.0, age / chute.inflate_s), 2.0)
	return lerpf(area, chute.cd_s_m2, pow(minf(1.0, (age - delay) / chute.inflate_s), 2.0))


## Project true Earth rotation, density table, mass and analytic static trim.
## Lift is either up, down or averaged over complete rolls. No wind or heading
## changes from guidance, crew delay or tumbling are predicted.
static func project(state: Dictionary, delay: float, pitch: float, yaw: float, lift: int) -> Dictionary:
	var phase: String = state.phase
	var src: Orbit = state.orbit
	if phase == "splashdown":
		return {"coord": _point(src, state.jd, 0), "landed": true}
	if phase in PRE_BURN and not state.orbiting:
		return {"message": "Outside the stable coast model."}
	if phase not in PRE_BURN and phase not in POST_BURN:
		return {"message": "Landing estimates begin in orbit."}
	if phase == "retrofire" and not state.get("burn_complete", false):
		return {"message": "Measuring the burn. The projection resumes at burnout."}
	var path := Orbit.new()
	path.r = src.r
	path.v = src.v
	path.use_j2 = src.use_j2
	var track := PackedVector2Array()
	var out := {"track": track}
	var age := 0.0
	if phase in PRE_BURN:
		while age < delay:
			var step := minf(15.0, delay - age)
			path.step(step)
			age += step
			if path.altitude() < float(state.aero.cfg.atmosphere_top_m):
				return {"message": "The orbit reaches the atmosphere before the trial burn."}
		out.ignition = _point(path, state.jd, age)
		track.append(out.ignition)
		var burn := _burn(path, state, pitch, yaw)
		age += burn.elapsed
		out.delta_v = burn.delta_v
	var aero: Aero = state.aero
	var cfg: Dictionary = aero.cfg
	var area: float = cfg.reference_area_m2
	var normal: float = cfg.trim.c_normal_per_rad
	var axial: float = cfg.trim.c_axial
	var drag := area * (axial * pow(cos(state.alpha), 2) + normal * pow(sin(state.alpha), 2))
	var lift_area := area * (axial - normal) * sin(state.alpha) * cos(state.alpha)
	var drogue := float(state.events.get("drogue", INF)) - float(state.get_s)
	var main := float(state.events.get("main", INF)) - float(state.get_s)
	var extraction: float = state.deployment.main
	var release: float = extraction - state.deployment.drogue_release
	if phase == "emergency_main_descent":
		drogue = INF
	if is_inf(main) and phase in ["main_descent", "emergency_main_descent"]:
		main = maxf(0.0, extraction - float(state.get_s) + float(state.phase_start))
	var next_sample := age
	var limit := age + 7000.0
	var peak := 0.0
	while path.altitude() > 0.0 and age < limit:
		var alt := path.altitude()
		if age >= next_sample:
			track.append(_point(path, state.jd, age))
			next_sample = age + 10.0
		if alt >= cfg.atmosphere_top_m:
			path.step(10.0)
			age += 10.0
			continue
		var air := Aero.v_rel(path.r, path.v)
		var speed := air.length()
		var dir := air.normalized()
		var up := path.r.sub(dir.mul(dir.dot(path.r))).normalized()
		var density := aero.atmosphere.density(alt)
		var q_mass: float = 0.5 * density * speed * speed / state.entry_mass
		var descending := path.r.dot(path.v) < 0.0
		if descending and alt < 15240.0 and is_inf(drogue) and is_inf(main):
			drogue = age
		if descending and alt < 3230.0 and is_inf(main):
			main = age + extraction
		var canopy := 0.0
		if age >= main:
			canopy = _canopy(age - main, cfg.chutes.main)
		elif age < main - release:
			canopy = _canopy(age - drogue, cfg.chutes.drogue)
		# A zero-lift rolling entry starts at entry interface and ends at
		# 100,000 feet, matching the altitude band in the mission report.
		var vertical := 1.0
		if lift == 1 and alt < cfg.entry_interface_alt_m and alt > 30480.0:
			vertical = 0.0
		elif lift == 2:
			vertical = -1.0
		var force := dir.mul(-drag).add(up.mul(lift_area * vertical))
		if canopy > 0:
			force = dir.mul(-(area * float(cfg.cd_hypersonic) + canopy))
		var accel := force.mul(q_mass)
		peak = maxf(peak, accel.length() / Units.G0)
		var dt := 1.0 if alt > 90000 else 0.5
		if age > main + 20.0:
			dt = 0.3
		elif main < INF or absf(age - drogue) < 20.0:
			dt = 0.15
		path.step(dt, accel)
		age += dt
	if path.altitude() > 0.0:
		return {"message": "No surface crossing within 7,000 s of the modeled burn."}
	out.coord = _point(path, state.jd, age)
	track.append(out.coord)
	out.touchdown = state.get_s + age
	out.peak_g = peak
	return out
