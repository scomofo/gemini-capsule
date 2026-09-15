## Two-colour Gemini sequence telelight without an integral push switch.
## Channel values: 0 dark, 1 amber cue, 2 green confirmation.
extends Node3D

@export var channel: String = ""
@export var label: String = ""
@export var amber_colour: Color = Color(1.0, 0.55, 0.08)
@export var green_colour: Color = Color(0.15, 1.0, 0.25)
@export var test_channel: String = "ctl.seq.lights_test"
@export var amber_test_enabled: bool = true
@export var brightness_channel: String = "ctl.seq.lights_bright"
## Optional bool feeds. Installed rows use main-bus power until the separate
## CB6-1/CB6-2 faces/circuits are implemented. Empty supports standalone scenes.
@export var power_channel: String = ""
@export var test_power_channel: String = ""

const BRIGHT_EMISSION := 3.0
## Estimated presentation ratio, not measured historical lamp photometry.
const DIM_EMISSION_RATIO := 0.25

var state: int = 0
var _lamp_mat: StandardMaterial3D
var _legend: Label3D


func _ready() -> void:
	_lamp_mat = StandardMaterial3D.new()
	_lamp_mat.emission_enabled = true
	$Mesh.material_override = _lamp_mat
	_legend = add_face_legend($Mesh, $Mesh, label)
	if channel != "":
		Bus.subscribe(channel, _on_state)
	if test_channel != "":
		Bus.subscribe(test_channel, func(_v): _render_state())
	if brightness_channel != "":
		Bus.subscribe(brightness_channel, _on_brightness)
	if power_channel != "":
		Bus.subscribe(power_channel, _on_power)
	if test_power_channel != "" and test_power_channel != power_channel:
		Bus.subscribe(test_power_channel, _on_power)
	_render_state()


func _on_state(v: Variant) -> void:
	state = clampi(int(v), 0, 2)
	_render_state()


func _on_brightness(_v: Variant) -> void:
	_render_state()


func _on_power(_v: Variant) -> void:
	_render_state()


func _render_state() -> void:
	if _lamp_mat == null:
		return
	var shown := state if feed_powered(power_channel) else 0
	var test := int(Bus.get_value(test_channel, 1)) if test_channel != "" else 1
	# FAM IV Fig. 4-4: lamp-test power bypasses the normal DIM resistor.
	# Its separate feed may light a cap with the normal light breaker open;
	# a dead test feed cannot extinguish a valid normal indication.
	var testing := (test == 2 or (test == 0 and amber_test_enabled)) and feed_powered(test_power_channel)
	if testing and test == 0:
		shown = 1
	elif testing and test == 2:
		shown = 2
	var colour := amber_colour if shown == 1 else green_colour
	_lamp_mat.emission = colour
	_lamp_mat.emission_energy_multiplier = BRIGHT_EMISSION if testing else emission_for(shown, brightness_channel)
	_lamp_mat.albedo_color = colour if shown != 0 else Color(0.08, 0.08, 0.08)
	if _legend:
		_legend.modulate = legend_colour(shown)


## FAM IV 4-47: the installed SEQ LIGHTS control selects DIM or BRIGHT.
## Read the current command for every cue/test refresh, including checkpoint
## republishing; DIM changes light output without changing the cue's colour.
static func emission_for(shown: int, brightness_bus_channel: String) -> float:
	if shown == 0:
		return 0.0
	var setting := int(Bus.get_value(brightness_bus_channel, 1)) if brightness_bus_channel != "" else 1
	return BRIGHT_EMISSION * DIM_EMISSION_RATIO if setting == 0 else BRIGHT_EMISSION


static func feed_powered(channel_name: String) -> bool:
	return channel_name == "" or bool(Bus.get_value(channel_name, false))


## SC-4 Fig. 3-5 sheet 3 stacks the sequence legends on the cap itself.
## Keep the supplied inventory wording; only its whitespace is reformatted.
## Shared by the passive indicator and the momentary sequence switch.
static func add_face_legend(parent: Node3D, face: MeshInstance3D, text: String) -> Label3D:
	if text.strip_edges() == "":
		return null
	var legend := Label3D.new()
	legend.name = "FaceLegend"
	legend.text = "\n".join(text.split(" ", false))
	legend.font = ThemeDB.fallback_font
	legend.font_size = 64
	legend.line_spacing = 0
	legend.outline_size = 0
	legend.shaded = false
	legend.double_sided = false
	legend.no_depth_test = false
	legend.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var lines := legend.text.split("\n")
	var width := 0.0
	for line in lines:
		width = maxf(width, legend.font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, legend.font_size).x)
	var line_height := legend.font.get_height(legend.font_size)
	var bounds := face.mesh.get_aabb()
	# Two millimetres of clear border; cap each line at five millimetres.
	legend.pixel_size = minf(0.005 / line_height, minf(
		(bounds.size.x - 0.004) / maxf(width, 1.0),
		(bounds.size.y - 0.004) / maxf(line_height * lines.size(), 1.0)))
	var front := Transform3D(Basis.IDENTITY, Vector3(0, 0, bounds.end.z + 0.0003))
	legend.transform = front if parent == face else face.transform * front
	parent.add_child(legend)
	return legend


static func legend_colour(shown: int) -> Color:
	return Color(0.025, 0.025, 0.025) if shown != 0 else CabinMaterials.lettering_colour()
