## Idealized Z70 interface continuity, derived from the mission's permanent
## separation events rather than current switch positions or lamp power.
## FAM IV 4-18/4-55: SEP OAMS LINES fires the hot-wire pyro switches;
## SEP ELECT cuts the remaining wiring; SEP ADAPT removes the equipment.
## Individual wire bundles, residual line volumes and pyro failures are not
## modeled. OAMS uses one aggregate command/supply interface in this model.
extends RefCounted

const EVENTS := ["sep_oams_line", "sep_elec", "sep_equip"]


static func connected() -> bool:
	for event in EVENTS:
		if bool(Bus.get_value("mission.event." + event, false)):
			return false
	return true


static func upper_wires_intact() -> bool:
	# Opening the hot-wire pyro switches is not the later upper-wire cut.
	return not bool(Bus.get_value("mission.event.sep_elec", false)) \
		and not bool(Bus.get_value("mission.event.sep_equip", false))
