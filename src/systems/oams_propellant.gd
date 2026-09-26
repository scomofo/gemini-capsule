## OAMS propellant availability to the ACE and the translation jets: the
## pedestal PROPELLANT OAMS switch ON, armed by the overhead OAMS CNTL PROP
## breaker (SEDR 300 Fig. 3-5 sheet 4). With the breaker open the switch has
## no effect and OAMS propellant is off. The breaker-arms-switch reading is
## inferred from the legend only: SEDR 300 Section VIII, which would describe
## the OAMS control circuits, is not available (owner decision 2026-09-26).
## Unpublished channels (headless systems) read ON and closed.
extends RefCounted


static func on() -> bool:
	return bool(Bus.get_value("ctl.elec.cb.oams_cntl_prop", true)) \
		and int(Bus.get_value("ctl.prop.oams", 1)) == 1
