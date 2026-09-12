## Data-driven cockpit (ROADMAP M3B). Loads controls.csv and channels.csv,
## validates them, and instantiates every row onto its panel plane with its
## lettering. Nothing on a panel is placed by hand.
class_name CockpitLayout
extends RefCounted

const CONTROLS_PATH := "res://assets/data/cockpit/controls.csv"
const CHANNELS_PATH := "res://assets/data/cockpit/channels.csv"
const SPEC_PATH := "res://docs/COCKPIT_SPEC.md"

const COLUMNS := ["id", "panel", "type", "label", "x_mm", "y_mm", "rot_deg", "channel", "params", "spec_id", "source", "confidence", "spacecraft", "status", "role"]
## Inventory role (SC4_PANEL_EVIDENCE.md): only "historical" rows count toward
## spec completeness; "proxy" rows stand in for a spec row with the wrong
## type/scale; "untraced" rows have no spec row yet; "dev" rows are helpers.
const ROLES := ["historical", "proxy", "untraced", "dev"]
const STATUS := ["placeholder", "implemented", "validated"]
const CONFIDENCE := ["A", "B", "C", "D"]

## type key -> {scene, kind}. kind "control" rows publish; "display" rows subscribe.
const TYPES := {
	"toggle": {"scene": "res://scenes/controls/toggle_switch.tscn", "kind": "control"},
	"rotary": {"scene": "res://scenes/controls/rotary_switch.tscn", "kind": "control"},
	"pushbutton": {"scene": "res://scenes/controls/pushbutton.tscn", "kind": "control"},
	"breaker": {"scene": "res://scenes/controls/circuit_breaker.tscn", "kind": "control"},
	"lamp": {"scene": "res://scenes/instruments/lamp.tscn", "kind": "display"},
	"gauge": {"scene": "res://scenes/instruments/gauge_round.tscn", "kind": "display"},
	"numeric": {"scene": "res://scenes/instruments/numeric_display.tscn", "kind": "display"},
	"clock": {"scene": "res://scenes/instruments/clock_display.tscn", "kind": "display"},
	"flag": {"scene": "res://scenes/instruments/flag_indicator.tscn", "kind": "display"},
	"fdai": {"scene": "res://scenes/instruments/fdai.tscn", "kind": "display"},
}

var rows: Array[Dictionary] = []
var channels: Dictionary = {}       # channel -> row
var spec_ids: Dictionary = {}       # ids found in COCKPIT_SPEC.md
var errors: PackedStringArray = []
## Label lettering height in metres. 8 mm estimated presentation height,
## not a drawing dimension.
var letter_height: float = 0.008


static func load_default() -> CockpitLayout:
	var l := CockpitLayout.new()
	l.load_channels(CHANNELS_PATH)
	l.load_spec_ids(SPEC_PATH)
	l.load_controls(CONTROLS_PATH)
	return l


