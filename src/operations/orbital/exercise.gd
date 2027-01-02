## Isolated short exercises. Inputs are two seats' discrete impulses and switch
## edges, integrated on a private 50 Hz clock. No writes to capsule channels.
extends RefCounted

const CATALOG := "res://assets/data/operations/orbital.json"
const DT := 0.02
const MU := 398600.4418 # km³/s²
const EARTH_KM := 6378.137
const COAST := 12.0
const STEPS := 5
const MODES := ["brief", "running", "paused", "complete", "failed"]

# State contains only scalar values for the pilot's read-only repeat display.
var data: Dictionary
var s: Dictionary
var _accum := 0.0


static func catalog() -> Array:
	return JSON.parse_string(FileAccess.get_file_as_string(CATALOG))


static func find_mission(id: String) -> Dictionary:
	for row in catalog():
		if row.id == id:
			return row
	return {}


func _init(id := "g3") -> void:
	reset(id)


func reset(id: String) -> bool:
	var config := find_mission(id)
	if config.is_empty():
		return false
	data = config
	s = {"mode": "brief", "time": 0.0, "message": "", "message_end": 0.0,
		"reserve": data.get("budget", 0.0), "count": 0, "steps": 0, "stage": 0}
	_accum = 0.0
	match data.kind:
		"burn":
			s.merge({"apogee":data.apogee_km, "peri":data.perigee_km, "command":0.0,
					"coast":0.0, "armed":false, "orbital_time":0.0, "signed":0.0})
		"endurance":
			s.merge({"pressure":88.0, "battery":80.0, "heater":false, "science":false,
					"science_days":0.0, "fault":false, "eco":false, "cell":true, "power":0.0})
		"approach":
			s.merge({"x":data.start_m[0], "y":data.start_m[1], "z":data.start_m[2],
					"vx":data.velocity_mps[0], "vy":data.velocity_mps[1], "vz":data.velocity_mps[2],
					"radar":false, "align":false, "hold":0.0, "latch":false, "docked":false,
					"roll":0.0, "spin":0.0, "timer":0.0, "fault":false, "isolated":false,
					"braking":false, "emergency":true, "jet_time":4.0, "peak":0.0})
		"eva":
			s.merge({"hatch":false, "out":false, "work":false, "rope":1.0, "line":0,
					"x":0.0, "y":0.0, "vx":0.0, "vy":0.0, "clip":0, "travel":0.0,
					"grip":0, "restraint":false, "strain":0.0, "oxygen":data.oxygen_s})
	return true


func run() -> void:
	if s.mode in ["brief", "paused"]:
		s.mode = "running"


func pause() -> void:
	if s.mode == "running":
		s.mode = "paused"


func _end(success: bool, note: String) -> void:
	s.mode = "complete" if success else "failed"
	s.message = note
	_accum = 0.0


func _notice(note: String, duration := 2.2) -> void:
	s.message = note
	s.message_end = s.time + duration


