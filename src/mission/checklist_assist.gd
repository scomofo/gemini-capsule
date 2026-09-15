## Checklist assist (ROADMAP M5B): follows a procedure JSON as the crew
## works through it and points at the next control. Steps advance when
## their action is observed on the bus (a set_control reaching its value,
## a press, a breaker state) or their expectation holds. Off in authentic
## mode. Presentation only.
##
## Reads:  the procedure's control channels via CockpitLayout rows
## Writes: present.checklist.id, present.checklist.step (1-based),
##         present.checklist.total, present.checklist.next_control (cockpit id
##         or ""), present.checklist.text, present.checklist.done
extends Node

var proc: Dictionary = {}
var layout: CockpitLayout
var step: int = 0          # index of the next step to satisfy
var enabled: bool = true

var _rows: Dictionary = {}   # cockpit id -> controls.csv row
var _note_held := 0.0        # seconds the current "note" step has been shown


func _ready() -> void:
	if layout == null:
		layout = CockpitLayout.load_default()
	for r in layout.rows:
		_rows[r["id"]] = r
	SimClock.add_ticker(tick, SimClock.Stage.DEPENDENT)


func _exit_tree() -> void:
	SimClock.remove_ticker(tick)


func load(path: String) -> void:
	proc = ProcedureRunner.load_json(path)
	step = 0
	_note_held = 0.0
	_publish()


func current() -> Dictionary:
	var steps: Array = proc.get("steps", [])
	return steps[step] if step < steps.size() else {}


## Is the step's action or expectation already reflected on the bus?
func _satisfied(st: Dictionary) -> bool:
	if st.has("expect"):
		var v = Bus.get_value("mission.phase") if st["expect"] == "phase" else Bus.get_value(st["target"])
		if st.has("equals"):
			return v == st["equals"]
		if st.has("is_true"):
			return ProcedureRunner._truthy(v) == ProcedureRunner._truthy(st["is_true"])
		if st.has("gt"):
			return v != null and float(v) > float(st["gt"])
		if st.has("lt"):
			return v != null and float(v) < float(st["lt"])
		if st.has("between"):
			return v != null and float(v) >= float(st["between"][0]) and float(v) <= float(st["between"][1])
		return false
	match st.get("action", ""):
		"set_control":
			var row: Dictionary = _rows.get(st["target"], {})
			if row.is_empty():
				return false
			var v = Bus.get_value(row["channel"])
			var want = st["value"]
			if want is String:
				var labels: String = CockpitLayout.parse_params(row["params"]).get("labels", "")
				var idx: int = labels.split("|").find(want) if labels != "" else -1
				return v != null and int(v) == idx
			return v == want
		"press_control", "pull_control":
			var row: Dictionary = _rows.get(st["target"], {})
			return not row.is_empty() and ProcedureRunner._truthy(Bus.get_value(row["channel"]))
		"pull_breaker":
			var row: Dictionary = _rows.get(st["target"], {})
			return not row.is_empty() and Bus.get_value(row["channel"]) == false
		"push_breaker":
			var row: Dictionary = _rows.get(st["target"], {})
			return not row.is_empty() and Bus.get_value(row["channel"]) == true
		"advance_time", "wait_until", "inject_mission_event", "load_checkpoint", "set_channel", "set_hand_controller":
			return true   # automation or time; nothing for the crew to do
		"note":
			# Tutorial text: read for hold_s seconds, then move on.
			return _note_held >= float(st.get("hold_s", 6.0))
	return false


func tick(dt: float) -> void:
	if proc.is_empty() or not enabled:
		return
	var steps: Array = proc.get("steps", [])
	if step < steps.size() and steps[step].get("action", "") == "note":
		_note_held += dt
	var advanced := false
	while step < steps.size() and _satisfied(steps[step]):
		step += 1
		_note_held = 0.0
		advanced = true
	if advanced or step == 0:
		_publish()


func _publish() -> void:
	var steps: Array = proc.get("steps", [])
	var st := current()
	Bus.set_value("present.checklist.id", proc.get("id", ""))
	Bus.set_value("present.checklist.step", step + 1)
	Bus.set_value("present.checklist.total", steps.size())
	Bus.set_value("present.checklist.done", step >= steps.size())
	var target: String = ""
	var text := ""
	if not st.is_empty():
		if st.has("action") and st["action"] in ["set_control", "press_control", "pull_control", "pull_breaker", "push_breaker"]:
			target = st["target"]
			var row: Dictionary = _rows.get(target, {})
			var label: String = row.get("label", target)
			match st["action"]:
				"set_control": text = "%s - %s" % [label, str(st["value"])]
				"press_control": text = "%s - PRESS" % label
				"pull_breaker", "pull_control": text = "%s - PULL" % label
				"push_breaker": text = "%s - PUSH" % label
		elif st.has("expect"):
			text = str(st.get("text", "Verify %s" % st.get("target", st.get("expect", ""))))
		else:
			text = str(st.get("text", st.get("action", "")))
	Bus.set_value("present.checklist.next_control", target if enabled else "")
	Bus.set_value("present.checklist.text", text if enabled else "")
