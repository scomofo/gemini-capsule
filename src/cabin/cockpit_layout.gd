## Data-driven cockpit (ROADMAP M3B). Loads controls.csv and channels.csv,
## validates them, and instantiates every row onto its panel plane with its
## lettering. Nothing on a panel is placed by hand.
class_name CockpitLayout
extends RefCounted

const CONTROLS_PATH := "res://assets/data/cockpit/controls.csv"
const CHANNELS_PATH := "res://assets/data/cockpit/channels.csv"
const SPEC_PATH := "res://docs/COCKPIT_SPEC.md"

const COLUMNS := ["id", "panel", "type", "label", "x_mm", "y_mm", "rot_deg", "channel", "params", "spec_id", "source", "confidence", "spacecraft", "status", "role"]
const ROLES := ["historical", "proxy", "untraced", "dev"]
const STATUS := ["placeholder", "implemented", "validated"]
const CONFIDENCE := ["A", "B", "C", "D"]

## type key -> {scene, kind}. kind "control" rows publish; "display" rows subscribe.
const TYPES := {
	"toggle": {"scene": "res://scenes/controls/toggle_switch.tscn", "kind": "control"},
	"rotary": {"scene": "res://scenes/controls/rotary_switch.tscn", "kind": "control"},
	"pushbutton": {"scene": "res://scenes/controls/pushbutton.tscn", "kind": "control"},
	"telelight_switch": {"scene": "res://scenes/controls/telelight_switch.tscn", "kind": "control"},
	"switch_breaker": {"scene": "res://scenes/controls/switch_breaker.tscn", "kind": "control"},
	"pull_handle": {"scene": "res://scenes/controls/pull_handle.tscn", "kind": "control"},
	"gate_lever": {"scene": "res://scenes/controls/gate_lever.tscn", "kind": "control"},
	"lamp": {"scene": "res://scenes/instruments/lamp.tscn", "kind": "display"},
	"telelight_indicator": {"scene": "res://scenes/instruments/telelight_indicator.tscn", "kind": "display"},
	"gauge": {"scene": "res://scenes/instruments/gauge_round.tscn", "kind": "display"},
	"numeric": {"scene": "res://scenes/instruments/numeric_display.tscn", "kind": "display"},
	"clock": {"scene": "res://scenes/instruments/clock_display.tscn", "kind": "display"},
	"flag": {"scene": "res://scenes/instruments/flag_indicator.tscn", "kind": "display"},
	"fdai": {"scene": "res://scenes/instruments/fdai.tscn", "kind": "display"},
	"ivi": {"scene": "res://scenes/instruments/ivi.tscn", "kind": "display"},
}

## Placement parameters CockpitLayout consumes itself rather than setting on
## the control: z_mm stands a control off the panel plane (e.g. on the
## centre panel's projecting upper bank).
## z_mm: standoff; art_legend: the equipment ink letters the control, so
## no panel caption is added.
const LAYOUT_PARAMS := ["z_mm", "art_legend"]
## Side switch/circuit breaker panels: captions at the sheet's lettering
## size, like the passive legends (CabinSideEquipment.LEGEND_HEIGHT), so
## they fit the ~24 mm lever pitch at the sheet scale.
const SIDE_LETTER_HEIGHT := 0.004
## A lever switch/breaker caption's top below the head centre: clear of the
## 7.9 mm nut (CabinSideEquipment.LEGEND_DY).
const SWITCH_BREAKER_CAPTION_BELOW := 0.0105
## Widest caption under a side-panel toggle, where the pitch is ~25-40 mm.
const SIDE_TOGGLE_CAPTION_WIDTH := 0.030
## A side-panel toggle caption's top below the toggle centre: 5 mm clear of
## its 8 mm base, where sheet 4 prints the toggles' SAFE / OFF / TEST
## legends. The drawn frame leaves ~25 mm under the arming and battery rows
## and ~38 mm between the third CB row and them (the plate re-fit).
const SIDE_TOGGLE_CAPTION_BELOW := 0.013

var rows: Array[Dictionary] = []
var channels: Dictionary = {}
var spec_ids: Dictionary = {}
var errors: PackedStringArray = []
# Estimated presentation height, not a drawing dimension. M5A asked for 8 mm, but captions may
# not shrink or drop words (test_cockpit_lettering) and above 6.0 mm the widest single word of
# TimerDir already overruns the 30 mm its neighbours leave it, so 6 mm is the ceiling.
var letter_height: float = 0.006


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
			var half: Vector2 = panels[r["panel"]]["size"] * 500.0
			var x := float(r.get("x_mm", "0"))
			var y := float(r.get("y_mm", "0"))
			if absf(x) > half.x or absf(y) > half.y:
				errors.append("%s: (%d, %d) mm is outside %s (±%d, ±%d)" % [where, x, y, r["panel"], half.x, half.y])
			elif not CabinPanelStructure.contains(panels[r["panel"]], Vector2(x, y) / 1000.0):
				errors.append("%s: (%d, %d) mm is outside the shaped %s face" % [where, x, y, r["panel"]])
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
				if k in LAYOUT_PARAMS:
					continue
				if not _has_property(probe, k):
					errors.append("%s: %s has no property '%s'" % [where, r["type"], k])
			probe.free()
	return errors.is_empty()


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


