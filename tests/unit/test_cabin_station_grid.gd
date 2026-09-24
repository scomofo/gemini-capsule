## The cabin frame against SEDR 300 Fig. 2-4 (CabinStations): the two
## independent station registrations agree, and every panel face lies inside
## the spacecraft's outer mould line at its station. The OML is an outer
## bound only; the pressure vessel wall is inboard of it.
extends GutTest


func test_the_two_station_registrations_agree() -> void:
	var d := CabinDatum.new()
	var from_aft := CabinStations.CONE_AFT_STATION_IN + d.aft_z / CabinStations.METRES_PER_INCH
	var window_z: float = d.hatch_centre_cmd.z \
		+ (Basis(Vector3.RIGHT, -deg_to_rad(d.hatch_tilt_deg)) * Vector3(0, 0, d.window_offset_along)).z
	var from_window := CabinStations.WINDOW_STATION_IN + window_z / CabinStations.METRES_PER_INCH
	assert_almost_eq(from_aft, from_window, 2.0,
		"aft bulkhead at Z108.00 and window at Z149.15 put the eye station within the figure's 2 in")
	assert_almost_eq(CabinStations.EYE_STATION_IN, (from_aft + from_window) / 2.0, 0.1)
	assert_almost_eq(CabinStations.station(d.aft_z), CabinStations.CONE_AFT_STATION_IN, 0.3)


func test_the_oml_cone_matches_the_sourced_envelope() -> void:
	# 52-00103 Rev B: 90.00 in heat shield at Z103.44; the figure's cone
	# starts just forward of it.
	assert_almost_eq(CabinStations.oml_radius(CabinStations.CONE_AFT_STATION_IN), 45.0 * 0.0254, 0.03)
	var drop := CabinStations.oml_radius(110.0) - CabinStations.oml_radius(170.0)
	assert_almost_eq(rad_to_deg(atan(drop / (60.0 * 0.0254))), 20.5, 0.5)


func test_the_pressure_vessel_lies_inside_the_outer_mould_line() -> void:
	var d := CabinDatum.new()
	assert_almost_eq(CabinStations.station(d.forward_z), CabinStations.CONE_FORWARD_STATION_IN, 0.3,
		"the forward bulkhead ends at the cabin section's forward end")
	for i in 11:
		var z := lerpf(d.aft_z, d.forward_z, i / 10.0)
		var clearance := CabinStations.oml_radius(CabinStations.station(z)) - d.radius_at(z)
		assert_almost_eq(clearance, CabinStations.VESSEL_OML_INSET, 0.003,
			"vessel wall %.3f m inside the OML at Z%.1f" % [clearance, CabinStations.station(z)])


func test_every_panel_face_is_inside_the_outer_mould_line() -> void:
	var d := CabinDatum.new()
	var failures: Array[String] = []
	for p in d.panels:
		var xf := CabinDatum.panel_transform(p)
		for v in CabinPanelStructure.outline(p):
			var corner: Vector3 = xf * Vector3(v.x, v.y, 0.0)
			var margin := CabinStations.oml_margin(corner)
			if margin <= 0.0:
				failures.append("%s corner %s is %.3f m outside the OML at Z%.1f" % [
					p["name"], corner, -margin, CabinStations.station(corner.z)])
	assert_eq(failures, [] as Array[String])
