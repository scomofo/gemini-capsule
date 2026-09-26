## SC-4 Fig. 4-5 / 6-8 routing and relay behavior through installed controls.
## Nominal oxygen demand is not a claim of delivered flow or bottle depletion.
extends GutTest

const AUDIO := preload("res://src/presentation/audio_director.gd")

var rt: SimRuntime
var oxygen: Node
var recock: Node3D
var hi_rate: Node3D


func before_each() -> void:
	Bus.reset()
	SimClock.reset()
	rt = SimRuntime.build(self)
	autofree(rt.cabin)
	autofree(rt.dynamics)
	autofree(rt.sequencer)
	for system in rt.systems.values():
		autofree(system)
	rt.sequencer.start("orbit_coast")
	oxygen = rt.systems["environmental_control"]
	recock = rt.controls["O2Recock"]
	hi_rate = rt.controls["O2HiRate"]


func _main(on: bool = true) -> void:
	rt.controls["MainBatt1"].position_index = 2 if on else 1
	SimClock.advance(0.02)


func _common_control(on: bool = true) -> void:
	# The third squib battery supplies only Common Control, independently of MAIN.
	rt.controls["SquibBatt3"].position_index = 1 if on else 0
	SimClock.advance(0.02)


func _press_high_rate() -> void:
	hi_rate.press()
	SimClock.advance(0.02)
	hi_rate.release()
	SimClock.advance(0.02)


func _tr5() -> void:
	SimClock.get_seconds = float(rt.mission.data["retrofire_get_s"]) - 300.0
	SimClock.advance(0.02)


## Suit fan 1 plus the cabin fan: K7-7 removes power from the cabin fan
## power supply and both suit fan power supplies (fan 2 is off at NO. 1).
func _fan_amps() -> float:
	var amps := 0.0
	var found := 0
	for load_row in rt.systems["electrical"].config["loads"]:
		if load_row["id"] in ["suit_fan", "cabin_fan"]:
			amps += float(load_row["amps"])
			found += 1
	return amps if found == 2 else -1.0


func _lamp() -> StandardMaterial3D:
	return hi_rate.get_node("Cap/Mesh").material_override


func _checkpoint() -> Dictionary:
	return SimRuntime.from_json(SimRuntime.to_json(rt.snapshot()))


func _bus_state() -> Dictionary:
	var state := {}
	for channel in Bus.channels():
		if not channel.begins_with("checkpoint."):
			state[channel] = Bus.get_value(channel)
	return state


func test_installed_hi_rate_uses_common_control_and_consumes_unpowered_press() -> void:
	assert_eq(hi_rate.channel, "ctl.seq.o2_hi_rate")
	assert_eq(recock.channel, "ctl.ecs.o2_recock")
	assert_eq(recock.get_parent(), rt.cabin.panel_node("OverheadPanel"))
	_main()
	assert_true(Bus.get_value("elec.bus.main.powered"))
	assert_false(Bus.get_value("elec.bus.common_control.powered"))
	hi_rate.press()
	SimClock.advance(0.02)
	assert_false(Bus.get_value("ecs.o2.high_rate_open"), "MAIN cannot energize the HI RATE solenoid")
	_main(false)
	_common_control()
	assert_false(Bus.get_value("elec.bus.main.powered"))
	assert_true(Bus.get_value("elec.bus.common_control.powered"))
	assert_false(Bus.get_value("ecs.o2.high_rate_open"), "restored command power cannot replay a held rejected press")
	hi_rate.release()
	SimClock.advance(0.02)
	_press_high_rate()
	assert_true(Bus.get_value("ecs.o2.high_rate_open"), "fresh CC-powered press opens without MAIN")
	assert_false(Bus.get_value("ecs.suit.recirculation_open"))
	assert_true(Bus.get_value("seq.o2_hi_rate_selected"))
	assert_almost_eq(float(Bus.get_value("ecs.o2.high_rate_demand_kg_s")), 0.16 * 0.45359237 / 60.0, 1e-12,
		"two-crew nominal demand, not delivered oxygen")
	assert_eq(_lamp().emission_energy_multiplier, 0.0, "unpowered MAIN lens remains dark")
	_common_control(false)
	assert_true(Bus.get_value("ecs.o2.high_rate_open"), "mechanical valve retains its setting without power")


