extends GutTest

const NAV := preload("res://src/operations/navigation/forecast.gd")
const TRACKING := preload("res://src/operations/tracking.gd")
const STATIONS := preload("res://src/systems/ground_network.gd")
const CHECKPOINTS := "res://assets/data/missions/gemini_4/checkpoints/"
var rt: SimRuntime


class Host extends Node:
	var _runtime: SimRuntime


func before_each() -> void:
	Bus.reset()
	SimClock.reset()
	SimClock.manual = true
	rt = SimRuntime.build(self, "", false)
	for node in [rt.dynamics, rt.sequencer] + rt.systems.values() + rt.displays.values():
		autofree(node)
	rt.sequencer.start("orbit_coast")


func test_tracking_is_independent_and_repeatable() -> void:
	var start := SimClock.get_seconds
	var epoch := Bus.command_epoch
	var snapshot := rt.dynamics.snapshot()
	var state := NAV.capture(rt)
	var plan := NAV.compute(state, 0.0, 0.0, 0.0, 0)
	assert_eq(SimClock.get_seconds, start)
	assert_eq(Bus.command_epoch, epoch)
	assert_eq(rt.dynamics.snapshot(), snapshot)
	assert_eq(plan.events, NAV.coast(state, true).events)
	assert_gt(plan.first.size(), 300)
	assert_gt(plan.second.size(), 300)
	assert_eq(plan.first[-1], plan.second[0])
	assert_almost_eq(plan.period, rt.dynamics.orbit.period(), 0.01)
	assert_between(plan.landing.delta_v, 99.0, 105.0)
	assert_between(plan.landing.touchdown - start, 1500.0, 1950.0)
	assert_between(plan.landing.peak_g, 2.0, 6.0)


## Cross-check against the flight system's elevation function and a finer
## propagation. Network coverage is independent of receiver state.
func _conditions(get_s: float) -> Dictionary:
	var copy: Orbit = NAV.capture(rt).orbit
	copy.propagate(get_s - SimClock.get_seconds, 4.0)
	var jd := SimClock.liftoff_jd + get_s / NAV.DAY
	var pos := Frames.eci_to_ecef(copy.r.to_v3(), jd)
	var cfg: Dictionary = rt.systems.ground_network.cfg
	var visible := false
	for st in cfg.stations:
		var el := STATIONS.elevation_deg_ecef(deg_to_rad(st.lat_deg), deg_to_rad(st.lon_deg), pos)
		visible = visible or el >= cfg.min_elevation_deg
	var sun := Ephemeris.sun_direction(jd)
	var r := copy.r.to_v3()
	return {"visible": visible, "lit": r.dot(sun) >= 0 or r.cross(sun).length() >= Orbit.RE}


func test_warp_targets_bracket_real_transitions() -> void:
	var host: Host = autofree(Host.new())
	host._runtime = rt
	var timeline := TRACKING.next_events(host)
	assert_true(timeline.has_all(["sunrise", "sunset", "aos", "los"]))
	assert_eq(timeline.aos_station, "RKV")
	assert_eq(timeline.los_station, "RKV")
	for key in ["sunrise", "sunset", "aos", "los"]:
		var field := "lit" if key.begins_with("sun") else "visible"
		var rising: bool = key in ["sunrise", "aos"]
		assert_eq(_conditions(timeline[key] - 0.05)[field], not rising)
		assert_eq(_conditions(timeline[key] + 0.05)[field], rising)
	var orbit := NAV.coast(NAV.capture(rt))
	assert_almost_eq(orbit.passes.RKV.aos, timeline.aos, 0.5)
	assert_almost_eq(orbit.passes.RKV.los, timeline.los, 0.5)
	rt.sequencer.phase = "prelaunch"
	assert_eq(TRACKING.next_events(host), {})


