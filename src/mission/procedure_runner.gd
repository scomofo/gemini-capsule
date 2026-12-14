## Data-driven procedure runner (MISSION_PROCEDURE_TESTING.md §3-§8).
## Loads a procedure JSON, checks its schema and cockpit ids, verifies
## preconditions, executes steps through the public control and mission
## APIs, advances only through SimClock, and collects assertion failures
## with GET and step index.
class_name ProcedureRunner
extends RefCounted

const ACTIONS := ["set_control", "press_control", "pull_control", "pull_breaker", "push_breaker",
	"set_hand_controller", "set_rate_gyro", "advance_time", "wait_until", "inject_mission_event", "load_checkpoint", "set_channel",
	"inject_fault", "clear_fault"]
const FIDELITY := ["structural", "functional", "timing", "dynamic", "historical", "synthetic"]

var runtime: SimRuntime
var failures: PackedStringArray = []
var log: PackedStringArray = []


func _init(rt: SimRuntime) -> void:
	runtime = rt


static func load_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	assert(f != null, "cannot open " + path)
	var parsed = JSON.parse_string(f.get_as_text())
	assert(parsed is Dictionary, "bad procedure JSON " + path)
	return parsed


## Schema and id validation; returns a list of problems (empty when valid).
func validate(proc: Dictionary) -> PackedStringArray:
	var errs: PackedStringArray = []
	for k in ["id", "mission", "phase", "fidelity", "sources", "steps"]:
		if not proc.has(k):
			errs.append("missing field %s" % k)
	if proc.get("mission", "") != runtime.mission.id():
		errs.append("procedure is for mission '%s', runtime is '%s'" % [proc.get("mission", ""), runtime.mission.id()])
	if not FIDELITY.has(proc.get("fidelity", "")):
		errs.append("fidelity must be one of %s" % [FIDELITY])
	# Anything above structural claims documented behaviour and needs a real
	# source locator; structural and synthetic may carry TODOs.
	if proc.get("fidelity", "") in ["functional", "timing", "dynamic", "historical"]:
		if proc.get("sources", []).is_empty():
			errs.append("a %s-fidelity procedure needs at least one source" % proc["fidelity"])
		for src in proc.get("sources", []):
			if str(src.get("locator", "")).is_empty() or str(src.get("locator", "")).contains("TODO"):
				errs.append("a %s-fidelity procedure needs a source locator" % proc["fidelity"])
	var i := 0
	for step in proc.get("steps", []):
		i += 1
		if step.has("action"):
			if not ACTIONS.has(step["action"]):
				errs.append("step %d: unknown action %s" % [i, step["action"]])
			if step["action"] in ["set_control", "press_control", "pull_control", "pull_breaker", "push_breaker"]:
				if not runtime.controls.has(step.get("target", "")):
					errs.append("step %d: unknown control id '%s'" % [i, step.get("target", "")])
				else:
					var c: Node = runtime.controls[step["target"]]
					var required: Array = {
						"press_control": ["press", "release"],
						"pull_control": ["pull", "release"],
						"pull_breaker": ["set_closed"],
						"push_breaker": ["set_closed"],
					}.get(step["action"], [])
					for method in required:
						if not c.has_method(method):
							errs.append("step %d: %s cannot perform %s (requires %s())" % [i, step["target"], step["action"], method])
			if step["action"] in ["press_control", "pull_control"]:
				var hold = step.get("hold_s", 0.25)
				if not (hold is int or hold is float) or not is_finite(float(hold)) \
						or float(hold) < SimClock.FIXED_DT:
					errs.append("step %d: hold_s must be a finite number at least %.2f seconds" % [i, SimClock.FIXED_DT])
			if step["action"] == "set_rate_gyro":
				if not ["pitch", "yaw", "roll"].has(str(step.get("axis", ""))):
					errs.append("step %d: set_rate_gyro axis must be pitch/yaw/roll" % i)
				if not step.has("enabled") or not (step["enabled"] is bool):
					errs.append("step %d: set_rate_gyro needs boolean enabled" % i)
			if step["action"] == "set_channel":
				# Fixture only: synthetic procedures, command channels only, so a
				# test can never write the truth it then asserts on.
				if proc.get("fidelity", "") != "synthetic":
					errs.append("step %d: set_channel is only allowed in synthetic procedures" % i)
				if not str(step.get("target", "")).begins_with("ctl."):
					errs.append("step %d: set_channel may only write ctl.* command channels" % i)
			if step["action"] in ["inject_fault", "clear_fault"]:
				if not step.get("target") is String or not step.get("params", {}) is Dictionary \
						or not FaultInjection.valid_fault(step["target"], step.get("params", {})):
					errs.append("step %d: invalid fault or parameters" % i)
		elif step.has("expect"):
			if step["expect"] != "channel" and step["expect"] != "phase":
				errs.append("step %d: unknown expectation %s" % [i, step["expect"]])
		else:
			errs.append("step %d: neither action nor expect" % i)
	return errs


## Run the procedure. Returns true when every expectation held.
func run(proc: Dictionary) -> bool:
	failures.clear()
	log.clear()
	var errs := validate(proc)
	if not errs.is_empty():
		for e in errs:
			failures.append("schema: " + e)
		return false
	for pre in proc.get("preconditions", []):
		if not _check(pre, "precondition"):
			return false
	var i := 0
	for step in proc["steps"]:
		i += 1
		var where := "step %d @GET %.2f" % [i, SimClock.get_seconds]
		if step.has("action"):
			_do(step, where)
		else:
			_check(step, where)
	return failures.is_empty()


func _control(id: String) -> Node:
	return runtime.controls[id]


