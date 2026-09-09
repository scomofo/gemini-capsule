extends GutTest


func test_feet_round_trip() -> void:
	assert_almost_eq(Units.ft_to_m(Units.m_to_ft(123.456)), 123.456, 1e-9)


func test_heat_shield_diameter_90_inches() -> void:
	assert_almost_eq(Units.inch_to_m(90.0), 2.286, 1e-6)


func test_oams_attitude_thruster_25_lbf() -> void:
	assert_almost_eq(Units.lbf_to_n(25.0), 111.2055, 1e-3)


func test_cabin_pressure_5_psia() -> void:
	assert_almost_eq(Units.pa_to_psi(Units.psi_to_pa(5.1)), 5.1, 1e-9)


func test_temperature() -> void:
	assert_almost_eq(Units.k_to_f(273.15), 32.0, 1e-9)
	assert_almost_eq(Units.f_to_k(212.0), 373.15, 1e-9)


func test_mass_flow() -> void:
	# 100 N at 300 s Isp -> 0.034 kg/s
	assert_almost_eq(Units.mass_flow(100.0, 300.0), 100.0 / (300.0 * 9.80665), 1e-12)


func test_nautical_miles() -> void:
	assert_almost_eq(Units.m_to_nmi(1852.0 * 150.0), 150.0, 1e-9)