func test_historical_node_and_map_geometry() -> void:
	for i in NAV.FIXES.size():
		var history := NAV.historical_track(rt.mission, i)
		assert_almost_eq(history[0], Vector2(NAV.FIXES[i].lon, 0), Vector2(0.001, 0.001))
		assert_gt(history[1].y, 0.0)
		assert_between(history[60].y, 32.0, 33.0)
	var dist := NAV.range_km(Vector2(179, 0), Vector2(-179, 0))
	assert_almost_eq(dist, 222.64, 0.02)
	var angle := NAV.footprint(Orbit.RE + 223000.0, deg_to_rad(5.0))
	assert_almost_eq(STATIONS.elevation_deg(0, 0, 0, angle, 223000), 5.0, 0.001)
	var chart: TRACKING.CHART = autofree(TRACKING.CHART.new())
	chart.size = Vector2(620, 310)
	chart.set_view(Vector2(179, 10), 4)
	var point := Vector2(-178, 1)
	assert_almost_eq(chart.unproject(chart.project(point)), point, Vector2(0.001, 0.001))


func test_trial_controls_change_the_landing_point() -> void:
	var state := NAV.capture(rt)
	var baseline := NAV.ENTRY.project(state, 0, 0, 0, 0)
	var later := NAV.ENTRY.project(state, 600, 0, 0, 0)
	var pitched := NAV.ENTRY.project(state, 0, 5, 0, 0)
	var yawed := NAV.ENTRY.project(state, 0, 0, 10, 0)
	assert_gt(NAV.range_km(baseline.coord, later.coord), 2000.0)
	assert_gt(NAV.range_km(baseline.coord, pitched.coord), 25.0)
	assert_gt(NAV.range_km(baseline.coord, yawed.coord), 5.0)
	assert_gt(later.touchdown, baseline.touchdown)
	assert_ne(later.ignition, baseline.ignition)
	assert_eq(pitched.ignition, baseline.ignition)
	assert_eq(yawed.ignition, baseline.ignition)


func test_entry_checkpoint_projects_only_remaining_flight() -> void:
	assert_true(rt.load_checkpoint(CHECKPOINTS + "entry_interface.json"))
	var state := NAV.capture(rt)
	var up := NAV.ENTRY.project(state, 0, 0, 0, 0)
	var rolled := NAV.ENTRY.project(state, 0, 0, 0, 1)
	var down := NAV.ENTRY.project(state, 0, 0, 0, 2)
	assert_false(up.has("delta_v"))
	assert_false(up.has("ignition"))
	assert_eq(up, NAV.ENTRY.project(state, 300, 20, -25, 0))
	assert_lt(down.touchdown, rolled.touchdown)
	assert_lt(rolled.touchdown, up.touchdown)
	assert_gt(down.peak_g, rolled.peak_g)
	assert_gt(rolled.peak_g, up.peak_g)
	assert_between(up.touchdown, 2000.0, 2250.0)
	assert_between(up.coord.x, 18.0, 22.0)
	assert_between(up.coord.y, 8.0, 13.0)
	state.phase = "retrofire"
	state.burn_complete = false
	assert_false(NAV.ENTRY.project(state, 0, 0, 0, 0).has("coord"))
	state.phase = "splashdown"
	assert_true(NAV.ENTRY.project(state, 0, 0, 0, 0).landed)


func test_visible_page_replaces_superseded_plan_and_drops_it_on_restore() -> void:
	SimClock.advance(0.02)
	var host: Host = add_child_autofree(Host.new())
	host._runtime = rt
	var page := TRACKING.new()
	host.add_child(page)
	page.setup(host)
	page._select(1)
	page._sliders[0].value = 300.0
	page._sliders[1].value = 5.0
	var until := Time.get_ticks_msec() + 6000
	while not page._chart.route.has("landing") and Time.get_ticks_msec() < until:
		await get_tree().process_frame
	assert_true(page._chart.route.has("landing"))
	if not page._chart.route.has("landing"):
		return
	var landing: Dictionary = page._chart.route.landing
	assert_gt(NAV.range_km(landing.ignition, page._chart.vessel), 1000.0)
	page._centre_landing()
	assert_eq(page._chart.factor, 4.0)
	page._reset_view()
	assert_eq(page._chart.factor, 1.0)
	page._select(2)
	assert_true(page._chart.show_history)
	page._history(0)
	assert_almost_eq(page._chart.history[0].x, -157.0, 0.001)
	page.hide()
	page.restored()
	assert_true(page._chart.route.is_empty())
	assert_true(page._chart.observed.is_empty())