func objective() -> String:
	if s.mode == "brief":
		return data.objective
	if s.mode in ["complete", "failed"] or s.message_end > s.time:
		return s.message
	match data.kind:
		"burn":
			if s.coast > 0:
				return "Coasting · %d s to perigee. Watch the altitude rise and fall." % ceili(s.coast)
			if s.armed:
				return "Pilot has armed %s. Commander, execute the burn at perigee." % data.target
			var error: float = predicted_apogee() - goal()
			if absf(error) > data.tolerance_km:
				var sense := "Increase" if error < 0 else "Decrease"
				return "%s Δv. Aim for %.0f ± %.0f km, then have the pilot arm %s." % [sense, goal(), data.tolerance_km, data.target]
			return "Prediction within tolerance. Check the reserve and arm %s." % data.target
		"endurance":
			if s.pressure < 45.0:
				return "O₂ pressure falling. Pilot, turn on the heater. Shed loads if the battery falls."
			if s.battery < 35.0:
				return "Low charge. Select economy, enable cells and stop experiments to recover."
			if s.pressure > 80 and s.heater:
				return "Pressure restored. Switch the heater off to preserve battery charge."
			if s.science_days < data.science_goal:
				return "Keep experiments running when power allows. Watch the oxygen pressure."
			return "Data goal reached. Conserve power through the end of day eight."
		"approach":
			if s.docked and not s.fault:
				if s.emergency:
					return "Docked · %d s to systems check. Test the coupled roll response." % ceili(5.0 - s.timer)
				return "Docked. The combined mass resists roll. Test an attitude pulse or separate."
			if s.fault and s.docked:
				return "Uncommanded roll. Commander, undock from Agena."
			if s.fault:
				if not s.isolated:
					return "Roll increasing. Pilot, isolate OAMS before applying re-entry control."
				return "OAMS isolated. Commander, select RCS stop and confirm the roll decays."
			if not s.radar:
				return "Pilot, acquire radar. The target is already closing."
			if s.reserve < 1e-8:
				return "Out of manoeuvring propellant. Reset for a new attempt."
			if s.vy >= -0.001 and (data.docking or s.y > 4.0):
				return "No closure. Commander, use Close to advance toward the target."
			if not s.align and aim_error() > 0.08:
				return "Pilot, engage auto-centre or trim the line of sight with pulses."
			if data.docking:
				if s.vy < -0.20:
					return "Brake below 0.20 m/s. Contact above this speed will damage the port."
				if not s.latch:
					return "Centre within 0.16 m. Arm the latch before contact at 0.02–0.20 m/s."
				return "Latch armed. Maintain a gentle closing rate and hold the port centred."
			if s.y < 4.0:
				return "Select Match at 2–4 m. Hold with less than 0.10 m/s relative speed for 5 s."
			return "Close to 2–4 m, then select Match. Avoid contact with Gemini VII."
		"eva":
			if not s.hatch:
				return "Commander, open the hatch to begin the exercise."
			if not s.out:
				return "Commander, close the hatch." if s.work else "Pilot, exit the capsule. Commander, pay out some tether."
			if s.work:
				if data.rails and s.clip > 0:
					return "Release the restraint, then use Back grip to return to the hatch."
				if s.x < 0.48:
					return "Pilot, enter the capsule and ask the commander to close the hatch."
				return "Commander, reel in. Reduce drift near the hatch with the pilot’s Brake."
			if data.rails:
				if s.clip == STEPS:
					return "Pilot, fasten the fitting." if s.restraint else "Commander, engage the worksite restraint."
				return "Pay out the tether. Pilot, transfer to the next handhold when there is slack."
			if can_photograph():
				return "Pilot, take the picture while steady in the camera zone."
			return "Pay out tether. Use Out and In to reach the marked zone. Brake, then take a photo."
	return ""


func commands(seat: int) -> Array:
	match data.kind:
		"burn":
			return ["−%s" % String.num(data.large_pulse), "−%s" % String.num(data.small_pulse), "+%s" % String.num(data.small_pulse),
					"+%s" % String.num(data.large_pulse), "Execute"] if seat == 0 else ["Review", "Arm", "Safe", "Zero"]
		"endurance":
			return ["Science" + _on(s.science), "Economy" + _on(s.eco)] if seat == 0 else ["Heater" + _on(s.heater), "Cells" + _on(s.cell)]
		"approach":
			if s.docked or s.fault:
				return ["Undock", "RCS stop"] if seat == 0 else ["Isolate", "Roll −", "Roll +"]
			var cmd := ["Close", "Brake", "Match"]
			if data.docking:
				cmd.append("Disarm" if s.latch else "Latch")
				cmd.append("Fault" + _on(s.emergency))
			return cmd if seat == 0 else ["Radar" + _on(s.radar), "Centre" + _on(s.align), "Left", "Right", "Up", "Down"]
		"eva":
			if seat == 0:
				var cmd := ["Shut" if s.hatch else "Open", "Pay out", "Stop", "Reel in"]
				if data.rails:
					cmd.append("Unclip" if s.restraint else "Secure")
				return cmd
			var first := "Enter" if s.out else "Exit"
			return [first, "Next grip", "Back grip", "Fasten"] if data.rails else [first, "Out", "In", "Brake", "Photo"]
	return []


