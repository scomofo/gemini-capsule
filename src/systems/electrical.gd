## Electrical power system, first cut. Two main buses fed by batteries
## (spacecraft 3/4 configuration) through MAIN BATT switches, a bus tie, and
## breaker-gated loads. Enough for a switch to light a lamp for the right
## reason; fuel cells and load-dependent voltage arrive in M4.
##
## Reads:   ctl.elec.main_batt_a (0/1), ctl.elec.main_batt_b (0/1),
##          ctl.elec.bus_tie (0/1), ctl.elec.cabin_lights (0/1),
##          ctl.elec.cb.cabin_lights (bool, breaker closed; default closed)
## Writes:  elec.main_bus_a.volts, elec.main_bus_b.volts,
##          elec.ind.main_bus_a, elec.ind.main_bus_b, elec.cabin_lights.on
extends Node

const BATTERY_VOLTS: float = 28.0
const LAMP_MIN_VOLTS: float = 20.0

var _batt_a_charge: float = 1.0   # fraction, drains slowly under load
var _batt_b_charge: float = 1.0
var _discharge_per_s: float = 1.0 / (72.0 * 3600.0)  # ~3 days at nominal load


func _ready() -> void:
	SimClock.add_ticker(tick)


func _exit_tree() -> void:
	SimClock.remove_ticker(tick)


func tick(dt: float) -> void:
	var a_on := int(Bus.get_value("ctl.elec.main_batt_a", 0)) == 1
	var b_on := int(Bus.get_value("ctl.elec.main_batt_b", 0)) == 1
	var tie := int(Bus.get_value("ctl.elec.bus_tie", 0)) == 1
	var va := BATTERY_VOLTS * _sag(_batt_a_charge) if a_on else 0.0
	var vb := BATTERY_VOLTS * _sag(_batt_b_charge) if b_on else 0.0
	if tie:
		var v := maxf(va, vb)
		va = v
		vb = v
	if va > 0.0:
		_batt_a_charge = maxf(_batt_a_charge - _discharge_per_s * dt, 0.0)
	if vb > 0.0:
		_batt_b_charge = maxf(_batt_b_charge - _discharge_per_s * dt, 0.0)
	Bus.set_value("elec.main_bus_a.volts", va)
	Bus.set_value("elec.main_bus_b.volts", vb)
	Bus.set_value("elec.ind.main_bus_a", va >= LAMP_MIN_VOLTS)
	Bus.set_value("elec.ind.main_bus_b", vb >= LAMP_MIN_VOLTS)
	var lights_sw := int(Bus.get_value("ctl.elec.cabin_lights", 0)) == 1
	var lights_cb := bool(Bus.get_value("ctl.elec.cb.cabin_lights", true))
	Bus.set_value("elec.cabin_lights.on", lights_sw and lights_cb and va >= LAMP_MIN_VOLTS)


## Simple open-circuit voltage curve: flat, then falling in the last 20%.
static func _sag(charge: float) -> float:
	return clampf(charge / 0.2, 0.6, 1.0)