static func parse_params(text: String) -> Dictionary:
	var out := {}
	for kv in text.split(";", false):
		var eq := kv.find("=")
		if eq > 0:
			out[kv.substr(0, eq).strip_edges()] = kv.substr(eq + 1).strip_edges()
	return out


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
		var params := parse_params(r["params"])
		for k in params:
			if k not in LAYOUT_PARAMS:
				node.set(k, coerce(node, k, params[k]))
		node.position = Vector3(float(r["x_mm"]) / 1000.0, float(r["y_mm"]) / 1000.0,
			float(params.get("z_mm", "0")) / 1000.0)
		node.rotation.z = deg_to_rad(float(r["rot_deg"]))
		node.set_meta("row", r)
		node.set_meta("cockpit_id", r["id"])
		if r["type"] == "rotary":
			node.set("detent_ink", _panel_ink(panel))
			node.set("bank_detents", r["panel"] == "OverheadPanel")
		panel.add_child(node)
		_add_lettering(panel, node, r)
		made[r["id"]] = node
	return made


static func _panel_ink(panel: Node3D) -> Color:
	# The NASM fascia is pale painted metal with dark printed legends. The
	# dark fallback/QA plates still need light ink; instrument faces retain
	# their own light lettering independently of this panel-caption role.
	var plate := panel.get_parent() as MeshInstance3D
	var material := plate.material_override as StandardMaterial3D if plate != null else null
	var pale := material != null and material.albedo_color.get_luminance() > 0.3
	return Color(0.025, 0.028, 0.024) if pale else CabinMaterials.lettering_colour()


## SEDR 300 Fig. 3-5 sheet 3. As in ToggleSwitch, index zero is down.
## Keep the centre legend beside the bushing. Labels follow the installed
## detents, independently of the electrical values they publish.
func _add_switch_legends(node: Node3D, ink: Color) -> void:
	var labels: PackedStringArray = node.get("labels")
	for i in labels.size():
		var l := Label3D.new()
		l.name = "Detent%d" % i
		l.text = labels[i]
		l.font = ThemeDB.fallback_font
		l.font_size = 64
		l.pixel_size = SIDE_LETTER_HEIGHT / l.font_size
		l.outline_size = 0
		l.modulate = ink
		l.shaded = true
		l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		l.position = Vector3(0.0, -0.0205 if i == 0 else 0.0205, 0.006)
		if labels.size() == 3 and i == 1:
			l.position = Vector3(-0.0175, 0.0, 0.006)
		node.add_child(l)