func _on(value: bool) -> String:
	return " ON" if value else " OFF"


func command(seat: int, key: int) -> bool:
	if s.mode != "running" or seat not in [0,1] or key < 0 or key >= commands(seat).size():
		return false
	s.message_end = 0.0
	s.count += 1
	match data.kind:
		"burn": _burn(seat, key)
		"endurance": _endurance(seat, key)
		"approach": _approach(seat, key)
		"eva": _eva(seat, key)
	return true


func advance(dt: float) -> void:
	if s.mode != "running" or dt <= 0.0:
		return
	_accum += dt
	while _accum >= DT - 1e-10 and s.mode == "running":
		_accum -= DT
		s.steps += 1
		s.time = s.steps * DT
		match data.kind:
			"burn": _burn_tick()
			"endurance": _power_tick()
			"approach": _approach_tick()
			"eva": _eva_tick()


## At perigee the impulse is tangential. A burn below circular velocity
## makes this point apogee instead. Reject such a plan before executing.
func goal() -> float:
	return data.goals_km[int(s.stage)]


func predicted_apogee() -> float:
	var rp: float = EARTH_KM + s.peri
	var a: float = (rp + EARTH_KM + s.apogee) * 0.5
	var v: float = sqrt(MU * (2.0 / rp - 1.0 / a)) + s.command / 1000.0
	return 2.0 / (2.0 / rp - v * v / MU) - rp - EARTH_KM


func _burn(seat: int, key: int) -> void:
	if s.coast > 0.0:
		return
	if seat == 1:
		match key:
			0:
				var rp: float = EARTH_KM + s.peri
				var ra := EARTH_KM + goal()
				var v_goal := sqrt(MU * (2.0 / rp - 2.0 / (rp + ra)))
				var v_start := sqrt(MU * (2.0 / rp - 2.0 / (rp + EARTH_KM + s.apogee)))
				_notice("Pilot readback · Required Δv %+.1f m/s. Commanded %+.1f m/s." % [(v_goal - v_start)*1000, s.command], 5.0)
			1:
				if predicted_apogee() < s.peri:
					_notice("Below circular speed. Increase commanded Δv.")
				elif absf(s.command) < 0.01:
					_notice("Set a nonzero impulse before arming.")
				else:
					s.armed = true
			2: s.armed = false
			3:
				s.command = 0.0
				s.armed = false
	elif key < 4:
		var change: float = [-data.large_pulse,-data.small_pulse,data.small_pulse,data.large_pulse][key]
		s.command = clampf(s.command + change, -s.reserve, s.reserve)
		s.armed = false
	elif s.armed:
		s.apogee = predicted_apogee()
		s.signed = s.command
		s.reserve -= absf(s.command)
		s.command = 0.0
		s.armed = false
		s.coast = COAST
	else:
		_notice("Hold. The pilot must arm the engine after the last change.")


func _burn_tick() -> void:
	if s.coast <= 0:
		return
	s.coast = maxf(0, s.coast - DT)
	var a: float = EARTH_KM + (s.peri + s.apogee) * 0.5
	s.orbital_time += DT / COAST * TAU * sqrt(a * a * a / MU)
	if s.coast < 1e-8:
		s.coast = 0.0
		var miss: float = absf(s.apogee - goal())
		if miss > data.tolerance_km:
			_end(false, "Missed the target by %.1f km. Compare the prediction with the pilot readback." % miss)
		elif s.stage + 1 == data.goals_km.size():
			_end(true, "Orbit confirmed · Apogee %.1f km, error %.1f km. Δv remaining %.1f m/s." % [s.apogee, miss, s.reserve])
		else:
			s.stage += 1
			_notice("High orbit achieved. Plan the return burn at perigee.", 3.0)


## Illustrative resource curves, in percent. A pressure loss derates the
## available cell output. Battery charge integrates the net bus surplus.
func _endurance(seat: int, key: int) -> void:
	if seat == 0:
		if key == 0:
			s.science = not s.science
		else:
			s.eco = not s.eco
			if s.eco:
				s.science = false
	elif key == 0:
		s.heater = not s.heater
	else:
		s.cell = not s.cell
	if s.eco and s.science:
		s.science = false
		_notice("Switch economy off before running experiments.")


