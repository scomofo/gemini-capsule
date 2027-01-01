## Flight Evaluation system (ROADMAP M5B / Training Sim).
## Tracks live astronaut training performance across attitude control precision,
## propellant economy, malfunction response time, procedure execution, and safety envelope.
## Computes a numerical score (0-100), grade (S/A/B/C/F), and detailed debrief notes.
class_name FlightEvaluation
extends Node

signal evaluation_updated(score: float, rating: String)

var _active := true
var _total_time_s := 0.0
var _att_error_sum := 0.0
var _att_sample_count := 0
var _initial_oams_kg := -1.0
var _initial_rcs_kg := -1.0
var _prop_used_oams_kg := 0.0
var _prop_used_rcs_kg := 0.0
var _active_faults: Dictionary = {} # fault_id -> start_time_s
var _fault_response_times: Array = [] # Array of floats (seconds)
var _safety_violations := 0
var _max_g := 0.0
var _min_cabin_pressure_psia := 100.0
var _min_bus_volts := 100.0
var _debrief_notes: PackedStringArray = []

# Edge-triggered safety excursion latches
var _violated_g := false
var _violated_volts := false
var _violated_cabin := false


func _ready() -> void:
	reset()
	SimClock.add_ticker(tick, SimClock.Stage.DEPENDENT)


func _exit_tree() -> void:
	SimClock.remove_ticker(tick)


func reset() -> void:
	_total_time_s = 0.0
	_att_error_sum = 0.0
	_att_sample_count = 0
	_initial_oams_kg = -1.0
	_initial_rcs_kg = -1.0
	_prop_used_oams_kg = 0.0
	_prop_used_rcs_kg = 0.0
	_active_faults.clear()
	_fault_response_times.clear()
	_safety_violations = 0
	_max_g = 0.0
	_min_cabin_pressure_psia = 100.0
	_min_bus_volts = 100.0
	_debrief_notes.clear()
	_violated_g = false
	_violated_volts = false
	_violated_cabin = false
	_publish()


func tick(dt: float) -> void:
	# Leave the landing result stable while the crew reads the debrief.
	if not _active or dt <= 0.0 or Bus.get_value("mission.event.splashdown", false):
		return
	_total_time_s += dt

	# Attitude rates evaluation (deg/s magnitude)
	var p: float = absf(float(Bus.get_value("guid.rate.pitch", 0.0)))
	var y: float = absf(float(Bus.get_value("guid.rate.yaw", 0.0)))
	var r: float = absf(float(Bus.get_value("guid.rate.roll", 0.0)))
	var rate_mag := sqrt(p * p + y * y + r * r)

	# If in attitude hold / rate command mode, evaluate rate error
	var ace_active: bool = Bus.get_value("ace.active", false)
	if ace_active:
		# A 1 s accelerated coast sample represents 50 ordinary steps.
		var samples := maxi(1, roundi(dt / SimClock.FIXED_DT))
		_att_error_sum += rate_mag * samples
		_att_sample_count += samples

	# Propellant accounting
	var current_oams: float = float(Bus.get_value("prop.oams.qty_kg", 0.0))
	var current_rcs := float(Bus.get_value("prop.rcs_a.qty_kg", 0.0)) + float(Bus.get_value("prop.rcs_b.qty_kg", 0.0))
	if _initial_oams_kg < 0.0 and current_oams > 0.0:
		_initial_oams_kg = current_oams
	if _initial_rcs_kg < 0.0 and current_rcs > 0.0:
		_initial_rcs_kg = current_rcs

	if _initial_oams_kg > 0.0:
		_prop_used_oams_kg = maxf(0.0, _initial_oams_kg - current_oams)
	if _initial_rcs_kg > 0.0:
		_prop_used_rcs_kg = maxf(0.0, _initial_rcs_kg - current_rcs)

	# Edge-triggered safety envelope checks
	var accel_g: float = float(Bus.get_value("dyn.accel_g", 0.0))
	if accel_g > _max_g:
		_max_g = accel_g
	if accel_g > 8.5:
		if not _violated_g:
			_violated_g = true
			_record_safety_violation("Extreme G-load exceeded limit: %.1f g" % accel_g)
	else:
		_violated_g = false

	var volts: float = float(Bus.get_value("elec.bus.main.volts", 0.0))
	if volts > 0.0 and volts < _min_bus_volts:
		_min_bus_volts = volts
	if volts > 0.0 and volts < 20.0 and _total_time_s > 5.0:
		if not _violated_volts:
			_violated_volts = true
			_record_safety_violation("Main bus severe undervoltage: %.1f V" % volts)
	else:
		_violated_volts = false

	var cabin_p := float(Bus.get_value("sim.faults.cabin_pressure_psia", 5.0))
	if cabin_p < _min_cabin_pressure_psia:
		_min_cabin_pressure_psia = cabin_p
	if cabin_p < 3.0:
		if not _violated_cabin:
			_violated_cabin = true
			_record_safety_violation("Cabin pressure critical: %.2f psia" % cabin_p)
	else:
		_violated_cabin = false

	_publish()


func record_fault_injected(fault_id: String) -> void:
	if not _active_faults.has(fault_id):
		_active_faults[fault_id] = _total_time_s


func record_fault_cleared(fault_id: String) -> void:
	if _active_faults.has(fault_id):
		var duration: float = _total_time_s - float(_active_faults[fault_id])
		_active_faults.erase(fault_id)
		_fault_response_times.append(duration)
		_publish()


func _record_safety_violation(note: String) -> void:
	_safety_violations += 1
	if not _debrief_notes.has(note):
		_debrief_notes.append(note)


