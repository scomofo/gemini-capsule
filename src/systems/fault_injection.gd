## Fault Injection system (ROADMAP M5B / Training Sim).
## Manages live spacecraft malfunctions and failures for astronaut training scenarios.
## Injects dynamic system faults (thruster runaway, electrical bus overload, ECS cabin leak,
## rate gyro drift) and supports checkpoint serialization and procedure runner integration.
class_name FaultInjection
extends Node

signal fault_injected(fault_id: String)
signal fault_cleared(fault_id: String)

var active_faults: Dictionary = {} # fault_id -> Dictionary of parameters
var flight_evaluation: Node = null


func _ready() -> void:
	_publish()


func tick(_dt: float) -> void:
	# Continuous effects of active faults
	if active_faults.has("oams_thruster_runaway"):
		var tca: int = int(active_faults["oams_thruster_runaway"].get("tca", 1))
		# Apply uncommanded roll/yaw disturbance torque through command channel
		Bus.set_value("ctl.fault.uncommanded_torque_pitch", float(active_faults["oams_thruster_runaway"].get("pitch_nm", 0.0)))
		Bus.set_value("ctl.fault.uncommanded_torque_yaw", float(active_faults["oams_thruster_runaway"].get("yaw_nm", 150.0)))
		Bus.set_value("ctl.fault.uncommanded_torque_roll", float(active_faults["oams_thruster_runaway"].get("roll_nm", 100.0)))

	if active_faults.has("electrical_bus_overload"):
		var amps: float = float(active_faults["electrical_bus_overload"].get("extra_amps", 25.0))
		Bus.set_value("ctl.elec.fault.ace.extra_amps", amps)

	if active_faults.has("ecs_cabin_leak"):
		var leak_rate: float = float(active_faults["ecs_cabin_leak"].get("leak_psi_s", 0.05))
		Bus.set_value("ctl.ecs.fault.cabin_leak_psi_s", leak_rate)

	if active_faults.has("rate_gyro_drift"):
		var pitch_drift: float = float(active_faults["rate_gyro_drift"].get("pitch_deg_s", 1.5))
		Bus.set_value("ctl.fault.gyro_drift_pitch", pitch_drift)


func inject_fault(fault_id: String, params: Dictionary = {}) -> bool:
	active_faults[fault_id] = params.duplicate()
	_apply_fault_onset(fault_id, params)
	_publish()
	fault_injected.emit(fault_id)
	if flight_evaluation and flight_evaluation.has_method("record_fault_injected"):
		flight_evaluation.call("record_fault_injected", fault_id)
	return true


func clear_fault(fault_id: String) -> bool:
	if not active_faults.has(fault_id):
		return false
	var params: Dictionary = active_faults[fault_id]
	active_faults.erase(fault_id)
	_apply_fault_removal(fault_id, params)
	_publish()
	fault_cleared.emit(fault_id)
	if flight_evaluation and flight_evaluation.has_method("record_fault_cleared"):
		flight_evaluation.call("record_fault_cleared", fault_id)
	return true


func clear_all_faults() -> void:
	var keys := active_faults.keys()
	for k in keys:
		clear_fault(k)


func is_fault_active(fault_id: String) -> bool:
	return active_faults.has(fault_id)


func _apply_fault_onset(fault_id: String, params: Dictionary) -> void:
	match fault_id:
		"oams_thruster_runaway":
			Bus.set_value("ctl.fault.thruster_runaway_active", true)
		"electrical_bus_overload":
			Bus.set_value("ctl.elec.fault.ace.extra_amps", float(params.get("extra_amps", 25.0)))
		"ecs_cabin_leak":
			Bus.set_value("ctl.ecs.fault.cabin_leak_psi_s", float(params.get("leak_psi_s", 0.05)))
		"rate_gyro_drift":
			Bus.set_value("ctl.fault.gyro_drift_pitch", float(params.get("pitch_deg_s", 1.5)))


func _apply_fault_removal(fault_id: String, _params: Dictionary) -> void:
	match fault_id:
		"oams_thruster_runaway":
			Bus.set_value("ctl.fault.thruster_runaway_active", false)
			Bus.set_value("ctl.fault.uncommanded_torque_pitch", 0.0)
			Bus.set_value("ctl.fault.uncommanded_torque_yaw", 0.0)
			Bus.set_value("ctl.fault.uncommanded_torque_roll", 0.0)
		"electrical_bus_overload":
			Bus.set_value("ctl.elec.fault.ace.extra_amps", 0.0)
		"ecs_cabin_leak":
			Bus.set_value("ctl.ecs.fault.cabin_leak_psi_s", 0.0)
		"rate_gyro_drift":
			Bus.set_value("ctl.fault.gyro_drift_pitch", 0.0)


func _publish() -> void:
	var active_list := PackedStringArray(active_faults.keys())
	Bus.set_value("sim.faults.active", active_list)
	Bus.set_value("sim.faults.count", active_list.size())


func snapshot() -> Dictionary:
	return {
		"active_faults": active_faults.duplicate(true)
	}


func restore(data: Dictionary) -> void:
	clear_all_faults()
	var restored: Dictionary = data.get("active_faults", {})
	for k in restored:
		inject_fault(k, Dictionary(restored[k]))
