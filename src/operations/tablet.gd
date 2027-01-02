## A controller ray or an optically tracked hand drives the desktop Controls.
extends Node

signal tracking_lost

const UI := preload("res://src/operations/kit.gd")
const SIZE := Vector2i(1160, 760)
const WIDTH := 0.94
const DIST := 0.91
const LOSS_TIMEOUT := 4.0
var viewport := SubViewport.new()
var display := MeshInstance3D.new()
var hand: XRController3D
var cursor: ColorRect
var down := false
var last := Vector2.ZERO
var scroll_in := 0.0
var _tracked: TrackedHand
var _hand_nav: VBoxContainer
var _lost: Label
var _lost_for := 0.0
var _optical := false
var _armed := false
var _dragging_range := false


func setup(main: Node) -> SubViewport:
	hand = main._rig.get_node("RightHand")
	_tracked = main._rig.get_node_or_null("TrackedRightHand") as TrackedHand
	viewport.size = SIZE
	viewport.gui_embed_subwindows = true
	viewport.disable_3d = true
	add_child(viewport)
	var quad := QuadMesh.new()
	quad.size = Vector2(SIZE) * WIDTH / SIZE.x
	display.mesh = quad
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = viewport.get_texture()
	mat.no_depth_test = true
	mat.render_priority = 125
	display.material_override = mat
	display.position.z = -DIST
	main._guide.camera.add_child(display)
	var layer := CanvasLayer.new()
	# Godot draws embedded option menus at layer 1024. Keep the ray tip
	# visible over them because there is no OS mouse cursor on the tablet.
	layer.layer = 1025
	viewport.add_child(layer)
	_lost = UI.line(layer, "", 18, UI.AMBER, false)
	_lost.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lost.size = Vector2(SIZE.x, 32)
	_lost.position.y = SIZE.y - 45
	_lost.add_theme_constant_override("outline_size", 6)
	_lost.add_theme_color_override("font_outline_color", Color("0c171f"))
	cursor = ColorRect.new()
	cursor.color = Color("ffcb76")
	cursor.size = Vector2(11, 11)
	cursor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(cursor)
	set_open(false)
	return viewport


## Optical users have no thumbstick. Keep the controls clear of the page
## contents, including sliders and charts that also support pinch-drag.
func attach_scroll(rail: VBoxContainer, scroll: ScrollContainer) -> void:
	_hand_nav = VBoxContainer.new()
	rail.add_child(_hand_nav)
	_hand_nav.hide()
	UI.line(_hand_nav, "Point and pinch", 15, UI.MINT)
	UI.button(_hand_nav, "Page up", _scroll_page.bind(scroll, -1))
	UI.button(_hand_nav, "Page down", _scroll_page.bind(scroll, 1))


func _scroll_page(scroll: ScrollContainer, direction: int) -> void:
	scroll.scroll_vertical += direction * roundi(scroll.size.y * 0.75)


func _exit_tree() -> void:
	if is_instance_valid(display):
		display.queue_free()


func set_open(value: bool) -> void:
	_cancel_press()
	_lost_for = 0.0
	_lost.hide()
	display.visible = value
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if value else SubViewport.UPDATE_DISABLED
	set_process(value)


func _cancel_press() -> void:
	# A missing pose is not a click on the last hovered control. Require an
	# open pinch/trigger after opening the menu or switching input sources.
	_armed = false
	cursor.hide()
	if down:
		down = false
		# Buttons track the last mouse motion for release. A slider would
		# interpret that same motion as a drag to its lower stop.
		if _dragging_range:
			_click(last, MOUSE_BUTTON_LEFT, false)
		else:
			var exit := InputEventMouseMotion.new()
			exit.position = Vector2(-50, -50)
			exit.global_position = exit.position
			exit.relative = exit.position - last
			viewport.push_input(exit, true)
			_click(exit.position, MOUSE_BUTTON_LEFT, false)
		_dragging_range = false


func _click(pos: Vector2, key: MouseButton, pressed: bool) -> void:
	var button := InputEventMouseButton.new()
	button.button_index = key
	button.pressed = pressed
	button.position = pos
	button.global_position = pos
	viewport.push_input(button, true)


func _can_point() -> bool:
	if _tracked == null or not _tracked.has_palm():
		return false
	var t := XRServer.get_tracker(_tracked.tracker_name()) as XRHandTracker
	return TrackedHand._joint_valid(t, XRHandTracker.HAND_JOINT_WRIST) \
			and TrackedHand._joint_valid(t, XRHandTracker.HAND_JOINT_INDEX_FINGER_PHALANX_PROXIMAL)


func _process(dt: float) -> void:
	scroll_in -= dt
	var optical := _can_point()
	var origin: Vector3
	var direction: Vector3
	if optical:
		var ray := _tracked.pointing_ray()
		var local := display.global_transform.affine_inverse() * _tracked.global_transform
		origin = local * ray[0]
		direction = local.basis * ray[1]
	elif hand.get_is_active() and hand.get_has_tracking_data():
		var ray := display.global_transform.affine_inverse() * hand.global_transform
		origin = ray.origin
		direction = -ray.basis.z
	if direction.is_zero_approx():
		_cancel_press()
		_lost_for += dt
		_lost.visible = _lost_for > 0.5
		_lost.text = "Right hand lost   ·   Returning to cockpit in %d s" % ceili(maxf(0, LOSS_TIMEOUT - _lost_for))
		if _lost_for >= LOSS_TIMEOUT:
			tracking_lost.emit()
		return
	_lost_for = 0.0
	_lost.hide()
	if optical != _optical:
		_cancel_press()
		_optical = optical
		if _hand_nav:
			_hand_nav.visible = optical
	var hit = Plane(Vector3.BACK, 0).intersects_ray(origin, direction) if direction.z < 0 else null
	if hit == null or (optical and _tracked.fist):
		_cancel_press()
		return
	var p := Vector2(SIZE) * 0.5 + Vector2(hit.x, -hit.y) * SIZE.x / WIDTH
	if not Rect2(Vector2.ZERO, Vector2(SIZE)).has_point(p):
		_cancel_press()
		return
	cursor.show()
	cursor.position = p - cursor.size * 0.5
	var ev := InputEventMouseMotion.new()
	ev.position = p
	ev.global_position = p
	ev.relative = p - last
	ev.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	viewport.push_input(ev, true)
	last = p
	var trigger: bool
	if optical:
		trigger = _tracked.pinch_distance() < (TrackedHand.PINCH_ON_M if _armed and not down else TrackedHand.PINCH_OFF_M)
	else:
		trigger = hand.get_float("trigger") > (0.65 if _armed and not down else 0.2)
		var v := hand.get_vector2("primary").y
		if absf(v) > 0.55 and scroll_in <= 0:
			_click(p, MOUSE_BUTTON_WHEEL_UP if v > 0 else MOUSE_BUTTON_WHEEL_DOWN, true)
			scroll_in = 0.09
	if not trigger:
		_armed = true
	if _armed and trigger != down:
		down = trigger
		_dragging_range = down and viewport.gui_get_hovered_control() is Range
		_click(p, MOUSE_BUTTON_LEFT, down)
