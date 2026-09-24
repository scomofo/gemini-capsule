## Cabin geometry datum. Every dimension of the cabin blockout comes from
## here, so correcting a value against a drawing regenerates the cabin.
##
## Frame (Godot cabin frame): origin on the spacecraft longitudinal axis at
## the command pilot's eye station. -Z is toward the nose (the crew's line of
## sight), +Y is toward the hatches (the crew's "up"), +X is toward the
## pilot's (right) seat. The heat shield is behind the crew at +Z.
##
## Values are v0 estimates from published overall dimensions and photographs;
## see reference/datum_sheet.md for source and confidence per row. Replace
## them with drawing values when available. The 2026-09-15 panorama pass
## explicitly records provisional photo-fit changes in datum_sheet.md.
class_name CabinDatum
extends Resource

## Panel plate definition. tilt_deg rotates about local X (positive leans the
## top of the plate back toward the crew); toe_deg rotates about local Y
## (positive turns the plate's face toward +X, so a plate on the left wall
## facing the command pilot has toe_deg = +90).
## Godot composition is Ry(toe) * Rx(tilt). That matches the owner matrices
## on plates with toe_deg == 0. Plates with both tilt and toe keep the Godot
## order; do not silently swap it to Rx * Ry.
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
## Shoulder pivot used for the reach test. The offset is [estimated] and
## lives in the reclined design frame: 0.30 m down the torso from the eye,
## so it moves with the seated body under both the installation cants and
## the research recline (see shoulder_cmd).
@export var shoulder_offset: Vector3 = Vector3(0.10, -0.30, -0.02)
## Reach radius from the shoulder pivot, m. Raised from 0.85 to 0.95 on
## 2026-09-12 by owner decision, to accommodate the 2026-09-11 owner panel
## planes: CentreInstrumentPanel sits 0.895 m from the shoulder and
## LeftInstrumentPanel 0.863 m, so the previous 0.85 m failed both.
##
## Read this honestly. 0.85 was an independent anthropometric estimate
## ("5th-95th percentile 1960s male reach with lean, suited"), which made
## test_reachable_panels_within_reach a real check: it asked whether the
## panel planes fell inside a reach envelope derived from somewhere else.
## This value is derived from the panel planes instead, so that test no
## longer validates them - it can only catch a plane moving farther than
## the ones already accepted. Restoring it as an independent check needs an
## anthropometric citation for the reach radius, which the project does not
## yet hold. [owner], citation pending.
@export var reach: float = 0.95
## Backrest angle versus the seat-local spine axis in the reclined design
## frame, NOT versus the thrust axis. Retained 12-deg owner working value.
## The 34-deg backrest-vs-thrust requirement (TN D-4031 Fig. 32, medium-high,
## NOT L0-closed) is implemented by seat_recline_deg below; do NOT set this
## field to 34, which would tilt the backrest 34 deg off the spine.
@export var seat_back_angle_deg: float = 12.0 ## backrest vs seat-local spine
## Whole-seat installation cant, SEDR 300 Vol. I §III Crew Seating p. 3-3
## (sourced, see datum_sheet.md): the seat's spine axis (foot-to-head, the
## ejection rail direction) leans 12 deg outboard and 8 deg toward the nose.
## Applied about the seat reference point, which is still the estimated eye
## point until the seat structural reference is sourced.
@export var seat_outboard_cant_deg: float = 12.0
@export var seat_forward_cant_deg: float = 8.0
## Whole-seat recline about the seat-local X axis, applied to the seat
## contents (pan, backrest, installed structure) inside the installation
## cants. Derived so the backrest lands 34 deg from the cabin Z (thrust)
## axis: with the 12-deg backrest-vs-spine offset and the 8-deg forward cant,
## sin(p + 4 deg) = cos(34 deg) gives p = 52 deg. The 34-deg requirement is
## the TN D-4031 Fig. 32 reading (medium-high, NOT L0-closed); this field
## graduates with Purdue 52-87155.
@export var seat_recline_deg: float = 52.0
@export var seat_pan: Vector3 = Vector3(0.48, 0.10, 0.50)      ## w, thickness, depth
## Pan centre in the pre-recline seat frame (seat-local, before installation
## cants). The blockout applies seat_recline_basis() to this point, which
## lands the installed pan at the D1 working estimate from the
## cabin-dimension research: eye-to-pan ΔY ≈ +0.43 m, ΔZ ≈ +0.65 m,
## assumption-dominated, ±0.10 m at minimum, NOT an L2 derivation. The
## sourced 12°/8° cants shift the installed pan about 0.15 m from the D1
## point; the robust finding is directional: the pan crosses to the forward
## side of the eye. Graduates via 52-87155.
@export var seat_pan_centre: Vector3 = Vector3(0.0, -0.777, -0.061) ## relative to eye
@export var seat_back: Vector3 = Vector3(0.48, 0.75, 0.08)
## Backrest centre in the pre-recline seat frame; the blockout applies
## seat_recline_basis(). In the reclined frame this sits on the 34-deg torso
## line from the pan, offset behind the torso: the D1 eye-to-pan vector puts
## the eye and the shoulder datum ON the torso line, but the physical
## backrest supports the back, a torso-depth behind. 0.375 m up the backrest
## (bottom at the seat bight) with the front surface 0.16 m behind the torso
## line ([estimated] anthropometry) keeps the cushion behind the crew's
## downward sight lines to the pedestal. [estimated], not a measurement.
@export var seat_back_centre: Vector3 = Vector3(0.0, -0.417, 0.164)