static func _read_csv(path: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return out
	var header: PackedStringArray = []
	var line_no := 0
	while not f.eof_reached():
		var line := f.get_line()
		line_no += 1
		if line.strip_edges().is_empty() or line.begins_with("#"):
			continue
		var cols := line.split(",")
		if header.is_empty():
			header = cols
			continue
		var row := {"_line": line_no}
		for i in range(header.size()):
			row[header[i].strip_edges()] = cols[i].strip_edges() if i < cols.size() else ""
		out.append(row)
	return out


func load_channels(path: String) -> void:
	for r in _read_csv(path):
		channels[r["channel"]] = r


## Collect `| ID |` ids from the spec's markdown tables, so rows can be
## traced back to it. Optional: skipped if the docs are not shipped.
func load_spec_ids(path: String) -> void:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return
	var re := RegEx.new()
	re.compile("^\\| *([A-Z][A-Z0-9_]+(?:, *[A-Z][A-Z0-9_]+)*) *\\|")
	while not f.eof_reached():
		var m := re.search(f.get_line())
		if m:
			for id in m.get_string(1).split(","):
				spec_ids[id.strip_edges()] = true


func load_controls(path: String) -> void:
	rows = _read_csv(path)


## Does [param channel] match a registry entry (with * wildcards)?
func channel_known(channel: String) -> bool:
	if channels.has(channel):
		return true
	var parts := channel.split(".")
	for pattern in channels:
		var p: PackedStringArray = pattern.split(".")
		if p.size() != parts.size():
			continue
		var ok := true
		for i in range(p.size()):
			if p[i] != "*" and p[i] != parts[i]:
				ok = false
				break
		if ok:
			return true
	return false


## Validate against the datum's panels, the type table, the channel registry,
## the spec, and each prefab's properties. Returns true when clean; details in
## [member errors].
func validate(datum: CabinDatum) -> bool:
	errors.clear()
	var panels := {}
	for p in datum.panels:
		panels[p["name"]] = p
	var seen := {}
	for r in rows:
		var where := "row %d (%s)" % [r.get("_line", 0), r.get("id", "?")]
		for c in COLUMNS:
			if not r.has(c):
				errors.append("%s: missing column %s" % [where, c])
		if r.get("id", "") == "":
			errors.append("%s: empty id" % where)
		elif seen.has(r["id"]):
			errors.append("%s: duplicate id" % where)
		seen[r.get("id", "")] = true
		if not panels.has(r.get("panel", "")):
			errors.append("%s: unknown panel '%s'" % [where, r.get("panel", "")])
		if not TYPES.has(r.get("type", "")):
			errors.append("%s: unknown type '%s'" % [where, r.get("type", "")])
		if r.get("channel", "") == "" or not channel_known(r["channel"]):
			errors.append("%s: channel '%s' not in channels.csv" % [where, r.get("channel", "")])
		if panels.has(r.get("panel", "")):
			var half: Vector2 = panels[r["panel"]]["size"] * 500.0  # mm
			var x := float(r.get("x_mm", "0"))
			var y := float(r.get("y_mm", "0"))
			if absf(x) > half.x or absf(y) > half.y:
				errors.append("%s: (%d, %d) mm is outside %s (±%d, ±%d)" % [where, x, y, r["panel"], half.x, half.y])
		if not CONFIDENCE.has(r.get("confidence", "")):
			errors.append("%s: confidence must be one of A-D" % where)
		if not STATUS.has(r.get("status", "")):
			errors.append("%s: status must be placeholder / implemented / validated" % where)
		if r.get("spacecraft", "") == "":
			errors.append("%s: spacecraft applicability is required" % where)
		if r.get("status", "") == "validated" and r.get("confidence", "") in ["C", "D"]:
			errors.append("%s: a validated row needs confidence A or B" % where)
		var sid: String = r.get("spec_id", "-")
		if sid != "-" and not spec_ids.is_empty() and not spec_ids.has(sid):
			errors.append("%s: spec_id '%s' not found in COCKPIT_SPEC.md" % [where, sid])
		var role: String = r.get("role", "")
		if not ROLES.has(role):
			errors.append("%s: role must be one of %s" % [where, ROLES])
		elif role in ["historical", "proxy"] and sid == "-":
			errors.append("%s: a %s row needs a spec_id of its own" % [where, role])
		elif role in ["untraced", "dev"] and sid != "-":
			errors.append("%s: a %s row must not claim spec row %s" % [where, role, sid])
		if TYPES.has(r.get("type", "")):
			var probe: Node = load(TYPES[r["type"]]["scene"]).instantiate()
			for k in parse_params(r.get("params", "")):
				if not _has_property(probe, k):
					errors.append("%s: %s has no property '%s'" % [where, r["type"], k])
			probe.free()
	return errors.is_empty()


## Inventory completeness (COCKPIT_DATA_CONTRACT.md §9): spec rows realised
## by historical rows, spec rows only proxied, spec rows with no row at all,
## plus the untraced/dev row counts. Proxies never count as complete.
func coverage() -> Dictionary:
	var historical := {}
	var proxy := {}
	var untraced := 0
	var dev := 0
	for r in rows:
		match r.get("role", ""):
			"historical": historical[r["spec_id"]] = true
			"proxy": proxy[r["spec_id"]] = true
			"untraced": untraced += 1
			"dev": dev += 1
	var missing := []
	for sid in spec_ids:
		if not historical.has(sid) and not proxy.has(sid):
			missing.append(sid)
	for sid in historical:
		proxy.erase(sid)
	missing.sort()
	return {"spec_total": spec_ids.size(), "historical": historical.keys(), "proxy": proxy.keys(),
		"missing": missing, "untraced": untraced, "dev": dev}


static func _has_property(node: Object, name: String) -> bool:
	for p in node.get_property_list():
		if p["name"] == name:
			return true
	return false


## "a=1;b=x|y" -> {"a": "1", "b": "x|y"} (values coerced at assignment).
static func parse_params(text: String) -> Dictionary:
	var out := {}
	for kv in text.split(";", false):
		var eq := kv.find("=")
		if eq > 0:
			out[kv.substr(0, eq).strip_edges()] = kv.substr(eq + 1).strip_edges()
	return out


## Coerce a CSV string to the type of the node's existing property value.
static func coerce(node: Object, prop: String, text: String) -> Variant:
	var current = node.get(prop)
	match typeof(current):
		TYPE_BOOL: return text.to_lower() in ["1", "true", "yes", "on"]
		TYPE_INT: return int(text)
		TYPE_FLOAT: return float(text)
		TYPE_PACKED_STRING_ARRAY: return PackedStringArray(text.split("|"))
		TYPE_PACKED_INT32_ARRAY:
			var a := PackedInt32Array()
			for s in text.split("|", false):
				a.append(int(s))
			return a
		TYPE_COLOR: return Color(text)
	return text


## Instantiate every row under its panel node of [param cabin]. Returns the
## created nodes by id. Call validate() first.
func build(cabin: Node3D) -> Dictionary:
	var made := {}
	for r in rows:
		var panel: Node3D = cabin.panel_node(r["panel"])
		if panel == null or not TYPES.has(r["type"]):
			continue
		var node: Node3D = load(TYPES[r["type"]]["scene"]).instantiate()
		node.name = r["id"]
		node.set("channel", r["channel"])
		if _has_property(node, "label"):
			node.set("label", r["label"])
		for k in parse_params(r["params"]):
			node.set(k, coerce(node, k, parse_params(r["params"])[k]))
		node.position = Vector3(float(r["x_mm"]) / 1000.0, float(r["y_mm"]) / 1000.0, 0.0)
		node.rotation.z = deg_to_rad(float(r["rot_deg"]))
		node.set_meta("row", r)
		node.set_meta("cockpit_id", r["id"])
		panel.add_child(node)
		_add_lettering(panel, node, r)
		made[r["id"]] = node
	return made


## Engraved-style lettering under the control (ART_PIPELINE §3 bakes these
## to a texture later; a Label3D is the data-driven stand-in).
func _add_lettering(panel: Node3D, node: Node3D, r: Dictionary) -> void:
	if r["label"] == "" or r["type"] in ["lamp", "flag"]:
		return
	var l := Label3D.new()
	l.name = r["id"] + "Label"
	l.text = r["label"]
	# Rendered at 64 px per letter height so the glyphs stay crisp at
	# headset resolution (ART_PIPELINE §10), with a dark outline for
	# contrast against the plate.
	l.pixel_size = letter_height / 64.0
	l.font_size = 64
	l.outline_size = 14
	l.outline_modulate = Color(0.02, 0.02, 0.02)
	l.modulate = CabinMaterials.lettering_colour()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.double_sided = true
	l.shaded = false
	l.render_priority = 1
	var below := 0.024 if r["type"] in ["gauge", "fdai"] else 0.018
	if r["type"] == "fdai":
		below = 0.06
	# Sit just in front of the plate face (plate origin is 10 mm behind the
	# datum plane) so the glyph is not buried in the box.
	l.position = node.position + Vector3(0.0, -below - letter_height, 0.012)
	panel.add_child(l)