func test_early_high_rate_removes_real_fan_load_and_audio_without_opening_its_breaker() -> void:
	_main()
	_common_control()
	var audio: Node = add_child_autofree(AUDIO.new())
	audio.set_process(false)
	audio._process(0.0)
	var main_amps := float(Bus.get_value("elec.bus.main.amps"))
	assert_true(Bus.get_value("elec.load.suit_fan.powered"))
	assert_gt(float(Bus.get_value("audio.fan_gain")), 0.0)
	assert_gt(_fan_amps(), 0.0)
	hi_rate.press()
	SimClock.advance(0.02)
	audio._process(0.0)
	assert_false(Bus.get_value("elec.load.suit_fan.powered"), "accepted early selection disconnects fan within the fixed step")
	assert_false(Bus.get_value("elec.load.cabin_fan.powered"), "and the cabin fan")
	assert_almost_eq(main_amps - float(Bus.get_value("elec.bus.main.amps")), _fan_amps(), 1e-9)
	assert_eq(float(Bus.get_value("audio.fan_gain")), 0.0)
	assert_true(rt.controls["CbSuitFan"].closed, "equipment relay leaves the real SUIT FAN 1 lever ON")
	assert_true(Bus.get_value("ctl.elec.cb.suit_fan"))
	assert_false(Bus.get_value("ecs.o2.disconnect_latched"), "early equipment-disconnect relay is non-latching")
	assert_eq(Bus.get_value("seq.ind.o2_hi_rate"), 0, "early selection does not invent a green indication")
	hi_rate.release()
	_common_control(false)
	audio._process(0.0)
	assert_true(Bus.get_value("ecs.o2.high_rate_open"))
	assert_true(Bus.get_value("elec.load.suit_fan.powered"), "loss of CC releases the early fan relay")
	assert_almost_eq(float(Bus.get_value("elec.bus.main.amps")), main_amps, 1e-9)
	assert_gt(float(Bus.get_value("audio.fan_gain")), 0.0)
	_common_control()
	assert_false(Bus.get_value("elec.load.suit_fan.powered"), "CC restoration operates the still-open valve's early relay")


func test_tr5_transfers_an_already_open_valve_to_latched_disconnect_without_another_press() -> void:
	_main()
	_common_control()
	_press_high_rate()
	assert_false(Bus.get_value("ecs.o2.reentry_mode"))
	assert_false(Bus.get_value("ecs.o2.disconnect_latched"))
	assert_false(hi_rate.value)
	_tr5()
	assert_true(Bus.get_value("ecs.o2.reentry_mode"))
	assert_true(Bus.get_value("ecs.o2.disconnect_latched"))
	assert_false(Bus.get_value("elec.load.suit_fan.powered"))
	assert_eq(Bus.get_value("seq.ind.o2_hi_rate"), 2)
	assert_eq(_lamp().emission, hi_rate.green_colour)
	_common_control(false)
	assert_true(Bus.get_value("ecs.o2.disconnect_latched"), "post-TR5 relay retains its mechanical latch")
	assert_false(Bus.get_value("elec.load.suit_fan.powered"))
	assert_eq(Bus.get_value("seq.ind.o2_hi_rate"), 2)
	assert_gt(_lamp().emission_energy_multiplier, 0.0, "MAIN still illuminates the retained green")


func test_tr5_mode_requires_command_power_and_late_power_transfers_the_open_valve() -> void:
	_main()
	_common_control()
	_press_high_rate()
	_common_control(false)
	_tr5()
	assert_false(Bus.get_value("ecs.o2.reentry_mode"), "TR contact cannot energize the mode relay without CC")
	assert_false(Bus.get_value("ecs.o2.disconnect_latched"))
	assert_true(Bus.get_value("elec.load.suit_fan.powered"))
	assert_eq(Bus.get_value("seq.ind.o2_hi_rate"), 0, "unpowered CB8-16 feed cannot energize the TR5 cue relay")
	_common_control()
	assert_true(Bus.get_value("ecs.o2.reentry_mode"))
	assert_true(Bus.get_value("ecs.o2.disconnect_latched"))
	assert_false(Bus.get_value("elec.load.suit_fan.powered"))
	assert_eq(Bus.get_value("seq.ind.o2_hi_rate"), 2)


