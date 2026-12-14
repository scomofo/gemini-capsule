## M5A: shared role materials with a provenance record each, the blockout
## uses them (one instance per role, QA tint off by default), and every
## mission event has a sound or is deliberately silent.
extends GutTest

const CABIN := preload("res://scenes/cabin/cabin_blockout.tscn")
const AUDIO := preload("res://src/presentation/audio_director.gd")
const MISSION := "res://assets/data/missions/gemini_4/mission.json"


func before_each() -> void:
	Bus.reset()
	SimClock.reset()


func test_delivered_roles_use_the_measured_maps_when_present() -> void:
	# The delivered maps are Git LFS objects. Where they are checked out the
	# material must use them; where they are not it must keep its estimated
	# colour rather than failing to build, so this asserts the branch that
	# actually applies rather than assuming one.
	for role in CabinMaterials.DELIVERED:
		var m := CabinMaterials.get_material(role) as StandardMaterial3D
		assert_not_null(m, role)
		if CabinMaterials.delivered(role):
			assert_not_null(m.albedo_texture, "%s: delivered albedo map" % role)
			assert_not_null(m.roughness_texture, "%s: delivered roughness map" % role)
			assert_not_null(m.normal_texture, "%s: delivered normal map" % role)
			# A tint would multiply the measured albedo back down.
			assert_almost_eq(m.albedo_color.r, 1.0, 1e-6, "%s: albedo must not tint the map" % role)
			assert_almost_eq(m.roughness, 1.0, 1e-6, "%s: roughness scalar must not scale the map" % role)
		else:
			assert_null(m.albedo_texture, "%s: no map without the LFS object" % role)
			assert_true(m.albedo_color.r < 1.0, "%s: keeps its estimated colour" % role)


func test_every_role_has_provenance_and_a_material() -> void:
	for role in CabinMaterials.roles():
		var p: Dictionary = CabinMaterials.PROVENANCE[role]
		assert_true(p.has("basis") and str(p["basis"]).length() > 20, "%s: basis" % role)
		assert_true(p["confidence"] in ["estimated", "sourced", "measured", "qa_only"], "%s: confidence tag" % role)
		var m := CabinMaterials.get_material(role)
		assert_not_null(m, role)
		assert_true(m == CabinMaterials.get_material(role), "%s: one shared instance" % role)
	var unknown := CabinMaterials.get_material("no_such_role") as StandardMaterial3D
	assert_almost_eq(unknown.albedo_color.r, 1.0, 1e-6, "unknown role is loud magenta")
	var cover := CabinMaterials.get_material("instrument_glass") as StandardMaterial3D
	assert_almost_eq(cover.metallic_specular, 0.7, 1e-6, "instrument cover uses Godot 4 specular")


func test_delivered_soft_goods_are_used_by_both_installed_seats() -> void:
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	for role in ["seat_covering", "restraint_webbing"]:
		assert_true(CabinMaterials.delivered(role), role + ": real PNGs must import")
		var material := CabinMaterials.get_material(role) as StandardMaterial3D
		assert_true(material.uv1_triplanar, role + ": procedural mesh has no authored UVs")
		assert_false(material.uv1_world_triplanar, role + ": projection follows the seat")
		for seat in ["CommandPilotSeat", "PilotSeat"]:
			var mesh: Mesh = cabin.get_node(seat + "/InstalledStructure").mesh
			var found := false
			for surface in mesh.get_surface_count():
				if mesh.surface_get_material(surface) == material:
					found = true
			assert_true(found, seat + ": " + role + " is installed, not merely registered")


func test_blockout_shares_role_materials_and_ships_without_qa_tint() -> void:
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	var panel_mat := CabinMaterials.get_material("panel_face")
	for p in cabin.datum.panels:
		var mi := cabin.panel_mesh(p["name"]) as MeshInstance3D
		assert_true(mi.material_override == panel_mat, "%s uses the shared panel material" % p["name"])
	assert_true((cabin.get_node("CommandPilotSeat/Pan") as MeshInstance3D).material_override == CabinMaterials.get_material("seat"))
	var glass_l := (cabin.get_node("HatchL/Plate/Window") as MeshInstance3D).material_override
	var glass_r := (cabin.get_node("HatchR/Plate/Window") as MeshInstance3D).material_override
	assert_true(glass_l != glass_r, "each pane tints independently")
	assert_true(glass_l is ShaderMaterial, "window is the dielectric shader, not a tinted quad")
	assert_true(glass_r is ShaderMaterial)
	assert_almost_eq(float((glass_l as ShaderMaterial).get_shader_parameter("ior")), 1.52, 1e-6)
	assert_almost_eq(float((glass_l as ShaderMaterial).get_shader_parameter("transmission")), 0.92, 1e-6)
	assert_almost_eq(float((glass_l as ShaderMaterial).get_shader_parameter("surface_roughness")), 0.01, 1e-6)


func test_qa_reach_tint_is_opt_in() -> void:
	var cabin: Node3D = CABIN.instantiate()
	cabin.qa_reach_tint = true
	add_child_autofree(cabin)
	var tinted := 0
	for p in cabin.datum.panels:
		if not p["reachable"]:
			var mi := cabin.panel_mesh(p["name"]) as MeshInstance3D
			if mi.material_override == CabinMaterials.get_material("panel_unreachable"):
				tinted += 1
	assert_gt(tinted, 0, "pilot-side plates tinted when asked")


func test_every_mission_event_has_a_sound_or_is_listed_silent() -> void:
	var f := FileAccess.open(MISSION, FileAccess.READ)
	var d: Dictionary = JSON.parse_string(f.get_as_text())
	var ids := {}
	for ph in d["phases"]:
		var spec = d["phases"][ph]
		if not spec is Dictionary:
			continue
		for id in spec.get("events", {}):
			ids[id] = true
		for id in spec.get("events_on_control", {}):
			ids[id] = true
		var on = spec.get("on", null)
		if on is Dictionary and on.has("event"):
			ids[on["event"]] = true
	assert_gt(ids.size(), 8)
	var a: Node = add_child_autofree(AUDIO.new())
	for id in ids:
		var covered: bool = a.EVENT_SOUNDS.has(id) or a.SILENT_EVENTS.has(id)
		assert_true(covered, "mission event %s has no sound and is not listed silent" % id)
	# Retro ignition now sounds, once per motor.
	Bus.set_value("mission.event.retro_1", true)
	Bus.set_value("mission.event.retro_1", true)
	Bus.set_value("mission.event.retro_3", true)
	assert_eq(Bus.get_value("audio.events").get("retro", 0), 2)


func test_fan_and_breath_layers() -> void:
	var a: Node = add_child_autofree(AUDIO.new())
	a._process(0.016)
	assert_almost_eq(Bus.get_value("audio.fan_gain"), 0.0, 1e-9)
	Bus.set_value("elec.load.suit_fan.powered", true)
	a._process(0.016)
	assert_gt(Bus.get_value("audio.fan_gain"), 0.0, "suit fan hum follows the load")
	Bus.set_value("mission.phase", "orbit_coast")
	Bus.set_value("dyn.accel_g", 6.0)
	a._process(0.016)
	assert_almost_eq(Bus.get_value("audio.breath_gain"), 0.0, 1e-9, "no breathing layer outside launch/entry")
	Bus.set_value("mission.phase", "entry")
	a._process(0.016)
	assert_gt(Bus.get_value("audio.breath_gain"), 0.5)
	Bus.set_value("dyn.accel_g", 1.0)
	a._process(0.016)
	assert_almost_eq(Bus.get_value("audio.breath_gain"), 0.0, 1e-9)
