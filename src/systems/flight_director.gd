## Flight director needles on both FDAIs (SEDR 300 Vol. I Fig. 3-5 sheet 3:
## each wing carries a REF RDR / PLAT / CMP and a MODE RATE / MIX / ATT
## switch beside its FDAI). S/C 4 has no separate rate instrument; the crew
## read rates and attitude errors on these needles.
##
## RATE shows body rates. ATT shows attitude error to the selected reference.
## MIX shows roll rate with pitch and yaw attitude error: the SEDR says the
## sequencer "switches the FDI roll channel to the mix mode for re-entry",
## but the Section VIII guidance supplement that would define MIX is not in
## the manual, so that split is [estimated]. PLAT error is to
## guid.platform.target, which is the retro attitude in BEF or once IND
## RETRO ATT applies retro bias, so the needles null at retro attitude as the SEDR
## describes. S/C 4 carried no rendezvous radar and the computer's steering
## outputs are not modelled, so RDR and CMP give no attitude signal.
## Needle full-scale values are [estimated]. The command pilot's ATT IND
## switch (left switch/CB panel, SEDR 300 sheet 4) powers the indicators
## in either ON position; W/O FDI leaves the command needles centred. The
## pilot's matching right-panel switch does the same for the pilot's needles;
## the pilot's ball stays on the shared indicator supply.
##
## Reads:  ctl.fdi.{cmd,plt}.ref, ctl.fdi.{cmd,plt}.mode, guid.rate.*,
##         guid.att.lvlh, guid.platform.target, elec.load.att_ind.powered,
##         ctl.att_ind.{cmd,plt}
## Writes: guid.fdi.{cmd,plt}.{roll,pitch,yaw} (-1..1, + is right/up),
##         guid.fdi.{cmd,plt}.valid
extends Node

enum Ref { RDR, PLAT, CMP }
enum Mode { RATE, MIX, ATT }
## ctl.att_ind.cmd values.
enum AttInd { OFF, WITH_FDI, WITHOUT_FDI }

const SIDES := ["cmd", "plt"]
const AXES := ["roll", "pitch", "yaw"]
## Needle full scale [estimated]: body rate, deg/s, and attitude error, deg.
const RATE_FULL_SCALE_DEG_S := 10.0
const ATT_FULL_SCALE_DEG := 10.0


func _ready() -> void:
	SimClock.add_ticker(tick, SimClock.Stage.DEPENDENT)
	tick(0.0)


func _exit_tree() -> void:
	SimClock.remove_ticker(tick)


## Everything is derived from switches, rates and attitude; nothing to keep.
func snapshot() -> Dictionary:
	return {}


func restore(_d: Dictionary) -> void:
	pass


func publish_state() -> void:
	tick(0.0)


func tick(_dt: float) -> void:
	var powered := bool(Bus.get_value("elec.load.att_ind.powered", false))
	var rates := Vector3(
		float(Bus.get_value("guid.rate.roll", 0.0)),
		float(Bus.get_value("guid.rate.pitch", 0.0)),
		float(Bus.get_value("guid.rate.yaw", 0.0)))
	var platform_error = platform_error_deg()
	for side in SIDES:
		var ref := int(Bus.get_value("ctl.fdi.%s.ref" % side, Ref.PLAT))
		var mode := int(Bus.get_value("ctl.fdi.%s.mode" % side, Mode.RATE))
		var error := Vector3.ZERO
		if ref == Ref.PLAT and platform_error is Vector3:
			error = platform_error
		var on: bool = powered and int(Bus.get_value("ctl.att_ind." + side, AttInd.WITH_FDI)) == AttInd.WITH_FDI
		var needles := needles_for(mode, rates, error) if on else Vector3.ZERO
		Bus.set_value("guid.fdi.%s.valid" % side, on)
		for i in 3:
			Bus.set_value("guid.fdi.%s.%s" % [side, AXES[i]], needles[i])


## Needle deflections (roll, pitch, yaw) for [param mode], each -1..1.
static func needles_for(mode: int, rates_deg_s: Vector3, error_deg: Vector3) -> Vector3:
	var rate := rates_deg_s / RATE_FULL_SCALE_DEG_S
	var att := error_deg / ATT_FULL_SCALE_DEG
	var n := rate
	if mode == Mode.ATT:
		n = att
	elif mode == Mode.MIX:
		n = Vector3(rate.x, att.y, att.z)
	return n.clamp(-Vector3.ONE, Vector3.ONE)


## Body-axis attitude error to the platform target (roll, pitch, yaw), in
## degrees, the same rotation ACE's PLATFORM mode steers on; null without a
## platform reference.
static func platform_error_deg() -> Variant:
	var cur = Bus.get_value("guid.att.lvlh", null)
	var tgt = Bus.get_value("guid.platform.target", null)
	if not (cur is Quaternion and tgt is Quaternion):
		return null
	var err: Quaternion = ((cur as Quaternion).inverse() * (tgt as Quaternion)).normalized()
	if err.w < 0.0:
		err = -err
	var ang := rad_to_deg(err.get_angle())
	if ang < 1e-6:
		return Vector3.ZERO
	return err.get_axis() * ang
