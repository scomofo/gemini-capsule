## Shared visual language for the operations console.
extends RefCounted

const MINT := Color("77dfbc")
const AMBER := Color("ffcb76")
const TEXT := Color("eef4f8")
const DIM := Color("aac0cf")
const BLUE := Color("82c9fc")


static func surface(bg: Color, edge := Color.TRANSPARENT, pad := 12) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(7)
	s.border_color = edge
	s.set_border_width_all(1)
	s.set_content_margin_all(pad)
	return s


static func theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 16
	for kind in ["Button", "OptionButton", "LineEdit"]:
		for st in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
			var focus: bool = st == "focus"
			var bg := Color("192e3c")
			if st == "hover": bg = Color("274657")
			if st == "disabled": bg = Color("12212b")
			if st in ["pressed", "hover_pressed"]: bg = Color("195049")
			t.set_stylebox(st, kind, surface(Color.TRANSPARENT if focus else bg, MINT if focus else Color("305060"), 9))
		t.set_color("font_color", kind, TEXT)
		t.set_color("font_pressed_color", kind, MINT)
		t.set_color("font_focus_color", kind, MINT)
	t.set_color("font_color", "Label", TEXT)
	t.set_constant("separation", "VBoxContainer", 10)
	t.set_constant("separation", "HBoxContainer", 8)
	return t


static func line(parent: Node, text := "", size := 16, colour := TEXT, wrap := true) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", colour)
	l.add_theme_font_size_override("font_size", size)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(l)
	return l


static func button(parent: Node, text: String, fn: Callable, expand := false) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.y = 40
	if expand:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(fn)
	parent.add_child(b)
	return b


static func row(parent: Node) -> HBoxContainer:
	var r := HBoxContainer.new()
	parent.add_child(r)
	return r


static func flow(parent: Node) -> HFlowContainer:
	var r := HFlowContainer.new()
	r.add_theme_constant_override("h_separation", 7)
	r.add_theme_constant_override("v_separation", 7)
	parent.add_child(r)
	return r


static func card(parent: Node) -> VBoxContainer:
	var c := PanelContainer.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.add_theme_stylebox_override("panel", surface(Color("122430"), Color("254353"), 15))
	parent.add_child(c)
	var box := VBoxContainer.new()
	c.add_child(box)
	return box


static func choice(parent: Node, labels: Array, fn: Callable) -> OptionButton:
	var b := OptionButton.new()
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.fit_to_longest_item = false
	b.clip_text = true
	b.custom_minimum_size = Vector2(135, 40)
	for item in labels:
		b.add_item(str(item))
	b.item_selected.connect(fn)
	parent.add_child(b)
	return b


static func clear(parent: Node) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()
