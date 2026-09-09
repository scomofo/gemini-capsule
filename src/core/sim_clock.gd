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
var paused: bool = false:
	set(value):
		paused = value
		paused_changed.emit(paused)

var _accumulator: float = 0.0
var _tickers: Array[Callable] = []
var _rate_index: int = 0


func _process(delta: float) -> void:
	if paused:
		return
	advance(delta * rate)


## Advance simulation time by [param sim_seconds], running fixed steps.
## Public so tests and the mission scripter can step deterministically.
func advance(sim_seconds: float) -> void:
	_accumulator += sim_seconds
	var steps := 0
	# Small epsilon so that e.g. advance(1.0) yields exactly 50 steps despite
	# float rounding in the repeated subtraction.
	while _accumulator >= FIXED_DT - 1e-9 and steps < MAX_STEPS_PER_FRAME:
		_step()
		_accumulator -= FIXED_DT
		steps += 1
	if steps >= MAX_STEPS_PER_FRAME:
		push_warning("SimClock: dropped %.2f s of simulation time" % _accumulator)
		_accumulator = 0.0


func _step() -> void:
	get_seconds += FIXED_DT
	for t in _tickers:
		t.call(FIXED_DT)
	ticked.emit(FIXED_DT)


## Register a callable taking (dt: float). Called once per fixed step.
func add_ticker(callback: Callable) -> void:
	if not _tickers.has(callback):
		_tickers.append(callback)


func remove_ticker(callback: Callable) -> void:
	_tickers.erase(callback)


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
	_tickers.clear()