func test_unpowered_recock_closes_valve_but_held_powered_contact_resets_latched_fan_and_green() -> void:
	_main()
	_common_control()
	_tr5()
	_press_high_rate()
	_common_control(false)
	recock.pull()
	SimClock.advance(0.02)
	assert_true(recock.pressed)
	assert_true(Bus.get_value("ctl.ecs.o2_recock"))
	assert_false(Bus.get_value("ecs.o2.high_rate_open"), "cable closes the valve without electrical power")
	assert_true(Bus.get_value("ecs.suit.recirculation_open"))
	assert_eq(float(Bus.get_value("ecs.o2.high_rate_demand_kg_s")), 0.0)
	assert_true(Bus.get_value("ecs.o2.disconnect_latched"), "unpowered reset cannot release electrical latches")
	assert_false(Bus.get_value("elec.load.suit_fan.powered"))
	assert_eq(Bus.get_value("seq.ind.o2_hi_rate"), 2, "green is relay state, not a valve-position sensor")
	_main(false)
	assert_eq(_lamp().emission_energy_multiplier, 0.0)
	assert_true(Bus.get_value("ecs.o2.disconnect_latched"))
	_main()
	assert_gt(_lamp().emission_energy_multiplier, 0.0)
	_common_control()
	assert_false(Bus.get_value("ecs.o2.disconnect_latched"), "CC restoration sees the still-held reset contact")
	assert_false(Bus.get_value("ecs.o2.high_rate_open"))
	assert_true(Bus.get_value("elec.load.suit_fan.powered"))
	assert_eq(Bus.get_value("seq.ind.o2_hi_rate"), 1)
	assert_true(Bus.get_value("ecs.o2.reentry_mode"), "RECOCK does not undo the TR5 mode latch")
	assert_true(rt.controls["CbSuitFan"].closed)
	# Reset held wins over a simultaneous powered HI RATE command.
	hi_rate.press()
	SimClock.advance(0.02)
	assert_false(Bus.get_value("ecs.o2.high_rate_open"))
	recock.release()
	SimClock.advance(0.02)
	assert_false(Bus.get_value("ecs.o2.high_rate_open"), "releasing RECOCK cannot replay the blocked press")
	hi_rate.release()
	SimClock.advance(0.02)
	_press_high_rate()
	assert_true(Bus.get_value("ecs.o2.high_rate_open"))
	assert_false(Bus.get_value("elec.load.suit_fan.powered"))