func _add_lettering(panel: Node3D, node: Node3D, r: Dictionary) -> void:
	if r["type"] == "pull_handle":
		return # Cable handles retain their source-positioned bank captions.
	if parse_params(r["params"]).has("z_mm"):
		return # Standoff-mounted hardware wears the legend printed on its bank art.
	if r["type"] == "gauge" and str(node.get("face_style")) == "vertical":
		return # Vertical instruments carry their caption on the face.
	if r["type"] == "switch_breaker" and str(node.get("face_style")) == "overhead":
		return # The bank's batched ink prints group legends and TCA numerals.
	if r["panel"] == "OverheadPanel" and r["type"] == "rotary":
		return # DC-DC CONV and its detents are printed in the bank's inverted ink.
	if r["label"] == "" or r["type"] in ["lamp", "flag", "telelight_indicator", "telelight_switch"]:
		return
	if r["type"] == "pushbutton" and bool(node.get("face_legend")):
		return # Legend is printed on the cap.
	var side: bool = CabinSideEquipment.SIDE_PANELS.has(r["panel"])
	var pedestal: bool = r["panel"] == "Pedestal"
	var meter_selector: bool = r["id"] in ["MeterSel", "AmpSel"]
	var lower_wing: bool = r["id"] in ["TimerSetMin", "TimerSetSec", "IviFwdAft", "IviLeftRight", "IviDnUp"]
	var compact := side or pedestal or meter_selector or lower_wing
	var l := Label3D.new()
	l.name = r["id"] + "Label"
	l.pixel_size = (SIDE_LETTER_HEIGHT if compact else letter_height) / 64.0
	l.font_size = 64
	l.font = ThemeDB.fallback_font
	var width := 0.015 if meter_selector else _caption_width(r)
	l.text = _wrap_caption(r["label"], width / l.pixel_size, l.font, l.font_size)
	l.outline_size = 0
	l.modulate = _panel_ink(panel)
	l.set_meta("lettering_role", "panel_caption")
	l.set_meta("base_ink", l.modulate)
	l.set_meta("source_text", r["label"])
	l.set_meta("caption_width_m", width)
	# Printed ink receives the same lighting as the surrounding fascia.
	l.shaded = true
	l.double_sided = true
	l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	var below := 0.034 if r["type"] == "gauge" else 0.020
	if r["type"] == "pushbutton":
		below = 0.012 # 10 mm bezel half-height plus a 2 mm print gap.
	if r["type"] == "fdai":
		below = -0.088 # Above the protruding rim, away from the IVI case.
	if r["id"] == "TimerDir":
		below = -0.033 # Above the bat's projected throw.
	if r["id"] in ["TimerSetMin", "TimerSetSec"]:
		below = 0.017 # Keep the setting legends inside the lower lip.
	if r["type"] == "switch_breaker" and side:
		below = SWITCH_BREAKER_CAPTION_BELOW
	if r["type"] == "toggle" and side:
		below = SIDE_TOGGLE_CAPTION_BELOW
	if pedestal:
		# Estimated print offsets for the tapered pedestal. Keep the
		# power titles between the two rows of switch positions.
		if r["type"] == "toggle":
			_add_switch_legends(node, l.modulate)
			if int(node.get("positions")) == 3:
				below = -0.037
			else:
				below = -0.035 if node.position.y > 0.05 else 0.026
		if r["type"] == "rotary":
			below = 0.014 if int(node.get("positions")) == 5 else 0.018
		if r["type"] == "pushbutton":
			below = 0.014 # Clear the guard, including the hinge.
	# Captions clear both the panel and the thin equipment-group subplates.
	l.position = node.position + Vector3(0.0, -below, 0.006)
	# The two full-circle meter selectors sit only 18 mm from the
	# lower edge. Letter their sides and put each meter title above.
	if meter_selector:
		l.position = node.position + Vector3(0.026, 0.0055, 0.006)
	elif r["id"] in ["MainBusAmps", "MainBusVolts"]:
		l.position.y = node.position.y + 0.042
	elif r["type"] == "ivi":
		# Print the title in the free strip between the bottom direction
		# lamps, above the dark housing surface rather than coplanar.
		l.position = node.position + Vector3(0.0, -0.011, 0.0064)
		l.modulate = CabinMaterials.lettering_colour()
		l.set_meta("base_ink", l.modulate)
	elif lower_wing and r["type"] == "toggle":
		l.position = node.position + Vector3(-0.013, -0.012, 0.006)
	panel.add_child(l)


func _caption_width(row: Dictionary) -> float:
	if row["id"] == "TimerDir":
		# UP/DOWN is a single word. The two-line timer title leaves 8 mm
		# to the nearest glyph here despite the small centre pitch.
		return 0.030
	var width := 0.054
	if CabinSideEquipment.SIDE_PANELS.has(row.get("panel", "")):
		return _side_caption_width(row)
	match row["type"]:
		"gauge": width = 0.066
		"fdai": width = 0.100
		"clock", "numeric": width = 0.070
		"pushbutton": width = 0.042
	# Nearby controls in the same row bound the label's horizontal footprint.
	# Keep physical letter size; wrap words rather than shrinking whole labels.
	for other in rows:
		if other["panel"] != row["panel"] or other["id"] == row["id"]:
			continue
		if absf(float(other["y_mm"]) - float(row["y_mm"])) > 25.0:
			continue
		var distance := absf(float(other["x_mm"]) - float(row["x_mm"])) / 1000.0
		if distance > 0.02:
			width = minf(width, distance - 0.006)
	return maxf(width, 0.028)


## Side panels (sheet scale, ~24 mm lever pitch): the caption keeps inside
## the gap to its nearest neighbour in the row, live or passive, the same
## rule the passive legends follow (CabinSideEquipment.legend_width).
func _side_caption_width(row: Dictionary) -> float:
	var x := float(row["x_mm"]) / 1000.0
	var y := float(row["y_mm"]) / 1000.0
	var neighbours := CabinSideEquipment.passive_row_x(row["panel"], y)
	for other in rows:
		if other["panel"] == row["panel"] and other["id"] != row["id"] and absf(float(other["y_mm"]) - float(row["y_mm"])) < 5.0:
			neighbours.append(float(other["x_mm"]) / 1000.0)
	# Lever legends keep to the lever pitch; toggles sit wider apart.
	var max_width := SIDE_TOGGLE_CAPTION_WIDTH if row["type"] == "toggle" else CabinSideEquipment.LEGEND_MAX_WIDTH
	return CabinSideEquipment.legend_width(x, neighbours, max_width)


static func _wrap_caption(text: String, width_px: float, font: Font, font_size: int) -> String:
	var lines := PackedStringArray()
	var current := ""
	for word in text.split(" ", false):
		var candidate := word if current == "" else current + " " + word
		if current != "" and font.get_string_size(candidate, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > width_px:
			lines.append(current)
			current = word
		else:
			current = candidate
	if current != "":
		lines.append(current)
	return "\n".join(lines)