func _power_tick() -> void:
	var days: float = s.time / data.seconds_per_day
	if days >= 1.0 and not s.fault:
		s.fault = true
		s.pressure -= 37.0
		_notice("O₂ supply pressure drop. Turn on the heater and monitor charge.", 4.0)
	s.pressure = clampf(s.pressure + DT * (3.6 if s.heater else -1.6), 0, 100)
	var supply := 4.0 * clampf(s.pressure / 55.0, 0, 1) if s.cell else 0.0
	var demand := (1.3 if s.eco else 2.5) + (1.7 if s.science else 0.0) + (2.5 if s.heater else 0.0)
	s.power = supply - demand
	s.battery = clampf(s.battery + DT * s.power, 0, 100)
	if s.science:
		s.science_days += DT / data.seconds_per_day
	if s.battery <= 0:
		_end(false, "Bus power lost. Shed load when heating and keep the fuel cells connected.")
	elif days >= data.days:
		_end(s.science_days >= data.science_goal - 1e-8, "Experiment data %.1f / %.0f days · Battery %.0f%% remaining." % [s.science_days, data.science_goal, s.battery])


## LVLH frame of the target in metres. x is radial, y is along track,
## z is normal. An approaching vehicle starts ahead and has negative vy.
func aim_error() -> float:
	return sqrt(s.x * s.x + s.z * s.z)


func _impulse(dx: float, dy: float, dz: float) -> void:
	var dv := sqrt(dx*dx + dy*dy + dz*dz)
	if dv <= 1e-12:
		return
	var delivered := minf(s.reserve, dv)
	s.vx += dx * delivered / dv
	s.vy += dy * delivered / dv
	s.vz += dz * delivered / dv
	s.reserve -= delivered


func _approach(seat: int, key: int) -> void:
	if s.docked or s.fault:
		_attitude(seat, key)
		return
	if seat == 1:
		if key == 0:
			s.radar = not s.radar
			if not s.radar:
				s.align = false
			return
		if not s.radar:
			_notice("Acquire radar before applying trim.")
			return
		if key == 1:
			s.align = not s.align
			return
		s.align = false
		var pulse := 0.02 if s.y < 5 else 0.05
		match key:
			2: _impulse(-pulse, 0, 0)
			3: _impulse(pulse, 0, 0)
			4: _impulse(0, 0, pulse)
			5: _impulse(0, 0, -pulse)
		return
	var impulse := 0.05 if s.y < 10.0 else 0.15
	match key:
		0: _impulse(0, -impulse, 0)
		1: _impulse(0, minf(impulse, maxf(0, -s.vy)), 0)
		2: _impulse(-s.vx, -s.vy, -s.vz)
		3: s.latch = not s.latch
		4:
			s.emergency = not s.emergency
			_notice("Dock and separate practice." if not s.emergency else "Historical rollover emergency enabled.")


