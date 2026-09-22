## Panel EVENT TIMER: counts up or down from a preset in mission seconds.
## Reads:  ctl.timer.start (bool, momentary), ctl.timer.stop (bool),
##         ctl.timer.reset (bool), ctl.timer.count_down (0/1),
##         ctl.timer.set_min / ctl.timer.set_sec10 (thumbwheel positions:
##         minutes 0-9, tens of seconds 0-5), or ctl.timer.preset_s (float,
##         headless override when present)
##         elec.feed.event_timer.powered
## Writes: time.event_timer_s, time.event_timer_running
##
## SEDR 300 Vol. I IV 4-43: EVENT TIMER breaker CB8-14 supplies main-bus
## power to the timer and K3-11 contact B. SimRuntime delivers actual liftoff
## events; historical event publication during restore cannot restart it.
## The existing panel buttons/thumbwheels remain
## structural proxies rather than a facsimile of the physical timer.
## Power-loss behavior is a bounded model assumption: stop drive, retain the
## setting, and require a fresh powered START. No backup drive or automatic
## reset is assumed. Ignored unpowered button edges are still consumed.
extends Node

const POWER_CHANNEL := "elec.feed.event_timer.powered"

var seconds: float = 0.0
var running: bool = false
var liftoff_count_up: bool = false
var _prev := {"start": false, "stop": false, "reset": false}


func _ready() -> void:
	SimClock.add_ticker(tick, SimClock.Stage.DEPENDENT)


func _exit_tree() -> void:
	SimClock.remove_ticker(tick)


func _edge(name: String) -> bool:
	var now := bool(Bus.get_value("ctl.timer." + name, false))
	var rose: bool = now and not _prev[name]
	_prev[name] = now
	return rose


## Called only for a newly fired mission event, after the electrical solve.
## The idealized liftoff contact is sampled once; delayed-power relay pickup
## is not inferred from the persistent mission-history flag.
func on_liftoff() -> void:
	if not bool(Bus.get_value(POWER_CHANNEL, false)):
		return
	seconds = 0.0
	running = true
	liftoff_count_up = true
	publish_state()


func tick(dt: float) -> void:
	# Sample all three even while unpowered, so a held command cannot fire
	# later just because its supply returns.
	var reset_pressed := _edge("reset")
	var start_pressed := _edge("start")
	var stop_pressed := _edge("stop")
	if not bool(Bus.get_value(POWER_CHANNEL, false)):
		running = false
		publish_state()
		return
	if reset_pressed:
		liftoff_count_up = false
		seconds = preset_s() if int(Bus.get_value("ctl.timer.count_down", 0)) == 1 else 0.0
		running = false
	if start_pressed:
		liftoff_count_up = false
		running = true
	if stop_pressed:
		running = false
	if running:
		if not liftoff_count_up and int(Bus.get_value("ctl.timer.count_down", 0)) == 1:
			seconds = maxf(seconds - dt, 0.0)
			if seconds == 0.0:
				running = false
		else:
			seconds += dt
	publish_state()


## Restore publication must not advance the drive or sample input edges.
func publish_state() -> void:
	Bus.set_value("time.event_timer_s", seconds)
	Bus.set_value("time.event_timer_running", running and bool(Bus.get_value(POWER_CHANNEL, false)))


## Count-down preset: the thumbwheels, unless a headless test set the
## preset channel directly.
static func preset_s() -> float:
	var direct = Bus.get_value("ctl.timer.preset_s", null)
	if direct != null:
		return float(direct)
	return 60.0 * int(Bus.get_value("ctl.timer.set_min", 0)) + 10.0 * int(Bus.get_value("ctl.timer.set_sec10", 0))


func snapshot() -> Dictionary:
	return {"seconds": seconds, "running": running, "previous_inputs": _prev.duplicate(), "liftoff_count_up": liftoff_count_up}


func restore(d: Dictionary) -> void:
	seconds = float(d["seconds"])
	running = bool(d["running"])
	liftoff_count_up = bool(d.get("liftoff_count_up", false))
	# Optional input history preserves an edge captured before its next tick.
	# Older checkpoints contain only seconds/running; synchronize their held
	# commands so restoring them cannot invent a second button press.
	var saved_inputs: Dictionary = d.get("previous_inputs", {})
	for name in _prev:
		_prev[name] = bool(saved_inputs.get(name, Bus.get_value("ctl.timer." + name, false)))
