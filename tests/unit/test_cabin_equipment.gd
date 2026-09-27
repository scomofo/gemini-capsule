## Equipment is physically fitted to the native faces and stays distinct from
## operational inventory. Existing panorama tests check all operational rays.
extends GutTest

const CABIN := preload("res://scenes/cabin/cabin_blockout.tscn")


func test_passive_equipment_fits_actual_faces_and_adds_no_interactions() -> void:
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	for panel_name in ["CentreInstrumentPanel", "RightInstrumentPanel"]:
		var panel: Dictionary
		for p in cabin.datum.panels:
			if p["name"] == panel_name:
				panel = p
		var mount: Node3D = cabin.panel_node(panel_name)
		var detail: Node3D = mount.get_node("CentreEquipment" if panel_name.begins_with("Centre") else "RightEquipment")
		assert_true(detail.get_meta("visual_only", false), "passive equipment must be explicitly classified")
		assert_eq(detail.find_children("*", "CollisionObject3D", true, false).size(), 0, "unimplemented hardware has no false input targets")
		var meshes: Array[Node] = detail.find_children("*", "MeshInstance3D", true, false)
		if detail is MeshInstance3D:
			meshes.append(detail)
		var escaped := 0
		var triangles := 0
		for mesh: MeshInstance3D in meshes:
			var points := mesh.mesh.get_faces()
			triangles += points.size() / 3
			for point in points:
				var local: Vector3 = mount.to_local(mesh.to_global(point))
				if not CabinPanelStructure.contains(panel, Vector2(local.x, local.y)):
					escaped += 1
		assert_eq(escaped, 0, panel_name + ": equipment edges remain on the actual silhouette")
		assert_gt(triangles, 100, "probe must inspect actual equipment faces")
		# Centre lamp barrels, formed case rims and fasteners now use real
		# relief. Keep a separate explicit budget for each equipment batch.
		var budget := 9000 if panel_name == "CentreInstrumentPanel" else 6000
		assert_lt(triangles, budget, "static detail has a bounded geometry budget")


func test_live_proxy_retains_data_binding_inside_passive_equipment() -> void:
	Bus.reset()
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	var layout := CockpitLayout.load_default()
	var built := layout.build(cabin)
	# CB8-14 plus the 19 protected sequence-feed breakers joined the 106
	# existing controls in the prior systems slices; passive art adds none.
	assert_eq(built.size(), 155, "mapped hardware; the nine BEACON / TM / TAPE bank toggles are drawn (inert); the CABIN FAN breaker is live; the LIGHTS ATT IND and OAMS CNTL PROP breakers are live; the DC-DC CONV selector and breaker are live; the RE-ENT BANK and BLACKOUT development helpers are retired; SEC GUIDANCE, JETT FAIRING and OAMS REG are drawn; the proxy pass added the AMPS selector, the pilot FDAI, both REF/MODE pairs and the IVI with its rockers, and retired PITCH RATE and the three delta-V readouts; DESCENT FT/SEC took the PITCH RATE spot; the PLATFORM selector replaced the PLATFORM and RETRO ATT ALIGN toggles; ATT IND and AUDIO & UHF T/R 1/2 took their drawn left-panel switches; the right panel adds the pilot ATT IND and AC POWER for the PLATFORM breaker; CONTROL POWER OAMS / RCS A / RCS B and PROPELLANT OAMS replace ACE POWER and ATT CONTROL SOURCE; the COMPUTER, INSTR and SEQ stand-in breakers are retired; the SUIT FAN selector and SUIT FANS 2 breaker are added; the PLATFORM RESET button and ACC / ATT lamps are drawn")
	var quantity: Node3D = built["OamsQty"]
	assert_eq(quantity.channel, "prop.oams.qty_pct")
	assert_eq(quantity.face_style, "vertical")
	Bus.set_value("elec.bus.main.volts", 28.0)
	Bus.set_value("prop.oams.qty_pct", 75.0)
	assert_almost_eq(quantity.value, 75.0, 0.00001)
	assert_almost_eq(quantity.get_node("Needle").position.y, 0.026, 0.00001)
	assert_null(cabin.panel_node("CentreInstrumentPanel").get_node_or_null("OamsQtyLabel"), "linear face owns its readable caption")
	var uhf: Node3D = built["UhfSel"]
	assert_eq(uhf.channel, "ctl.comms.uhf.on")
	assert_eq(uhf.labels, PackedStringArray(["NO.1", "OFF", "NO.2"]), "SEDR sheet 3 UHF toggle")
	assert_eq(Bus.get_value("ctl.comms.uhf.on"), 0, "starts OFF")
	uhf.actuate(-1)
	assert_eq(Bus.get_value("ctl.comms.uhf.on"), 1, "NO.1 powers the UHF load")
	uhf.actuate(1)
	uhf.actuate(1)
	assert_eq(Bus.get_value("ctl.comms.uhf.on"), 2, "NO.2 powers it too")
