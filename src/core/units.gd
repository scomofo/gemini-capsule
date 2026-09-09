## Unit conversions. Internal state is SI; the Gemini panels displayed
## Imperial units, so instruments convert at the point of display.
class_name Units
extends RefCounted

const FT_PER_M: float = 3.280839895013123
const NMI_IN_M: float = 1852.0
const LBF_IN_N: float = 4.4482216152605
const LBM_IN_KG: float = 0.45359237
const PSI_IN_PA: float = 6894.757293168
const G0: float = 9.80665  ## Standard gravity, m/s²
const INCH_IN_M: float = 0.0254


static func m_to_ft(m: float) -> float:
	return m * FT_PER_M


static func ft_to_m(ft: float) -> float:
	return ft / FT_PER_M


static func m_to_nmi(m: float) -> float:
	return m / NMI_IN_M


static func nmi_to_m(nmi: float) -> float:
	return nmi * NMI_IN_M


static func inch_to_m(inch: float) -> float:
	return inch * INCH_IN_M


static func m_to_inch(m: float) -> float:
	return m / INCH_IN_M


static func n_to_lbf(n: float) -> float:
	return n / LBF_IN_N


static func lbf_to_n(lbf: float) -> float:
	return lbf * LBF_IN_N


static func kg_to_lbm(kg: float) -> float:
	return kg / LBM_IN_KG


static func lbm_to_kg(lbm: float) -> float:
	return lbm * LBM_IN_KG


static func pa_to_psi(pa: float) -> float:
	return pa / PSI_IN_PA


static func psi_to_pa(psi: float) -> float:
	return psi * PSI_IN_PA


static func k_to_f(k: float) -> float:
	return (k - 273.15) * 1.8 + 32.0


static func f_to_k(f: float) -> float:
	return (f - 32.0) / 1.8 + 273.15


static func mps2_to_g(a: float) -> float:
	return a / G0


## Mass flow for a thruster: kg/s = thrust / (Isp · g0).
static func mass_flow(thrust_n: float, isp_s: float) -> float:
	return thrust_n / (isp_s * G0)


## Convert an SI value by a named conversion, for data-driven instruments.
## Names: "none", "m_to_ft", "m_to_nmi", "mps_to_fps", "pa_to_psi", "k_to_f",
## "n_to_lbf", "kg_to_lbm", "mps2_to_g", "rad_to_deg".
static func convert(value: float, kind: String) -> float:
	match kind:
		"m_to_ft": return m_to_ft(value)
		"m_to_nmi": return m_to_nmi(value)
		"mps_to_fps": return m_to_ft(value)
		"pa_to_psi": return pa_to_psi(value)
		"k_to_f": return k_to_f(value)
		"n_to_lbf": return n_to_lbf(value)
		"kg_to_lbm": return kg_to_lbm(value)
		"mps2_to_g": return mps2_to_g(value)
		"rad_to_deg": return rad_to_deg(value)
	return value
