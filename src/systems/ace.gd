## Attitude Control Electronics (PHYSICS.md §5). Reads the hand controller
## and the selected mode, compares with the measured body rates, and commands
## thrusters by group. Only fires when powered from Main Bus A and switched
## on.
##
## Reads:  ctl.hand_controller.pitch|yaw|roll (-1..1)
##         ctl.ace.mode (0 DIRECT, 1 PULSE, 2 RATE CMD), ctl.ace.power (0/1)
##         ctl.ace.system ("OAMS" | "RCS_A" | "RCS_B")
##         guid.rate.pitch|yaw|roll (deg/s), elec.main_bus_a.volts
## Writes: prop.thruster.<id>.cmd (bool), ace.active (bool)
extends Node

enum Mode { DIRECT, PULSE, RATE_CMD }

@export var max_rate_deg_s: Vector3 = Vector3(15.0, 10.0, 10.0)  ## roll, pitch, yaw full deflection
@export var rate_deadband_deg_s: float = 0.2
@export var detent: float = 0.10

var table: ThrusterTable
var _pulse_armed := {"pitch": true, "yaw": true, "roll": true}
var _pulse_timer := {}   # id -> seconds remaining


func _ready() -> void:
	if table == null:
		table = ThrusterTable.load_default()
	SimClock.add_ticker(tick)


func _exit_tree() -> void:
	SimClock.remove_ticker(tick)


func tick(dt: float) -> void:
	var powered: bool = int(Bus.get_value("ctl.ace.power", 0)) == 1 \
		and float(Bus.get_value("elec.main_bus_a.volts", 0.0)) >= 20.0
	Bus.set_value("ace.active", powered)
	var system: String = Bus.get_value("ctl.ace.system", "OAMS")
	var mode: int = int(Bus.get_value("ctl.ace.mode", Mode.RATE_CMD))
	var cmds := {}  # group -> bool
	if powered:
		for axis in ["roll", "pitch", "yaw"]:
			var stick := float(Bus.get_value("ctl.hand_controller." + axis, 0.0))
			var rate := float(Bus.get_value("guid.rate." + axis, 0.0))
			var idx: int = {"roll": 0, "pitch": 1, "yaw": 2}[axis]
			var fire := 0
			match mode:
				Mode.DIRECT:
					fire = signi(int(stick / detent)) if absf(stick) > detent else 0
				Mode.PULSE:
					if absf(stick) > detent:
						if _pulse_armed[axis]:
							fire = 1 if stick > 0.0 else -1
							_pulse_armed[axis] = false
					else:
						_pulse_armed[axis] = true
				Mode.RATE_CMD:
					var cmd_rate := 0.0 if absf(stick) < detent else stick * max_rate_deg_s[idx]
					var err := cmd_rate - rate
					if absf(err) > rate_deadband_deg_s:
						fire = 1 if err > 0.0 else -1
			if fire != 0:
				cmds[axis + ("+" if fire > 0 else "-")] = true
	# Apply pulse minimum impulse: a commanded pulse stays on for min_impulse.
	for group in cmds:
		for id in table.group_in_system(group, system):
			_pulse_timer[id] = maxf(_pulse_timer.get(id, 0.0), table.thrusters[id]["min_impulse"])
	for id in table.thrusters:
		var on := false
		if _pulse_timer.get(id, 0.0) > 0.0:
			on = true
			_pulse_timer[id] -= dt
		Bus.set_value("prop.thruster.%s.cmd" % id, on)