func _approach_tick() -> void:
	if s.docked or s.fault:
		_attitude_tick()
		return
	var n: float = sqrt(MU / pow(EARTH_KM + data.orbit_km, 3.0))
	# Optional tracking aid cancels lateral drift with finite impulse.
	if s.align:
		var trim := Vector2(-0.24*s.x - 0.92*s.vx, -0.24*s.z - 0.92*s.vz).limit_length(0.09) * DT
		_impulse(trim.x, 0, trim.y)
	# Midpoint integration of the Hill-Clohessy-Wiltshire equations.
	var vx: float = s.vx + DT * 0.5 * (3*n*n*s.x + 2*n*s.vy)
	var vy: float = s.vy - DT * n * s.vx
	var vz: float = s.vz - DT * 0.5*n*n*s.z
	s.vx += DT * (3*n*n*(s.x + DT*0.5*s.vx) + 2*n*vy)
	s.vy -= DT * 2*n*vx
	s.vz -= DT * n*n*(s.z + DT*0.5*s.vz)
	s.x += DT * vx
	s.y += DT * vy
	s.z += DT * vz
	var lateral := sqrt(s.vx*s.vx + s.vz*s.vz)
	if not data.docking:
		if s.y <= 1.0:
			_end(false, "Keep-out boundary crossed. Match rates at 2–4 m.")
			return
		var good: bool = s.radar and s.y >= 2.0 and s.y <= 4.0 and aim_error() < 0.5 \
				and sqrt(s.vy*s.vy + lateral*lateral) < 0.1
		s.hold = s.hold + DT if good else 0.0
		if s.hold >= 5.0 - 1e-8:
			_end(true, "Station keeping verified at %.2f m for 5 s. Δv used %.2f m/s." % [s.y, data.budget - s.reserve])
	elif s.y <= 0.0:
		if not s.latch or not s.radar:
			_end(false, "Contact without an armed latch and radar lock.")
		elif aim_error() > 0.16 or lateral > 0.12:
			_end(false, "Port alignment failed. Trim to less than 0.16 m offset and 0.12 m/s drift.")
		elif -s.vy < 0.02 or -s.vy > 0.20:
			_end(false, "Contact at %.2f m/s. Approach between 0.02 and 0.20 m/s." % -s.vy)
		else:
			# Inelastic capture. Vehicle and target now share an attitude.
			s.docked = true
			s.stage = 1
			s.x = 0.0
			s.y = 0.0
			s.z = 0.0
			s.vx = 0.0
			s.vy = 0.0
			s.vz = 0.0
			_notice("Capture confirmed. Combined roll inertia now 2.8×.", 2.5)
	if s.y > 100.0:
		_end(false, "Target out of the terminal approach corridor.")


func _attitude(seat: int, key: int) -> void:
	if seat == 0:
		if key == 0 and s.docked:
			if s.emergency and not s.fault:
				_notice("Hold the combined configuration for a systems check.")
				return
			s.docked = false
			s.stage = 2
			s.vy = 0.4
			if not s.fault:
				_end(true, "Hard dock and clean separation confirmed.")
		elif key == 1:
			if s.isolated and not s.docked:
				s.braking = true
			else:
				_notice("Separate and isolate OAMS before using RCS.")
	elif key == 0:
		if s.docked:
			_notice("Undock before isolating OAMS in this exercise.")
		else:
			s.isolated = true
	elif not s.isolated:
		var dv := minf(0.05, s.reserve)
		s.spin += (-1 if key == 1 else 1) * 120.0 * dv / (2.8 if s.docked else 1.0)
		s.reserve -= dv


func _attitude_tick() -> void:
	s.timer += DT
	if s.emergency and s.timer >= 5.0 and not s.fault:
		s.fault = true
		s.message_end = 0.0
	if not s.docked:
		s.y += s.vy * DT
	if s.fault and not s.isolated:
		# Constant disturbance torque. Separation changes angular
		# acceleration but does not instantaneously change roll rate.
		s.spin += DT * 18.0 / (2.8 if s.docked else 1.0)
	if s.braking:
		var available := minf(DT, s.jet_time)
		s.jet_time -= available
		s.spin = move_toward(s.spin, 0.0, 65.0*available)
	s.roll = fposmod(s.roll + s.spin * DT, 360.0)
	s.peak = maxf(s.peak, absf(s.spin))
	if absf(s.spin) >= 240.0:
		_end(false, "Uncontrolled roll. Separate, isolate, then use the RCS stop.")
	elif s.braking and absf(s.spin) < 0.1:
		_end(true, "Roll arrested. Peak %.1f°/s · RCS firing time %.2f s. Prepare for early return." % [s.peak, 4.0 - s.jet_time])
	elif s.jet_time <= 0:
		_end(false, "RCS reserve exhausted.")


## Planar tether in the co-moving frame. Reeling changes free length.
## A spring and damper carry tension only on extension. The hard stop
## removes outward radial velocity and preserves tangential velocity.
func can_photograph() -> bool:
	return s.out and absf(s.x - data.work_m) <= 0.55 and absf(s.vx) <= 0.25


