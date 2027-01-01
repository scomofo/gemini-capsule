## Opt-in training faults. Publish on injection so even a synchronous
## procedure's first simulation step sees the disturbance.
class_name FaultInjection
extends Node

signal fault_injected(fault_id: String)
signal fault_cleared(fault_id: String)

const PARAMS := {
	"oams_thruster_runaway": ["tca", "pitch_nm", "yaw_nm", "roll_nm"],
	"electrical_bus_overload": ["extra_amps"],
	"ecs_cabin_leak": ["leak_psi_s"],
	"rate_gyro_drift": ["pitch_deg_s"],
	"retro_3_out": [],
	"retro_3_partial": [],
	"platform_loss": [],
	"computer_halt": [],
	"uhf_1_loss": [],
	"drogue_circuit": [],
	"booster_cutoff": [],
}
## Synthetic drill gauge, independent of the ECS routing model.
const NOMINAL_PRESSURE_PSIA := 5.0

var active_faults: Dictionary = {}
var flight_evaluation: Node
var _cabin_pressure_psia := NOMINAL_PRESSURE_PSIA


static func engaged(id: String) -> bool:
	return Bus.get_value("sim.faults.count", 0) > 0 and id in Bus.get_value("sim.faults.active", [])


static func valid_fault(fault_id: String, params: Dictionary) -> bool:
	if not PARAMS.has(fault_id):
		return false
	for key in params:
		var value: Variant = params[key]
		if key not in PARAMS[fault_id] or not (value is int or value is float) or not is_finite(float(value)):
			return false
		if key in ["leak_psi_s", "extra_amps"] and value < 0:
			return false
		if key == "tca" and (value < 1 or value > 16 or floorf(value) != value):
			return false
	return true


func _ready() -> void:
	SimClock.add_ticker(tick, SimClock.Stage.INPUT)
	publish_state()


func _exit_tree() -> void:
	SimClock.remove_ticker(tick)


func tick(dt: float) -> void:
	if active_faults.has("ecs_cabin_leak"):
		var rate := float(active_faults["ecs_cabin_leak"].get("leak_psi_s", 0.05))
		_cabin_pressure_psia = maxf(0.0, _cabin_pressure_psia - rate * dt)
		Bus.set_value("sim.faults.cabin_pressure_psia", _cabin_pressure_psia)


func inject_fault(fault_id: String, params: Dictionary = {}) -> bool:
	if not valid_fault(fault_id, params) or active_faults.has(fault_id):
		return false
	active_faults[fault_id] = params.duplicate()
	publish_state()
	if flight_evaluation:
		flight_evaluation.record_fault_injected(fault_id)
	fault_injected.emit(fault_id)
	return true


func clear_fault(fault_id: String) -> bool:
	if not active_faults.erase(fault_id):
		return false
	_apply(fault_id, {}, false)
	publish_state()
	if flight_evaluation:
		flight_evaluation.record_fault_cleared(fault_id)
	fault_cleared.emit(fault_id)
	return true


func clear_all_faults() -> void:
	for key in active_faults.keys():
		clear_fault(key)


func is_fault_active(fault_id: String) -> bool:
	return active_faults.has(fault_id)


func _apply(fault_id: String, params: Dictionary, active: bool) -> void:
	match fault_id:
		"oams_thruster_runaway":
			Bus.set_value("ctl.fault.thruster_runaway_active", active)
			Bus.set_value("ctl.fault.uncommanded_torque_pitch", float(params.get("pitch_nm", 0.0)) if active else 0.0)
			Bus.set_value("ctl.fault.uncommanded_torque_yaw", float(params.get("yaw_nm", 150.0)) if active else 0.0)
			Bus.set_value("ctl.fault.uncommanded_torque_roll", float(params.get("roll_nm", 100.0)) if active else 0.0)
		"electrical_bus_overload":
			Bus.set_value("ctl.elec.fault.ace.extra_amps", float(params.get("extra_amps", 25.0)) if active else 0.0)
		"ecs_cabin_leak":
			Bus.set_value("ctl.ecs.fault.cabin_leak_psi_s", float(params.get("leak_psi_s", 0.05)) if active else 0.0)
			if not active:
				_cabin_pressure_psia = NOMINAL_PRESSURE_PSIA
		"rate_gyro_drift":
			Bus.set_value("ctl.fault.gyro_drift_pitch", float(params.get("pitch_deg_s", 1.5)) if active else 0.0)


func publish_state() -> void:
	for key in active_faults:
		_apply(key, active_faults[key], true)
	Bus.set_value("sim.faults.active", PackedStringArray(active_faults.keys()))
	Bus.set_value("sim.faults.count", active_faults.size())
	Bus.set_value("sim.faults.cabin_pressure_psia", _cabin_pressure_psia)


func snapshot() -> Dictionary:
	return {"active_faults": active_faults.duplicate(true), "cabin_pressure_psia": _cabin_pressure_psia}


func restore(data: Dictionary, timed_faults: Dictionary = {}) -> void:
	active_faults = Dictionary(data.get("active_faults", {})).duplicate(true)
	# A partial save can retain the command and its response timer but lose
	# the fault owner. Cancel only those effects, preserving independent
	# breaker fixtures and avoiding live fault callbacks during restoration.
	for id in timed_faults:
		if not active_faults.has(id):
			_apply(id, {}, false)
	_cabin_pressure_psia = NOMINAL_PRESSURE_PSIA
	if active_faults.has("ecs_cabin_leak"):
		_cabin_pressure_psia = float(data.get("cabin_pressure_psia", NOMINAL_PRESSURE_PSIA))
	publish_state()