func test_checkpoint_retains_pending_button_and_mechanical_pull_with_matching_handle_state() -> void:
	_main()
	_common_control()
	var hi_activations := {"count": 0}
	var pull_activations := {"count": 0}
	hi_rate.activated.connect(func(): hi_activations["count"] += 1)
	recock.activated.connect(func(): pull_activations["count"] += 1)
	hi_rate.press()
	var cap_down: float = hi_rate.get_node("Cap").position.z
	var pending_hi := _checkpoint()
	hi_rate.release()
	assert_true(rt.restore(pending_hi), rt.last_checkpoint_error)
	assert_true(hi_rate.pressed)
	assert_true(hi_rate.value)
	assert_true(Bus.get_value("ctl.seq.o2_hi_rate"))
	assert_eq(hi_rate.get_node("Cap").position.z, cap_down)
	assert_eq(hi_activations["count"], 1, "restore synchronizes the cap without another activation")
	assert_false(Bus.get_value("ecs.o2.high_rate_open"), "restore publication must not consume a pending command")
	SimClock.advance(0.02)
	assert_true(Bus.get_value("ecs.o2.high_rate_open"))
	hi_rate.release()
	SimClock.advance(0.02)
	recock.pull()
	var grip_pulled: float = recock.get_node("Grip").position.z
	var touch_pulled: float = recock.get_node("Touch").position.z
	var pending_pull := _checkpoint()
	recock.release()
	assert_true(rt.restore(pending_pull), rt.last_checkpoint_error)
	assert_true(recock.pressed)
	assert_true(recock.value)
	assert_true(Bus.get_value("ctl.ecs.o2_recock"))
	assert_eq(recock.get_node("Grip").position.z, grip_pulled)
	assert_eq(recock.get_node("Touch").position.z, touch_pulled)
	assert_eq(pull_activations["count"], 1)
	assert_true(Bus.get_value("ecs.o2.high_rate_open"), "mechanical edge waits for its real simulation step")
	SimClock.advance(0.02)
	assert_false(Bus.get_value("ecs.o2.high_rate_open"))
	assert_true(Bus.get_value("elec.load.suit_fan.powered"))
	recock.release()
	assert_false(recock.value)
	assert_false(recock.pressed)
	assert_false(Bus.get_value("ctl.ecs.o2_recock"))
	assert_lt(recock.get_node("Grip").position.z, grip_pulled)
	# Headless checkpoints retain command channels without rendered controls.
	# Their bus-only contact must still synchronize an already-installed grip.
	for saved_contact in [false, true]:
		for sparse_row in [false, true]:
			var sparse := _checkpoint()
			if sparse_row:
				sparse["controls"]["O2Recock"] = {}
			else:
				sparse["controls"].erase("O2Recock")
			sparse["bus"][recock.channel] = saved_contact
			recock.value = not saved_contact
			assert_true(rt.restore(sparse), rt.last_checkpoint_error)
			assert_eq(recock.value, saved_contact, "sparse save restores the contact, not the old live grip state")
			assert_eq(recock.pressed, saved_contact)
			assert_eq(Bus.get_value(recock.channel), saved_contact)
			assert_almost_eq(recock.get_node("Grip").position.z, grip_pulled if saved_contact else grip_pulled - recock.pull_travel, 1e-7)
			assert_eq(pull_activations["count"], 1, "sparse restore also emits no activation")
			recock.release()
			assert_false(Bus.get_value(recock.channel), "released restored contact cannot remain stuck high")


func test_checkpoint_retains_consumed_unpowered_selection_and_held_reset_across_power_return() -> void:
	_main()
	hi_rate.press()
	SimClock.advance(0.02)
	var rejected := _checkpoint()
	hi_rate.release()
	assert_true(rt.restore(rejected), rt.last_checkpoint_error)
	_common_control()
	assert_false(Bus.get_value("ecs.o2.high_rate_open"), "loading does not rearm a consumed unpowered selection")
	hi_rate.release()
	SimClock.advance(0.02)
	_tr5()
	_press_high_rate()
	_common_control(false)
	recock.pull()
	SimClock.advance(0.02)
	var held_reset := _checkpoint()
	recock.release()
	_common_control()
	assert_true(rt.restore(held_reset), rt.last_checkpoint_error)
	assert_true(recock.pressed)
	assert_false(Bus.get_value("elec.bus.common_control.powered"))
	assert_false(Bus.get_value("ecs.o2.high_rate_open"))
	assert_true(Bus.get_value("ecs.o2.disconnect_latched"))
	assert_false(Bus.get_value("elec.load.suit_fan.powered"))
	_common_control()
	assert_false(Bus.get_value("ecs.o2.disconnect_latched"), "held reset remains effective when CC returns after load")
	assert_true(Bus.get_value("elec.load.suit_fan.powered"))
	recock.release()
	assert_false(Bus.get_value("ctl.ecs.o2_recock"))


