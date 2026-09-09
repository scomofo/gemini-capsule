extends GutTest

# Lambdas capture locals by value in GDScript, so counters are members.
var _count := 0
var _total := 0.0


func before_each() -> void:
	SimClock.reset()
	_count = 0
	_total = 0.0


func _tick(dt: float) -> void:
	_count += 1
	_total += dt


func test_advance_runs_fixed_steps() -> void:
	SimClock.add_ticker(_tick)
	SimClock.advance(1.0)
	assert_eq(_count, 50)
	assert_almost_eq(_total, 1.0, 1e-9)
	assert_almost_eq(SimClock.get_seconds, 1.0, 1e-9)


func test_partial_step_accumulates() -> void:
	SimClock.add_ticker(_tick)
	SimClock.advance(0.015)
	assert_eq(_count, 0)
	SimClock.advance(0.010)
	assert_eq(_count, 1)


func test_rate_stepping() -> void:
	assert_eq(SimClock.rate, 1.0)
	SimClock.faster()
	assert_eq(SimClock.rate, 10.0)
	SimClock.faster(); SimClock.faster(); SimClock.faster()
	assert_eq(SimClock.rate, 1000.0)
	SimClock.slower()
	assert_eq(SimClock.rate, 100.0)


func test_get_display() -> void:
	SimClock.get_seconds = 3.0 * 3600.0 + 4.0 * 60.0 + 5.0
	assert_eq(SimClock.get_display(), "003:04:05")
	SimClock.get_seconds = -90.0
	assert_eq(SimClock.get_display(), "-000:01:30")


func test_julian_date_tracks_get() -> void:
	SimClock.get_seconds = 86400.0
	assert_almost_eq(SimClock.julian_date(), SimClock.liftoff_jd + 1.0, 1e-9)


func test_remove_ticker() -> void:
	SimClock.add_ticker(_tick)
	SimClock.remove_ticker(_tick)
	SimClock.advance(1.0)
	assert_eq(_count, 0)