func _do(step: Dictionary, where: String) -> void:
	match step["action"]:
		"set_control":
			var c := _control(step["target"])
			var v = step["value"]
			if v is String and c.get("labels") != null:
				var idx := (c.labels as PackedStringArray).find(v)
				if idx < 0:
					failures.append("%s: %s has no position '%s'" % [where, step["target"], v])
					return
				v = idx
			if CockpitLayout._has_property(c, "position_index"):
				c.set_position_index(int(v))
			elif CockpitLayout._has_property(c, "closed"):
				c.set_closed(bool(v))
			else:
				failures.append("%s: %s cannot be set" % [where, step["target"]])
		"press_control", "pull_control":
			var c := _control(step["target"])
			# A guarded pushbutton registers a press only with its cover up:
			# lift it first, as the crew would (it stays up afterwards).
			if "guarded" in c and "guard_open" in c and bool(c.get("guarded")) and not bool(c.get("guard_open")):
				c.set("guard_open", true)
			c.call("pull" if step["action"] == "pull_control" else "press")
			# Use the control's own interaction API; no direct command-channel
			# writes or electrical gating belong in this mechanical action.
			SimClock.advance(float(step.get("hold_s", 0.25)))
			c.release()
		"pull_breaker":
			_control(step["target"]).set_closed(false)
		"push_breaker":
			_control(step["target"]).set_closed(true)
		"set_hand_controller":
			for axis in ["pitch", "yaw", "roll"]:
				if step.has(axis):
					Bus.set_value("ctl.hand_controller." + axis, float(step[axis]))
			if step.has("for_s"):
				SimClock.advance(float(step["for_s"]))
				for axis in ["pitch", "yaw", "roll"]:
					Bus.set_value("ctl.hand_controller." + axis, 0.0)
		"set_rate_gyro":
			# Source-backed logical crew action. Final SC-4 panel placement/control
			# id is still a cockpit-geometry task, so the procedure API targets
			# the ACE axis directly rather than inventing a historical panel row.
			var ace = runtime.systems.get("ace", null)
			if ace == null or not ace.has_method("set_rate_gyro_enabled"):
				failures.append("%s: runtime ACE cannot switch rate gyros" % where)
			else:
				ace.set_rate_gyro_enabled(str(step["axis"]), bool(step["enabled"]))
		"inject_fault":
			var fi = runtime.systems.get("fault_injection", null)
			if fi and fi.has_method("inject_fault"):
				if not fi.inject_fault(step["target"], step.get("params", {})):
					failures.append("%s: failed to inject %s" % [where, step["target"]])
			else:
				failures.append("%s: runtime FaultInjection system missing" % where)
		"clear_fault":
			var fi = runtime.systems.get("fault_injection", null)
			if fi and fi.has_method("clear_fault"):
				if not fi.clear_fault(step["target"]):
					failures.append("%s: failed to clear %s" % [where, step["target"]])
			else:
				failures.append("%s: runtime FaultInjection system missing" % where)
		"set_channel":
			# Development fixture only: command channels without a control node.
			Bus.set_value(step["target"], step["value"])
		"advance_time":
			SimClock.advance(float(step["seconds"]))
		"wait_until":
			var timeout := float(step.get("timeout_s", 60.0))
			var t0 := SimClock.get_seconds
			while not _holds(step) and SimClock.get_seconds - t0 < timeout:
				SimClock.advance(SimClock.FIXED_DT)
			if not _holds(step):
				failures.append("%s: wait_until %s timed out after %.1f s" % [where, step.get("target", "?"), timeout])
		"inject_mission_event":
			runtime.sequencer.inject_event(step["event"])
		"load_checkpoint":
			runtime.load_checkpoint(step["path"])
	log.append("%s: %s -> GET %.1f phase %s alt %.0f" % [where, step["action"], SimClock.get_seconds,
		Bus.get_value("mission.phase", "?"), float(Bus.get_value("dyn.alt_m", 0.0))])


func _value(step: Dictionary) -> Variant:
	if step.get("expect", "") == "phase" or step.get("target", "") == "mission.phase":
		return Bus.get_value("mission.phase")
	return Bus.get_value(step["target"])


func _holds(step: Dictionary) -> bool:
	var v = _value(step)
	if step.has("equals"):
		return v == step["equals"] or (v is float and step["equals"] is float and is_equal_approx(v, step["equals"]))
	if step.has("approx"):
		return v != null and absf(float(v) - float(step["approx"])) <= float(step.get("tolerance", 1e-6))
	if step.has("gt"):
		return v != null and float(v) > float(step["gt"])
	if step.has("lt"):
		return v != null and float(v) < float(step["lt"])
	if step.has("between"):
		return v != null and float(v) >= float(step["between"][0]) and float(v) <= float(step["between"][1])
	if step.has("is_true"):
		return _truthy(v) == _truthy(step["is_true"])
	return false


static func _truthy(v: Variant) -> bool:
	if v == null:
		return false
	if v is bool:
		return v
	if v is int or v is float:
		return v != 0
	if v is String:
		return not v.is_empty()
	return true


func _check(step: Dictionary, where: String) -> bool:
	# A small response window: the expectation may come true within within_s.
	var window := float(step.get("within_s", 0.0))
	var t0 := SimClock.get_seconds
	while not _holds(step) and SimClock.get_seconds - t0 < window:
		SimClock.advance(SimClock.FIXED_DT)
	if _holds(step):
		return true
	failures.append("%s: expected %s %s, got %s" % [where, step.get("target", step.get("expect", "?")),
		JSON.stringify(step), JSON.stringify(_value(step))])
	return false