func get_avg_att_error() -> float:
	return _att_error_sum / maxf(1.0, float(_att_sample_count))


func get_total_propellant_used() -> float:
	return _prop_used_oams_kg + _prop_used_rcs_kg


func calculate_score() -> float:
	var score := 100.0

	# Penalty for attitude rate drift / instability
	var avg_rate := get_avg_att_error()
	if avg_rate > 0.5:
		score -= minf(25.0, (avg_rate - 0.5) * 10.0)

	# Penalty for excess propellant usage (> 20 kg)
	var prop := get_total_propellant_used()
	if prop > 20.0:
		score -= minf(20.0, (prop - 20.0) * 0.5)

	# Penalty for slow fault reaction times (> 15 simulated seconds on average)
	if not _fault_response_times.is_empty():
		var total_resp := 0.0
		for t in _fault_response_times:
			total_resp += float(t)
		var avg_resp := total_resp / _fault_response_times.size()
		if avg_resp > 15.0:
			score -= minf(25.0, (avg_resp - 15.0) * 1.5)

	# Severe penalty for safety violations
	score -= float(_safety_violations) * 15.0

	return clampf(score, 0.0, 100.0)


func calculate_rating() -> String:
	var score := calculate_score()
	if _safety_violations >= 3:
		return "F - Unqualified"
	if score >= 92.0:
		return "S - Elite Command Pilot"
	elif score >= 82.0:
		return "A - Excellent Flight"
	elif score >= 70.0:
		return "B - Proficient"
	elif score >= 55.0:
		return "C - Satisfactory"
	else:
		return "F - Below Standard"


func generate_debrief() -> String:
	var score := calculate_score()
	var rating := calculate_rating()
	var lines := PackedStringArray()
	lines.append("=== GEMINI SIMULATOR FLIGHT DEBRIEF ===")
	lines.append("Rating: %s (Score: %.1f / 100)" % [rating, score])
	lines.append("Flight Duration: %.1f s" % _total_time_s)
	lines.append("Average Attitude Rate Error: %.2f deg/s" % get_avg_att_error())
	lines.append("Propellant Consumed: OAMS %.1f kg | RCS %.1f kg" % [_prop_used_oams_kg, _prop_used_rcs_kg])
	if not _fault_response_times.is_empty():
		var avg_f: float = 0.0
		for t in _fault_response_times:
			avg_f += float(t)
		avg_f /= float(_fault_response_times.size())
		lines.append("Avg Fault Reaction Time: %.1f s (%d resolved)" % [avg_f, _fault_response_times.size()])
	if _safety_violations > 0:
		lines.append("Safety Envelope Violations: %d" % _safety_violations)
		for note in _debrief_notes:
			lines.append(" - " + note)
	else:
		lines.append("Safety Envelope: All parameters maintained within limits.")
	return "\n".join(lines)


func _publish() -> void:
	var score := calculate_score()
	var rating := calculate_rating()
	Bus.set_value("sim.eval.score", score)
	Bus.set_value("sim.eval.rating", rating)
	Bus.set_value("sim.eval.att_error_deg_s", get_avg_att_error())
	Bus.set_value("sim.eval.prop_used_kg", get_total_propellant_used())
	Bus.set_value("sim.eval.safety_violations", _safety_violations)
	Bus.set_value("sim.eval.debrief", generate_debrief())
	evaluation_updated.emit(score, rating)


func snapshot() -> Dictionary:
	return {
		"total_time_s": _total_time_s,
		"att_error_sum": _att_error_sum,
		"att_sample_count": _att_sample_count,
		"initial_oams_kg": _initial_oams_kg,
		"initial_rcs_kg": _initial_rcs_kg,
		"prop_used_oams_kg": _prop_used_oams_kg,
		"prop_used_rcs_kg": _prop_used_rcs_kg,
		"active_faults": _active_faults.duplicate(),
		"fault_response_times": _fault_response_times.duplicate(),
		"safety_violations": _safety_violations,
		"max_g": _max_g,
		"min_cabin_pressure_psia": _min_cabin_pressure_psia,
		"min_bus_volts": _min_bus_volts,
		"debrief_notes": Array(_debrief_notes),
		"violated_g": _violated_g,
		"violated_volts": _violated_volts,
		"violated_cabin": _violated_cabin,
	}


func restore(data: Dictionary) -> void:
	_total_time_s = float(data.get("total_time_s", 0.0))
	_att_error_sum = float(data.get("att_error_sum", 0.0))
	_att_sample_count = int(data.get("att_sample_count", 0))
	_initial_oams_kg = float(data.get("initial_oams_kg", -1.0))
	_initial_rcs_kg = float(data.get("initial_rcs_kg", -1.0))
	_prop_used_oams_kg = float(data.get("prop_used_oams_kg", 0.0))
	_prop_used_rcs_kg = float(data.get("prop_used_rcs_kg", 0.0))
	_active_faults = Dictionary(data.get("active_faults", {})).duplicate()
	_fault_response_times = Array(data.get("fault_response_times", [])).duplicate()
	_safety_violations = int(data.get("safety_violations", 0))
	_max_g = float(data.get("max_g", 0.0))
	_min_cabin_pressure_psia = float(data.get("min_cabin_pressure_psia", 100.0))
	_min_bus_volts = float(data.get("min_bus_volts", 100.0))
	_debrief_notes = PackedStringArray(data.get("debrief_notes", []))
	_violated_g = bool(data.get("violated_g", false))
	_violated_volts = bool(data.get("violated_volts", false))
	_violated_cabin = bool(data.get("violated_cabin", false))
	_publish()
