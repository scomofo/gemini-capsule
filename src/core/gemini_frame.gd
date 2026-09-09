## Conversion between the legacy Gemini documentation coordinate system and
## the simulator body frame (docs/GEMINI_COORDINATE_MAPPING.md).
##
## Legacy Gemini structural axes (left-handed, inches): +X starboard,
## +Y zenith (toward the crew's heads), +Z forward, origin 13.44 in aft of
## the launch-vehicle/spacecraft mating plane (NESC-IB-22-05 App. B).
##
## Simulator body axes (right-handed, metres): +X nose, +Y starboard,
## +Z crew-down (heat-shield direction).
##
## The simulator body origin is defined as the legacy origin itself
## (reference/datum_sheet.md "Body origin"), so the conversion is a pure
## axis permutation and unit change with no translation:
##   x_body =  z_legacy,  y_body =  x_legacy,  z_body = -y_legacy
class_name GeminiFrame
extends RefCounted

## Station (legacy Z, inches) of the launch-vehicle/spacecraft mating plane.
const MATING_PLANE_LEGACY_Z_IN: float = 13.44


static func legacy_in_to_body_m(legacy_in: Vector3) -> Vector3:
	return Vector3(legacy_in.z, legacy_in.x, -legacy_in.y) * Units.INCH_IN_M


static func body_m_to_legacy_in(body_m: Vector3) -> Vector3:
	var b := body_m / Units.INCH_IN_M
	return Vector3(b.y, -b.z, b.x)


## Body X (m) of a legacy station, for placing structure by station number.
static func station_in_to_body_x_m(station_in: float) -> float:
	return station_in * Units.INCH_IN_M
