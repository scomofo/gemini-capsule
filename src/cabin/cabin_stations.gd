## The cabin frame registered to the spacecraft Z stations of SEDR 300 Vol. I
## Fig. 2-4 (Stations Diagram), and the conical outer mould line (OML) the
## figure draws. Measured by tools/measure_sedr_stations.py; see
## reference/datum_sheet.md, "SEDR 300 Fig. 2-4 stations".
##
## Fig. 2-4 is a diagram, not a scale drawing: stations carry about +/-2 in
## (5 cm) and OML radii about +/-3 cm. The OML bounds the pressure vessel and
## everything inside it from outside; it is not the vessel wall, which sits
## inboard of it by structure, insulation and the equipment bays.
class_name CabinStations
extends RefCounted

const METRES_PER_INCH := 0.0254
## Eye station, the mean of two independent registrations that agree to
## 0.5 in: the model's aft bulkhead (aft_z) at the start of the cone,
## Z108.00, gives Z135.56; the model's window reference at the drawn window
## station, Z149.15, gives Z136.08. [derived]
const EYE_STATION_IN := 135.8
const CONE_AFT_STATION_IN := 108.00
const WINDOW_STATION_IN := 149.15
## Cabin section forward end (R&R / RCS joint), 52-00103 Rev B.
const CONE_FORWARD_STATION_IN := 173.97
## OML cone: radius at Z110 and its decrease per inch forward (half-angle
## 20.5 deg), radii calibrated on the 90.00 in heat shield. [derived]
const OML_RADIUS_AT_Z110 := 1.107
const OML_DR_PER_IN := 0.00951
## How far CabinDatum's pressure-vessel cone sits inside the OML. Not
## sourced: the smallest inset that keeps the panels (1.5-3 cm from the OML
## at the wings and side banks) inside the vessel. [estimated]
const VESSEL_OML_INSET := 0.01


## Z station (inches) of cabin-frame z (metres, -Z toward the nose).
static func station(z: float) -> float:
	return EYE_STATION_IN - z / METRES_PER_INCH


## Cabin-frame z of a Z station.
static func cabin_z(station_in: float) -> float:
	return (EYE_STATION_IN - station_in) * METRES_PER_INCH


## OML radius (m) at a station on the cabin cone, Z108.00 to Z173.97.
static func oml_radius(station_in: float) -> float:
	return OML_RADIUS_AT_Z110 - OML_DR_PER_IN * (station_in - 110.0)


## Radial clearance (m) from a cabin-frame point to the OML at its station;
## negative is outside the spacecraft.
static func oml_margin(point: Vector3) -> float:
	return oml_radius(station(point.z)) - Vector2(point.x, point.y).length()
