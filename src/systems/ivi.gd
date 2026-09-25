## Incremental Velocity Indicator (SEDR 300 Vol. I Fig. 3-5 sheet 3, command
## pilot's panel): three counters of velocity still to gain along the body
## axes, FWD/AFT (X), L/R (Y) and DN/UP (Z), in ft/s, each with a pair of
## direction lamps and a spring-return rocker for manual insertion.
##
## The counters count down as thrust changes the velocity along each axis.
## A new orbit-adjust solution from the computer loads the tangential burn at
## perigee into FWD/AFT (in the SEF orbit attitude the nose points along the
## velocity); the burn at apogee is recomputed after the first burn and loads
## the same way. How the flown computer resolved a solution into IVI axes is
## in the missing Section VIII supplement, so that loading is [estimated], as
## is the rocker slew rate.
##
## No checkpoint state: a restore shows blank counters until the next load.
##
## Reads:  dyn.thrust_accel_body (m/s^2, body), guid.comp.output_valid,
##         guid.comp.sample_get_s, guid.comp.dv_perigee_mps,
##         ctl.ivi.{fwd,right,down} (-1/0/+1 rockers), elec.bus.main.volts
## Writes: guid.ivi.{fwd,right,down}_fps (signed: + is FWD / R / DN to gain),
##         guid.ivi.powered
extends Node

const FPS_PER_MPS := 3.280839895
const AXES := ["fwd", "right", "down"]
## Manual insertion slew while a rocker is held, ft/s per second [estimated].
const ROCKER_SLEW_FPS := 10.0
## Three-digit counters.
const COUNTER_LIMIT_FPS := 999.0
const MIN_POWER_VOLTS := 20.0

var counters_fps := Vector3.ZERO
var _loaded_sample_get: Variant = null


func _ready() -> void:
	SimClock.add_ticker(tick, SimClock.Stage.DEPENDENT)
	publish_state()


func _exit_tree() -> void:
	SimClock.remove_ticker(tick)


func publish_state() -> void:
	var powered := float(Bus.get_value("elec.bus.main.volts", 0.0)) >= MIN_POWER_VOLTS
	Bus.set_value("guid.ivi.powered", powered)
	for i in 3:
		Bus.set_value("guid.ivi.%s_fps" % AXES[i], counters_fps[i])


func tick(dt: float) -> void:
	var sample_get = Bus.get_value("guid.comp.sample_get_s", null)
	if bool(Bus.get_value("guid.comp.output_valid", false)) and sample_get != null and sample_get != _loaded_sample_get:
		_loaded_sample_get = sample_get
		counters_fps = Vector3(float(Bus.get_value("guid.comp.dv_perigee_mps", 0.0)) * FPS_PER_MPS, 0.0, 0.0)
	var accel = Bus.get_value("dyn.thrust_accel_body", Vector3.ZERO)
	if accel is Vector3:
		counters_fps -= (accel as Vector3) * dt * FPS_PER_MPS
	for i in 3:
		counters_fps[i] += float(Bus.get_value("ctl.ivi." + AXES[i], 0)) * ROCKER_SLEW_FPS * dt
	counters_fps = counters_fps.clamp(-Vector3.ONE * COUNTER_LIMIT_FPS, Vector3.ONE * COUNTER_LIMIT_FPS)
	publish_state()
