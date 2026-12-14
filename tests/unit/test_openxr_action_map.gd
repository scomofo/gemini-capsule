## The shipped OpenXR action map binds what the rig, the hand-controller
## input and the wrist menu rely on, for the primary headset (HTC Vive XR
## Elite: Vive Focus 3 controller profile) and the other PC VR profiles.
extends GutTest

const MAP := "res://openxr_action_map.tres"

var _profiles: Dictionary = {}   # profile path -> Array of [action, binding_path]


func before_all() -> void:
	var text := FileAccess.get_file_as_string(MAP)
	var actions := {}
	var re_action := RegEx.create_from_string("\\[sub_resource type=\"OpenXRAction\" id=\"(\\w+)\"\\]\\nresource_name = \"(\\w+)\"")
	for m in re_action.search_all(text):
		actions[m.get_string(1)] = m.get_string(2)
	var bindings := {}
	var re_b := RegEx.create_from_string("\\[sub_resource type=\"OpenXRIPBinding\" id=\"(\\w+)\"\\]\\naction = SubResource\\(\"(\\w+)\"\\)\\nbinding_path = \"([^\"]+)\"")
	for m in re_b.search_all(text):
		bindings[m.get_string(1)] = [actions.get(m.get_string(2), "?"), m.get_string(3)]
	var re_p := RegEx.create_from_string("interaction_profile_path = \"([^\"]+)\"\\nbindings = \\[([^\\]]*)\\]")
	var re_id := RegEx.create_from_string("SubResource\\(\"(OpenXRIPBinding_\\w+)\"\\)")
	for m in re_p.search_all(text):
		var rows := []
		for i in re_id.search_all(m.get_string(2)):
			rows.append(bindings.get(i.get_string(1), ["?", "?"]))
		_profiles[m.get_string(1)] = rows


func _has(profile: String, action: String, path_suffix: String) -> bool:
	for row in _profiles.get(profile, []):
		if row[0] == action and str(row[1]).ends_with(path_suffix):
			return true
	return false


func test_vive_focus3_profile_covers_the_rig() -> void:
	var p := "/interaction_profiles/htc/vive_focus3_controller"
	assert_true(_profiles.has(p), "Vive XR Elite / Focus 3 profile present")
	assert_true(_has(p, "by_button", "left/input/y/click"), "recentre on Y")
	assert_true(_has(p, "by_button", "right/input/b/click"), "recentre on B")
	assert_true(_has(p, "primary", "left/input/thumbstick"), "roll stick")
	assert_true(_has(p, "primary", "right/input/thumbstick"), "pitch/yaw stick")
	assert_true(_has(p, "trigger", "right/input/trigger/value"))
	assert_true(_has(p, "grip", "right/input/squeeze/click"))
	assert_true(_has(p, "menu_button", "left/input/menu/click"), "wrist menu toggle")
	assert_true(_has(p, "aim_pose", "left/input/aim/pose"))
	assert_true(_has(p, "palm_pose", "left/input/palm_ext/pose"))
	assert_true(_has(p, "haptic", "left/output/haptic"), "Haptics.ACTION pulses the left controller")
	assert_true(_has(p, "haptic", "right/output/haptic"), "and the right")


func test_other_pc_vr_profiles_keep_recentre_and_sticks() -> void:
	for p in ["/interaction_profiles/oculus/touch_controller", "/interaction_profiles/valve/index_controller",
			"/interaction_profiles/htc/vive_cosmos_controller", "/interaction_profiles/bytedance/pico4_controller"]:
		assert_true(_profiles.has(p), p)
		assert_true(_has(p, "by_button", "/click"), "%s: by_button" % p)
		assert_true(_has(p, "primary", "right/input/thumbstick"), "%s: right stick" % p)
		assert_true(_has(p, "menu_button", "/click"), "%s: menu" % p)
		assert_true(_has(p, Haptics.ACTION, "right/output/haptic"), "%s: haptics" % p)


func test_hand_tracking_extension_enabled_for_the_xr_elite() -> void:
	assert_true(bool(ProjectSettings.get_setting("xr/openxr/extensions/hand_tracking", false)))


func test_openxr_requests_seated_local_reference_space() -> void:
	# Godot 4.4.1 modules/openxr/openxr_api.cpp maps setting 0 to LOCAL,
	# 1 to STAGE. The runtime PlayAreaMode enum has different values.
	assert_eq(int(ProjectSettings.get_setting("xr/openxr/reference_space", -1)), 0)
