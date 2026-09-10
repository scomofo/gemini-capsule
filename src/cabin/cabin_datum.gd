## Cabin geometry datum. Every dimension of the cabin blockout comes from
## here, so correcting a value against a drawing regenerates the cabin.
##
## Frame (Godot cabin frame): origin on the spacecraft longitudinal axis at
## the command pilot's eye station. -Z is toward the nose (the crew's line of
## sight), +Y is toward the hatches (the crew's "up"), +X is toward the
## pilot's (right) seat. The heat shield is behind the crew at +Z.
##
## Values are mixed-confidence: the whole-seat installation cant is sourced
## from SEDR 300 Vol I, while the remaining v0 dimensions are estimates from
## published overall dimensions and photographs. See reference/datum_sheet.md
## for source and confidence per row. Replace estimates with drawing values;
## do not tune them by eye.
class_name CabinDatum
extends Resource

## Panel plate definition. tilt_deg rotates about local X (positive leans the
## top of the plate back toward the crew); toe_deg rotates about Y (positive
## turns the plate's face toward +X, so a plate on the left wall facing the
## command pilot has toe_deg = +90).
## reachable marks plates the command pilot could touch from the seat.
const PANEL_FIELDS := ["name", "centre", "size", "tilt_deg", "toe_deg", "reachable"]

# --- pressure vessel (inner mould line), truncated cone on the Z axis ---
@export var aft_radius: float = 1.00          ## at the heat shield end, m
@export var forward_radius: float = 0.65      ## at the forward bulkhead, m
@export var aft_z: float = 0.70               ## heat-shield bulkhead station, m (behind crew)
@export var forward_z: float = -1.00          ## forward bulkhead station, m

# --- crew stations (command pilot, left seat; pilot is mirrored in X) ---
@export var seat_spacing: float = 0.84        ## seat centreline to centreline, m
@export var eye_point_cmd: Vector3 = Vector3(-0.42, 0.20, 0.0)
## SEDR 300 Vol I §III p. 3-3: each complete seat installation is canted
## 12 degrees outboard and 8 degrees forward for ejection separation/elevation.
## These orient the whole seat node. They are NOT the seat-back rake below.
@export var seat_outboard_cant_deg: float = 12.0
@export var seat_forward_cant_deg: float = 8.0
## [estimated] shoulder pivot in the seat-local frame, relative to the eye.
## It follows the sourced whole-seat cant so the reach harness stays attached
## to the seated body rather than silently remaining in the cabin frame.
@export var shoulder_offset: Vector3 = Vector3(0.10, -0.22, 0.18)
@export var reach: float = 0.85               ## straight arm plus lean, m
@export var seat_back_angle_deg: float = 12.0 ## [estimated] back rake within the seat-local frame
@export var seat_pan: Vector3 = Vector3(0.48, 0.10, 0.50)      ## w, thickness, depth
@export var seat_pan_centre: Vector3 = Vector3(0.0, -0.45, 0.10) ## relative to eye
@export var seat_back: Vector3 = Vector3(0.48, 0.75, 0.08)
@export var seat_back_centre: Vector3 = Vector3(0.0, -0.10, 0.36)

# --- hatches and windows (one per crew member, on the +Y side) ---
@export var hatch_size: Vector2 = Vector2(0.70, 1.20)        ## across, along
@export var hatch_centre_cmd: Vector3 = Vector3(-0.42, 0.72, -0.05)
@export var hatch_tilt_deg: float = 20.0      ## forward edge dips toward the nose
@export var hatch_open_deg: float = 0.0
@export var window_size: Vector2 = Vector2(0.28, 0.22)
@export var window_offset_along: float = -0.30 ## from hatch centre toward the nose