func _eva(seat: int, key: int) -> void:
	if seat == 0:
		match key:
			0:
				if s.out:
					_notice("Hatch must remain open during EVA.")
				else:
					s.hatch = not s.hatch
					if s.work and not s.hatch:
						_end(true, "Hatch secured. Work complete with %.0f seconds of suit reserve." % s.oxygen)
			1: s.line = 1
			2: s.line = 0
			3: s.line = -1
			4:
				if s.clip == STEPS and s.travel == 0:
					s.restraint = not s.restraint
				else:
					_notice("Reach the worksite handhold first.")
		return
	if key == 0:
		if not s.hatch:
			_notice("Open the hatch first.")
		elif not s.out:
			s.out = true
			s.x = 0.20
			s.vx = 0.0 if data.rails else 0.16
			s.stage = 1
		elif s.x < 0.48 and absf(s.vx) < 0.40 and s.travel == 0:
			s.out = false
			s.x = 0.0
			s.vx = 0.0
			s.line = 0
		else:
			_notice("Return within 0.48 m and slow below 0.40 m/s to enter.")
		return
	if not s.out:
		_notice("Exit the capsule first.")
		return
	if data.rails:
		if key == 3:
			if s.restraint:
				s.work = true
				s.stage = 2
				_notice("Fitting secured. Release the restraint for the return traverse.")
			else:
				_notice("Secure the worksite restraint first.")
		elif s.restraint:
			_notice("Commander must release the restraint.")
		elif s.travel == 0:
			var grip := clampi(int(s.clip) + (1 if key == 1 else -1), 0, STEPS)
			if grip_m(grip) > s.rope:
				_notice("Pay out enough tether to reach the next grip.")
			elif grip != s.clip:
				s.grip = grip
				s.travel = 1.0
		return
	if key == 4:
		if can_photograph():
			s.work = true
			s.stage = 2
			_notice("Picture acquired. Reel in the tether.")
		else:
			_notice("Stay within 0.55 m of the marker and below 0.25 m/s.")
		return
	var pulse: float = [0.0, 0.18, -0.18, -s.vx][key]
	var delivered := clampf(pulse, -s.reserve, s.reserve)
	s.vx += delivered
	s.reserve -= absf(delivered)


func grip_m(i: int) -> float:
	return lerpf(0.20, data.work_m, float(i)/STEPS)


func _eva_tick() -> void:
	var min_length := 0.2
	if data.rails and s.out:
		min_length = maxf(grip_m(s.clip), grip_m(s.grip))
	s.rope = clampf(s.rope + DT * s.line * 0.55, min_length, data.tether_m)
	if is_equal_approx(s.rope, min_length) or is_equal_approx(s.rope, data.tether_m):
		s.line = 0
	if not s.out:
		return
	s.oxygen -= DT
	if s.oxygen <= 0:
		_end(false, "Suit reserve depleted. Allow time to return and enter the cabin.")
		return
	if data.rails:
		if s.travel > 0:
			s.travel = maxf(0.0, s.travel - DT)
			s.x = lerpf(grip_m(s.clip), grip_m(s.grip), smoothstep(0, 1, 1.0 - s.travel))
			if s.travel <= 0:
				s.clip = s.grip
		return
	var pos := Vector2(s.x, s.y)
	var vel := Vector2(s.vx, s.vy)
	var radial := pos.normalized()
	var extension: float = pos.length() - s.rope
	var radial_speed := vel.dot(radial)
	s.strain = maxf(0.0, extension*18.0 + radial_speed*5.0) if extension > 0.0 else 0.0
	vel -= radial * s.strain * DT
	pos += vel * DT
	if pos.length() > s.rope + 0.12:
		radial = pos.normalized()
		pos = radial * (s.rope + 0.12)
		vel -= radial * maxf(0.0, vel.dot(radial))
	if pos.x < 0.16:
		pos.x = 0.16
		vel.x = maxf(vel.x, 0.0)
	s.x = pos.x
	s.y = pos.y
	s.vx = vel.x
	s.vy = vel.y