# --- hatches and windows (one per crew member, on the +Y side) ---
@export var hatch_size: Vector2 = Vector2(0.70, 1.20)        ## across, along
@export var hatch_centre_cmd: Vector3 = Vector3(-0.42, 0.72, -0.05)
@export var hatch_tilt_deg: float = 20.0      ## forward edge dips toward the nose
@export var hatch_open_deg: float = 0.0
## Inner/centre pane aperture: 14 x 8 in (0.356 x 0.203 m), horizontal major
## axis, approximately elliptical. TN D-3669 and NASA Ames (Oct 1968):
## "horizontal major axis of about 14 inches, and a vertical minor axis of
## about 8 inches" (L0 primary source).
@export var window_size: Vector2 = Vector2(0.356, 0.203)
## Window pane tilt about the lateral axis, relative to the hatch plate.
## TN D-3669: "The top of the window is tilted approximately 35 deg toward
## the astronaut when it is mounted in the spacecraft." With the 20-deg
## owner hatch tilt this puts the pane 35 deg off vertical, nose-side edge
## toward the crew.
@export var window_tilt_deg: float = 35.0
@export var window_offset_along: float = -0.30 ## from hatch centre toward the nose

# --- panels: Array of Dictionaries with PANEL_FIELDS ---
# The 2026-09-15 layout pass replaces the overlapping three-plate arrangement
# with a tall centre tower, rolled wings and side switch banks. Changed values
# are [estimated] photo fits, not new owner measurements or drawing dimensions.
# 2026-09-24: centre tower width 0.36 -> 0.295 m and pedestal width 0.30 ->
# 0.21 m from the nut-anchored SEDR 300 photo measurement (centre 0.295 +/-
# 0.025 m, pedestal 0.21 +/- 0.02 m; pedestal height unverified - the photo
# cuts the stack, so 0.34 m is retained). Wing/overhead/switch-bank extents
# remain unmeasured; see reference/incoming/sc4/cabin/panels-deep/.
# roll_deg is optional; zero preserves old/custom datum dictionaries.
# Runtime name stays Pedestal (owner label CenterPedestal maps here).
@export var panels: Array[Dictionary] = [
	{"name": "LeftInstrumentPanel",  "centre": Vector3(-0.4050,  0.0350, -0.6858), "size": Vector2(0.60, 0.60), "tilt_deg": 16.0, "toe_deg": 0.0, "roll_deg": 15.0, "reachable": true},
	{"name": "LeftSwitchPanel",      "centre": Vector3(-0.7000, -0.0750, 0.0500), "size": Vector2(0.48, 0.16), "tilt_deg": 0.0, "toe_deg": 90.0, "reachable": true},
	{"name": "CentreInstrumentPanel","centre": Vector3( 0.0000,  0.0254, -0.7176), "size": Vector2(0.295, 1.10), "tilt_deg": 16.0, "toe_deg": 0.0, "reachable": true},
	{"name": "RightSwitchPanel",     "centre": Vector3(0.7000, -0.0750, 0.0500), "size": Vector2(0.48, 0.16), "tilt_deg": 0.0, "toe_deg": -90.0, "reachable": false},
	{"name": "RightInstrumentPanel", "centre": Vector3( 0.4050,  0.0350, -0.6858), "size": Vector2(0.60, 0.60), "tilt_deg": 16.0, "toe_deg": 0.0, "roll_deg": -15.0, "reachable": false},
	# Estimated hatch-visibility fit; see docs/HATCH_FRAME_VISIBILITY_PASS.md.
	{"name": "OverheadPanel",        "centre": Vector3( 0.0000,  0.5262, -0.2400), "size": Vector2(0.36, 0.34), "tilt_deg": 68.5, "toe_deg": 0.0, "reachable": true},
	{"name": "Pedestal",             "centre": Vector3( 0.0000, -0.3810, -0.3810), "size": Vector2(0.21, 0.34), "tilt_deg": -52.0,"toe_deg": 0.0,   "reachable": true},
	{"name": "LeftConsole",          "centre": Vector3(-0.56, -0.30, -0.05),"size": Vector2(0.36, 0.18), "tilt_deg": -30.0,"toe_deg": 55.0,  "reachable": true},
	{"name": "RightConsole",         "centre": Vector3(0.56, -0.30, -0.05), "size": Vector2(0.36, 0.18), "tilt_deg": -30.0,"toe_deg": -55.0, "reachable": false},
	{"name": "LeftCircuitBreakerPanel", "centre": Vector3(-0.7000, 0.1600, 0.0500), "size": Vector2(0.48, 0.30), "tilt_deg": 0.0, "toe_deg": 90.0,  "reachable": true},
	{"name": "RightCircuitBreakerPanel","centre": Vector3(0.7000, 0.1600, 0.0500),  "size": Vector2(0.48, 0.30), "tilt_deg": 0.0, "toe_deg": -90.0, "reachable": false},
	{"name": "WaterManagementPanel", "centre": Vector3(0.70, -0.05, 0.43),  "size": Vector2(0.25, 0.25), "tilt_deg": 0.0,  "toe_deg": -90.0, "reachable": false},
]


