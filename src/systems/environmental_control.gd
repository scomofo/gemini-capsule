## SC-4 high-rate oxygen valve and equipment-disconnect relay logic.
## SEDR 300 IV Fig. 4-5 / 4-14..15 and VI Fig. 6-8 / 6-14 distinguish
## mechanical valve position, the pre-TR5 non-latching relay K7-3, and
## the post-TR5 latched equipment/warning relays K7-7/K7-8.
## This is routing and nominal demand, not a gas/pressure/thermal solver.
extends Node

const INPUT_CHANNELS := ["ctl.seq.o2_hi_rate", "ctl.ecs.o2_recock"]
# VI 6-37/6-43: 0.08 +/- 0.008 lb/min per crew member. SC-4 has two.
const NOMINAL_DEMAND_KG_S := 0.08 * 2.0 * 0.45359237 / 60.0

var valve_open: bool = false
var reentry_mode: bool = false
var disconnect_latched: bool = false
var _prev: Dictionary = {}


func _ready() -> void:
	SimClock.add_ticker(tick, SimClock.Stage.SYSTEMS)
	publish_state()


func _exit_tree() -> void:
	SimClock.remove_ticker(tick)


static func command_powered() -> bool:
	# SC-3/4 circuit in SEDR 300 IV Fig 4-5: Common Control -> O2 HI RATE.
	return preload("res://src/systems/sequence_feeds.gd").powered("o2_hi_rate")


func _edge(channel: String) -> bool:
	var now := bool(Bus.get_value(channel, false))
	var before := bool(_prev.get(channel, false))
	_prev[channel] = now
	return now and not before


func tick(_dt: float) -> void:
	# Consume both physical edges even with command power absent. RECOCK's
	# electrical reset contact, unlike its mechanical motion, is level-held.
	var select := _edge("ctl.seq.o2_hi_rate")
	var recock := _edge("ctl.ecs.o2_recock")
	var recock_held := bool(Bus.get_value("ctl.ecs.o2_recock", false))
	var powered := command_powered()
	var tr := float(Bus.get_value("mission.retrofire_get_s", -1.0))
	if powered and preload("res://src/systems/sequence_feeds.gd").powered("tr5") and tr >= 0.0 and SimClock.get_seconds >= tr - 300.0:
		reentry_mode = true
	# VI 6-29/6-41: cable motion closes the high-rate path and reopens the
	# normal butterfly; the de-energized solenoid latch holds that position.
	# A held mechanical reset takes priority over simultaneous selection.
	if recock:
		valve_open = false
	if select and powered and not recock_held:
		valve_open = true
	# The TR-5 mode relay transfers an already-open valve to the latching
	# path. No new HI RATE press is needed at that transfer.
	if powered:
		if recock_held:
			disconnect_latched = false
		elif reentry_mode and valve_open:
			disconnect_latched = true
	publish_state()


func publish_state() -> void:
	var disconnected := disconnect_latched or (not reentry_mode and valve_open and command_powered())
	Bus.set_value("ecs.o2.high_rate_open", valve_open)
	Bus.set_value("ecs.suit.recirculation_open", not valve_open)
	Bus.set_value("ecs.o2.reentry_mode", reentry_mode)
	Bus.set_value("ecs.o2.disconnect_latched", disconnect_latched)
	Bus.set_value("ecs.equipment_disconnect", disconnected)
	# Demand is intentionally not labelled delivered flow or bottle depletion:
	# the common manifold can use primary oxygen before secondary takeover.
	Bus.set_value("ecs.o2.high_rate_demand_kg_s", NOMINAL_DEMAND_KG_S if valve_open else 0.0)
	# Retain the existing public alias, now backed by physical routing state.
	Bus.set_value("seq.o2_hi_rate_selected", valve_open)


func snapshot() -> Dictionary:
	var inputs := {}
	for channel in INPUT_CHANNELS:
		inputs[channel] = bool(_prev.get(channel, false))
	return {"valve_open": valve_open, "reentry_mode": reentry_mode,
		"disconnect_latched": disconnect_latched, "previous_inputs": inputs}


func restore(d: Dictionary) -> void:
	valve_open = bool(d["valve_open"])
	reentry_mode = bool(d["reentry_mode"])
	disconnect_latched = bool(d["disconnect_latched"])
	var inputs: Dictionary = d.get("previous_inputs", {})
	for channel in INPUT_CHANNELS:
		_prev[channel] = bool(inputs.get(channel, Bus.get_value(channel, false)))
	# Publish routing before the electrical owner's restore-time solve.
	publish_state()