# --- panels: Array of Dictionaries with PANEL_FIELDS ---
@export var panels: Array[Dictionary] = [
	{"name": "LeftInstrumentPanel",  "centre": Vector3(-0.40, 0.20, -0.55), "size": Vector2(0.36, 0.40), "tilt_deg": 15.0, "toe_deg": 0.0,   "reachable": true},
	{"name": "LeftSwitchPanel",      "centre": Vector3(-0.20, -0.10, -0.53), "size": Vector2(0.18, 0.34), "tilt_deg": 15.0, "toe_deg": 0.0,   "reachable": true},
	{"name": "CentreInstrumentPanel","centre": Vector3(0.00, 0.16, -0.60),  "size": Vector2(0.36, 0.46), "tilt_deg": 15.0, "toe_deg": 0.0,   "reachable": true},
	{"name": "RightSwitchPanel",     "centre": Vector3(0.20, -0.10, -0.53), "size": Vector2(0.18, 0.34), "tilt_deg": 15.0, "toe_deg": 0.0,   "reachable": false},
	{"name": "RightInstrumentPanel", "centre": Vector3(0.40, 0.20, -0.55),  "size": Vector2(0.36, 0.40), "tilt_deg": 15.0, "toe_deg": 0.0,   "reachable": false},
	{"name": "OverheadPanel",        "centre": Vector3(0.00, 0.50, -0.30),  "size": Vector2(0.56, 0.28), "tilt_deg": 70.0, "toe_deg": 0.0,   "reachable": true},
	{"name": "Pedestal",             "centre": Vector3(0.00, -0.32, -0.30), "size": Vector2(0.30, 0.34), "tilt_deg": -55.0,"toe_deg": 0.0,   "reachable": true},
	{"name": "LeftConsole",          "centre": Vector3(-0.56, -0.30, -0.05),"size": Vector2(0.36, 0.18), "tilt_deg": -30.0,"toe_deg": 55.0,  "reachable": true},
	{"name": "RightConsole",         "centre": Vector3(0.56, -0.30, -0.05), "size": Vector2(0.36, 0.18), "tilt_deg": -30.0,"toe_deg": -55.0, "reachable": false},
	{"name": "LeftCircuitBreakerPanel", "centre": Vector3(-0.72, 0.06, 0.05), "size": Vector2(0.48, 0.30), "tilt_deg": 0.0, "toe_deg": 90.0,  "reachable": true},
	{"name": "RightCircuitBreakerPanel","centre": Vector3(0.72, 0.06, 0.05),  "size": Vector2(0.48, 0.30), "tilt_deg": 0.0, "toe_deg": -90.0, "reachable": false},
	{"name": "WaterManagementPanel", "centre": Vector3(0.70, -0.05, 0.35),  "size": Vector2(0.25, 0.25), "tilt_deg": 0.0,  "toe_deg": -90.0, "reachable": false},
]


## Inner radius of the pressure vessel at station z.
func radius_at(z: float) -> float:
	var t := (z - aft_z) / (forward_z - aft_z)
	return lerpf(aft_radius, forward_radius, clampf(t, 0.0, 1.0))


## Transform placing a plate for panel [param p]: plate lies in its local XY
## plane with +Z as the face normal, pointing toward the crew.
static func panel_transform(p: Dictionary) -> Transform3D:
	var basis := Basis(Vector3.UP, deg_to_rad(p["toe_deg"])) \
		* Basis(Vector3.RIGHT, deg_to_rad(p["tilt_deg"]))
	return Transform3D(basis, p["centre"])


## Whole-seat installation basis. [param side] is -1 for the command pilot
## (left) and +1 for the pilot (right). The seat-local +Y/ejection direction
## is tilted toward that seat's outboard side and toward cabin -Z (forward).
## The two published projected cants are represented as forward-about-X then
## outboard-about-Z; no claim is made that SEDR specifies a mechanical gimbal
## order for the seat structure.
func seat_installation_basis(side: float) -> Basis:
	assert(side == -1.0 or side == 1.0)
	var forward := Basis(Vector3.RIGHT, -deg_to_rad(seat_forward_cant_deg))
	var outboard := Basis(Vector3.BACK, -side * deg_to_rad(seat_outboard_cant_deg))
	return (outboard * forward).orthonormalized()


func shoulder_cmd() -> Vector3:
	return eye_point_cmd + seat_installation_basis(-1.0) * shoulder_offset


## Closest point on a panel plate (treated as a rectangle) to [param point].
static func closest_point_on_panel(p: Dictionary, point: Vector3) -> Vector3:
	var xf := panel_transform(p)
	var local := xf.affine_inverse() * point
	var half: Vector2 = p["size"] / 2.0
	local.x = clampf(local.x, -half.x, half.x)
	local.y = clampf(local.y, -half.y, half.y)
	local.z = 0.0
	return xf * local