## Inner radius of the pressure vessel at station z.
func radius_at(z: float) -> float:
	var t := (z - aft_z) / (forward_z - aft_z)
	return lerpf(aft_radius, forward_radius, clampf(t, 0.0, 1.0))


## Transform placing a plate for panel [param p]: plate lies in its local XY
## plane with +Z as the face normal, pointing toward the crew.
static func panel_transform(p: Dictionary) -> Transform3D:
	var basis := Basis(Vector3.UP, deg_to_rad(p["toe_deg"])) \
		* Basis(Vector3.RIGHT, deg_to_rad(p["tilt_deg"])) \
		* Basis(Vector3.BACK, deg_to_rad(p.get("roll_deg", 0.0)))
	return Transform3D(basis, p["centre"])


## Installation basis of a whole seat. [param side] is -1 for the command
## pilot (left, outboard is -X) and +1 for the pilot. Seat local +Y is the
## spine axis; outboard cant rotates it about the cabin Z axis so the head
## moves outboard, forward cant rotates it about X so the head moves toward
## the nose (-Z).
func seat_installation_basis(side: float) -> Basis:
	var outboard := Basis(Vector3.BACK, -side * deg_to_rad(seat_outboard_cant_deg))
	var forward := Basis(Vector3.RIGHT, -deg_to_rad(seat_forward_cant_deg))
	return outboard * forward


## Recline applied to the seat contents (pan, backrest, installed structure)
## so the backrest lands 34 deg from the cabin Z (thrust) axis. See
## seat_recline_deg for the derivation.
func seat_recline_basis() -> Basis:
	return Basis(Vector3.RIGHT, deg_to_rad(seat_recline_deg))


func shoulder_cmd() -> Vector3:
	return eye_point_cmd + seat_installation_basis(-1.0) * seat_recline_basis() * shoulder_offset


## Closest point on a panel plate (treated as a rectangle) to [param point].
static func closest_point_on_panel(p: Dictionary, point: Vector3) -> Vector3:
	var xf := panel_transform(p)
	var local := xf.affine_inverse() * point
	var half: Vector2 = p["size"] / 2.0
	local.x = clampf(local.x, -half.x, half.x)
	local.y = clampf(local.y, -half.y, half.y)
	local.z = 0.0
	return xf * local
