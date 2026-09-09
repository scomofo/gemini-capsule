## Master simulation clock.
##
## Drives all systems at a fixed rate independent of render frame rate and
## keeps Ground Elapsed Time (GET). Systems register with add_ticker() and
## receive tick(dt) calls; dt is always the fixed step in simulation seconds.
## Time acceleration runs more fixed steps per frame rather than enlarging dt,
## so system behaviour is identical at every rate.
extends Node

signal ticked(dt: float)
signal rate_changed(rate: float)
signal paused_changed(paused: bool)

## Fixed simulation step in seconds (50 Hz).
const FIXED_DT: float = 0.02
## Allowed time-acceleration rates.
const RATES: Array[float] = [1.0, 10.0, 100.0, 1000.0]
## Above this rate interactive controls are locked (VR_INTERACTION.md,
## MISSION_PROCEDURE_TESTING.md §11); mission automation still runs.
const INTERACTIVE_MAX_RATE: float = 10.0
## Cap on steps per render frame to avoid a spiral of death.
const MAX_STEPS_PER_FRAME: int = 2000

## Ground Elapsed Time, seconds since liftoff (negative on the pad).
var get_seconds: float = 0.0
## Julian Date (UTC) of liftoff; GET 0. Default is Gemini IV liftoff,
## 1965-06-03 15:15:59 UTC.
var liftoff_jd: float = 2438915.136099537
var rate: float = 1.0:
	set(value):
		rate = value
		rate_changed.emit(rate)
		Bus.set_value("sys.controls_locked", rate > INTERACTIVE_MAX_RATE)


func controls_locked() -> bool:
	return rate > INTERACTIVE_MAX_RATE
var paused: bool = false:
	set(value):
		paused = value
		paused_changed.emit(paused)

## When true the engine frame loop does not advance the clock; only
## advance() and frame() do. Tests set this so wall time never leaks in.
var manual: bool = false

## Deterministic tick stages (ARCHITECTURE.md §7.1). Tickers run stage by
## stage regardless of scene-tree or registration order: mission events,
## then power and guidance references, then command systems, then
## dynamics integration, then systems that depend on the resulting truth.
enum Stage { INPUT, MISSION, POWER_GUIDANCE, SYSTEMS, DYNAMICS, DEPENDENT }

var _accumulator: float = 0.0
var _tickers: Array = [[], [], [], [], [], []]   # one Array[Callable] per stage
var _rate_index: int = 0


func _process(delta: float) -> void:
	if manual:
		return
	frame(delta)


## One render frame of wall time: advance rate * delta, bounded by the step cap.
func frame(delta: float) -> void:
	if paused:
		return
	advance(delta * rate, MAX_STEPS_PER_FRAME)


## Advance simulation time by [param sim_seconds], running fixed steps.
## Public so tests and the mission scripter can step deterministically; the
## render path passes [param max_steps] to bound a frame, programmatic
## advances run every step.
func advance(sim_seconds: float, max_steps: int = -1) -> void:
	_accumulator += sim_seconds
	var steps := 0
	# Small epsilon so that e.g. advance(1.0) yields exactly 50 steps despite
	# float rounding in the repeated subtraction.
	while _accumulator >= FIXED_DT - 1e-9 and (max_steps < 0 or steps < max_steps):
		_step()
		_accumulator -= FIXED_DT
		steps += 1
	if max_steps >= 0 and steps >= max_steps and _accumulator >= FIXED_DT:
		push_warning("SimClock: dropped %.2f s of simulation time" % _accumulator)
		_accumulator = 0.0


func _step() -> void:
	get_seconds += FIXED_DT
	for stage in _tickers:
		for t in stage:
			t.call(FIXED_DT)
	ticked.emit(FIXED_DT)


## Register a callable taking (dt: float) in a stage. Called once per fixed
## step, in stage order.
func add_ticker(callback: Callable, stage: int = Stage.SYSTEMS) -> void:
	for st in _tickers:
		if st.has(callback):
			return
	_tickers[stage].append(callback)


func remove_ticker(callback: Callable) -> void:
	for st in _tickers:
		st.erase(callback)


func ticker_count() -> int:
	var n := 0
	for st in _tickers:
		n += st.size()
	return n


## Current Julian Date (UTC).
func julian_date() -> float:
	return liftoff_jd + get_seconds / 86400.0


func faster() -> void:
	_rate_index = mini(_rate_index + 1, RATES.size() - 1)
	rate = RATES[_rate_index]


func slower() -> void:
	_rate_index = maxi(_rate_index - 1, 0)
	rate = RATES[_rate_index]


## GET formatted as the panel's ELAPSED TIME readout: HHH:MM:SS.
func get_display() -> String:
	var s := absi(int(floor(get_seconds)))
	var sign := "-" if get_seconds < 0.0 else ""
	@warning_ignore("integer_division")
	return "%s%03d:%02d:%02d" % [sign, s / 3600, (s % 3600) / 60, s % 60]


## Reset to the pad. Used by tests and mission reload.
func reset(start_get: float = 0.0) -> void:
	get_seconds = start_get
	_accumulator = 0.0
	_rate_index = 0
	rate = 1.0
	paused = false
	for st in _tickers:
		st.clear()
	# manual is deliberately left alone: it is a harness setting, not state.


func snapshot() -> Dictionary:
	return {"get_s": get_seconds, "liftoff_jd": liftoff_jd, "rate": rate, "paused": paused}


func restore(d: Dictionary) -> void:
	get_seconds = float(d["get_s"])
	liftoff_jd = float(d["liftoff_jd"])
	rate = float(d.get("rate", 1.0))
	_rate_index = maxi(RATES.find(rate), 0)
	paused = bool(d.get("paused", false))
	_accumulator = 0.0
