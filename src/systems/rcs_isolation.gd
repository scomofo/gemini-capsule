## RCS pressure/fuel/oxidizer isolation squibs, FAM IV 4-15..16 / 4-54.
## SequenceControl owns the permanent accepted activation latch. Ring
## selectors route commands after activation; they do not open these pyros.
## Missing state is unactivated, including standalone dynamics fixtures.
extends RefCounted


static func activated() -> bool:
	return bool(Bus.get_value("seq.rcs_activated", false))
