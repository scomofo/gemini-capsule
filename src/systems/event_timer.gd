## Panel EVENT TIMER: counts up or down from a preset in mission seconds.
## Reads:  ctl.timer.start (bool, momentary), ctl.timer.stop (bool),
##         ctl.timer.reset (bool), ctl.timer.count_down (0/1),
##         ctl.timer.set_min / ctl.timer.set_sec10 (thumbwheel positions:
##         minutes 0-9, tens of seconds 0-5), or ctl.timer.preset_s (float,
##         headless override when present)
## Writes: time.event_timer_s, time.event_timer_running
extends Node

var seconds: float = 0.0
var running: bool = false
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


func tick(dt: float) -> void:
	if _edge("reset"):
		seconds = preset_s() if int(Bus.get_value("ctl.timer.count_down", 0)) == 1 else 0.0
		running = false
	if _edge("start"):
		running = true
	if _edge("stop"):
		running = false
	if running:
		if int(Bus.get_value("ctl.timer.count_down", 0)) == 1:
			seconds = maxf(seconds - dt, 0.0)
			if seconds == 0.0:
				running = false
		else:
			seconds += dt
	Bus.set_value("time.event_timer_s", seconds)
	Bus.set_value("time.event_timer_running", running)


## Count-down preset: the thumbwheels, unless a headless test set the
## preset channel directly.
static func preset_s() -> float:
	var direct = Bus.get_value("ctl.timer.preset_s", null)
	if direct != null:
		return float(direct)
	return 60.0 * int(Bus.get_value("ctl.timer.set_min", 0)) + 10.0 * int(Bus.get_value("ctl.timer.set_sec10", 0))


func snapshot() -> Dictionary:
	return {"seconds": seconds, "running": running}


func restore(d: Dictionary) -> void:
	seconds = float(d["seconds"])
	running = bool(d["running"])