func test_checkpoint_immediately_republishes_early_relay_fan_load_without_advancing_charge_or_time() -> void:
	_main()
	_common_control()
	var normal_amps := float(Bus.get_value("elec.bus.main.amps"))
	_press_high_rate()
	var open_powered := _checkpoint()
	recock.pull()
	SimClock.advance(0.02)
	recock.release()
	assert_true(Bus.get_value("elec.load.suit_fan.powered"))
	assert_true(rt.restore(open_powered), rt.last_checkpoint_error)
	assert_true(Bus.get_value("elec.bus.common_control.powered"))
	assert_true(Bus.get_value("ecs.equipment_disconnect"))
	assert_false(Bus.get_value("elec.load.suit_fan.powered"), "restored fan truth is correct before another tick")
	assert_almost_eq(float(Bus.get_value("elec.bus.main.amps")), normal_amps - _fan_amps(), 1e-9)
	assert_eq(rt.systems["electrical"].snapshot(), open_powered["systems"]["electrical"], "relay refresh consumes no extra battery charge")
	assert_eq(SimClock.get_seconds, float(open_powered["clock"]["get_s"]))
	_common_control(false)
	var open_unpowered := _checkpoint()
	_common_control()
	assert_false(Bus.get_value("elec.load.suit_fan.powered"))
	assert_true(rt.restore(open_unpowered), rt.last_checkpoint_error)
	assert_true(Bus.get_value("ecs.o2.high_rate_open"))
	assert_false(Bus.get_value("ecs.equipment_disconnect"))
	assert_true(Bus.get_value("elec.load.suit_fan.powered"))
	assert_almost_eq(float(Bus.get_value("elec.bus.main.amps")), normal_amps, 1e-9)
	assert_eq(rt.systems["electrical"].snapshot(), open_unpowered["systems"]["electrical"])
	assert_eq(SimClock.get_seconds, float(open_unpowered["clock"]["get_s"]))


func test_inhibit_refresh_changes_fan_load_without_double_charging_the_powered_sources() -> void:
	_main()
	_common_control()
	for _cycle in 3:
		for control in [hi_rate, recock]:
			var before: Dictionary = rt.systems["electrical"].snapshot()["charge_ah"]
			var amps := {}
			for id in before:
				amps[id] = float(Bus.get_value("elec.source.%s.amps" % id, 0.0))
			var before_get := SimClock.get_seconds
			if control == hi_rate:
				control.press()
			else:
				control.pull()
			SimClock.advance(0.02)
			var after: Dictionary = rt.systems["electrical"].snapshot()["charge_ah"]
			for id in before:
				assert_almost_eq(float(after[id]), float(before[id]) - float(amps[id]) * 0.02 / 3600.0, 1e-8,
					"relay's zero-time electrical refresh does not integrate %s twice" % id)
			assert_almost_eq(SimClock.get_seconds, before_get + 0.02, 1e-9)
			assert_eq(Bus.get_value("elec.load.suit_fan.powered"), control == recock)
			control.release()
			SimClock.advance(0.02)


func test_malformed_ecs_checkpoint_fails_before_any_live_state_or_bus_mutation() -> void:
	_main()
	_common_control()
	_press_high_rate()
	var before := rt.snapshot()
	var bus_before := _bus_state()
	var epoch_before := Bus.command_epoch
	var invalid_states := [
		{},
		{"valve_open": 1, "reentry_mode": false, "disconnect_latched": false},
		{"valve_open": false, "reentry_mode": "false", "disconnect_latched": false},
		{"valve_open": false, "reentry_mode": false, "disconnect_latched": null},
	]
	for history in [[], true, {"ctl.seq.o2_hi_rate": 1}, {"ctl.ecs.o2_recock": "true"}, {"ctl.unrelated": true}]:
		var state: Dictionary = before["systems"]["environmental_control"].duplicate(true)
		state["previous_inputs"] = history
		invalid_states.append(state)
	for invalid in invalid_states:
		var checkpoint := before.duplicate(true)
		checkpoint["systems"]["environmental_control"] = invalid
		assert_false(rt.restore(checkpoint))
		assert_string_contains(rt.last_checkpoint_error, "environmental_control")
		assert_eq(rt.snapshot(), before, "validation cannot partly restore owners or physical controls")
		assert_eq(_bus_state(), bus_before, "validation cannot publish partial ECS or electrical state")
		assert_eq(Bus.command_epoch, epoch_before)
