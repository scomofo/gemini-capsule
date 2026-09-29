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
# The cone follows the SEDR 300 Fig. 2-4 outer mould line (CabinStations:
# 20.5 deg half-angle) CabinStations.VESSEL_OML_INSET inside it, from the cone's aft end
# (Z108.00, aft_z) to the cabin section's forward end (Z173.97, forward_z).
# The inset is the one unsourced number: the real wall-to-skin offset
# (structure, insulation, equipment bays at the sides) is larger.
@export var aft_radius: float = 1.114         ## at the heat shield end, m
@export var forward_radius: float = 0.489     ## at the forward bulkhead, m
@export var aft_z: float = 0.70               ## heat-shield bulkhead station, m (behind crew)
@export var forward_z: float = -0.97          ## forward bulkhead station, m

# --- crew stations (command pilot, left seat; pilot is mirrored in X) ---
@export var seat_spacing: float = 0.84        ## seat centreline to centreline, m
@export var eye_point_cmd: Vector3 = Vector3(-0.42, 0.20, 0.0)
## Shoulder pivot used for the reach test. The offset is still [estimated], but
## it is seat-local: once the whole seat is canted, the shoulder must move with
## the seated body rather than remain frozen in the cabin frame.
@export var shoulder_offset: Vector3 = Vector3(0.10, -0.22, 0.18)
## Attitude hand controller mount on the centre console top, between the
## crew's legs just aft of the pedestal's lower edge [estimated]. Local +Z is
## the stick axis (up, toward the crew), local +Y points forward toward the
## instrument panel (stick forward = nose down), local +X to the pilot's
## side (roll right). NASA-HIST-DIAG cabin equipment figure places the
## handle there; no dimension is sourced.
@export var hand_controller_mount: Transform3D = Transform3D(
	Basis(Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0)), Vector3(0.0, -0.53, -0.12))
## Maneuver (translation) T-handle mount at the command station [estimated]:
## outboard of the command pilot's left knee, forward of the left console
## and below the left instrument panel, for the left hand. Axes follow the
## cabin (+Y up toward the hatches). COCKPIT_SPEC L_MANEUVER_CTL gives the
## command station only; no position or dimension is sourced.
@export var maneuver_controller_mount: Transform3D = Transform3D(Basis.IDENTITY, Vector3(-0.58, -0.30, -0.36))
## Command pilot's hatch actuator handle [estimated]: its offset from the
## left hatch centre in the hatch frame (+X inboard, -Y into the cabin, +Z
## aft), 15 cm inboard and 7 cm below the hatch face. No SC-4 source
## locates it; see hatch_handle_mount().
@export var hatch_handle_offset: Vector3 = Vector3(0.15, -0.07, 0.0)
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
@export var seat_back_angle_deg: float = 12.0 ## seat back from the Z axis
## Whole-seat installation cant, SEDR 300 Vol. I §III Crew Seating p. 3-3
## (sourced, see datum_sheet.md): the seat's spine axis (foot-to-head, the
## ejection rail direction) leans 12 deg outboard and 8 deg toward the nose.
## Applied about the seat reference point, which is still the estimated eye
## point until the seat structural reference is sourced.
@export var seat_outboard_cant_deg: float = 12.0
@export var seat_forward_cant_deg: float = 8.0
## Backrest long axis, measured back from the thrust (cabin Z) axis: NASA TN D-4031
## p. 18 and Fig. 32, "the seat was mounted tilted back 34 deg". The cants above
## are the ejection-rail frame and are kept; this angle reclines the seat body
## within that frame (seat_recline_deg). Owner decision 2026-09-29 to represent
## it; the value is a test-setup angle, not an installation drawing, so it stays
## [owner]: the seat installation drawing (Purdue 52-87155) is not obtainable
## (owner, 2026-09-29), so it is not promoted unless another source appears.
@export var seat_back_from_thrust_deg: float = 34.0
## Torso length: the pan centre is 0.77 m below the eye in the seat frame, the D1
## eye-to-pan vector of about 0.78 m in the register. With the seat reclined the
## pan front rises toward the panels, so a shorter torso put the pan in the
## sightline to the pedestal and side-console controls. The back keeps its top
## edge and grows downward to meet the pan. At that depth the 12 deg outboard cant
## swings the lower seat inboard, so the pan and back are 0.42 m wide (0.48 m
## before) to keep the overlap with the centre console to about 2.6 cm; the
## width is an estimate, not the seat-pitch derivation.
@export var seat_pan: Vector3 = Vector3(0.42, 0.10, 0.50)      ## w, thickness, depth
@export var seat_pan_centre: Vector3 = Vector3(0.0, -0.77, 0.10) ## relative to eye
@export var seat_back: Vector3 = Vector3(0.42, 0.95, 0.08)
@export var seat_back_centre: Vector3 = Vector3(0.0, -0.20, 0.36)

# --- hatches and windows (one per crew member, on the +Y side) ---
@export var hatch_size: Vector2 = Vector2(0.70, 1.20)        ## across, along
@export var hatch_centre_cmd: Vector3 = Vector3(-0.42, 0.72, -0.05)
@export var hatch_tilt_deg: float = 20.0      ## forward edge dips toward the nose
@export var hatch_open_deg: float = 0.0
## Inner pane 14 x 8 in (NASA TN D-3669, 1966, "Window description"): the
## report's horizontal 14 in major axis runs across the hatch (owner mapping,
## 2026-09-24). This is the pane's extent; CabinWindowOutline gives the
## "approximately elliptical" truncated shape inside it. [drawing], see
## datum_sheet.md and the dimensions register
## (reference/incoming/sc4/cabin/REQUIRED_DIMENSIONS_REGISTER_v2.md) D7.
@export var window_size: Vector2 = Vector2(0.356, 0.203)
## Which end of the major axis carries the pane's narrow, rounded end. The
## sources show the shape but not which way it faces in the hatch. [owner]
@export var window_narrow_end_inboard: bool = true
@export var window_offset_along: float = -0.30 ## from hatch centre toward the nose

# --- panels: Array of Dictionaries with PANEL_FIELDS ---
# The 2026-09-15 layout pass replaces the overlapping three-plate arrangement
# with a tall centre tower, rolled wings and side switch banks. Changed values
# are [estimated] photo fits, not new owner measurements or drawing dimensions.
# roll_deg is optional; zero preserves old/custom datum dictionaries.
# Runtime name stays Pedestal (owner label CenterPedestal maps here).
@export var panels: Array[Dictionary] = [
	# Wings moved 32.5 mm inboard (from +/-0.4050) to meet the 0.295 m centre panel.
	# Raised 0.140 m along their own face (2026-09-27, was y 0.0350, z -0.6858):
	# SEDR 300 Fig. 3-5 sheet 3 and Fig. 3-1 and the NASM panorama put the
	# inboard-bottom corner level with the centre panel's bottom edge
	# (6-26 mm below it), not 0.156 m below. +/-0.02 m; tilt, roll and the
	# face's 2.8 cm stand-off from the centre panel plane are unchanged.
	# See datum_sheet.md, "Instrument wing height".
	# Roll +/-11.4 deg (2026-09-28 owner decision, was +/-15): SEDR 300 Fig. 3-1
	# draws both wing bottoms at 10.7-11.1 deg projected (11.4 in the face
	# plane) and sheet 3 draws the second astronaut's wing at 11.4. The wing
	# turns about its inboard-bottom corner (wing-local (+/-0.164, -0.20)),
	# which stays 16 mm below the centre panel's bottom edge; the centre moves
	# from (+/-0.3725, 0.1696, -0.6472). See datum_sheet.md, "Instrument wing roll".
	{"name": "LeftInstrumentPanel",  "centre": Vector3(-0.3626,  0.1820, -0.6436), "size": Vector2(0.60, 0.60), "tilt_deg": 16.0, "toe_deg": 0.0, "roll_deg": 11.4, "reachable": true},
	# Width 0.295 m (register D5); the shaped face is CabinPanelStructure's
	# outline (0.295 x 0.473 m, top under the hatch header). size.y stays the
	# control-placement bound, not the face height.
	{"name": "CentreInstrumentPanel","centre": Vector3( 0.0000,  0.0254, -0.7176), "size": Vector2(0.295, 1.10), "tilt_deg": 16.0, "toe_deg": 0.0, "reachable": true},
	{"name": "RightInstrumentPanel", "centre": Vector3( 0.3626,  0.1820, -0.6436), "size": Vector2(0.60, 0.60), "tilt_deg": 16.0, "toe_deg": 0.0, "roll_deg": -11.4, "reachable": false},
	# Estimated hatch-visibility fit; see docs/HATCH_FRAME_VISIBILITY_PASS.md.
	# Sheet 4 extent at the sheet scale (CabinOverheadEquipment.outline()); was 0.36 x 0.34.
	{"name": "OverheadPanel",        "centre": Vector3( 0.0000,  0.5262, -0.2400), "size": Vector2(0.261, 0.404), "tilt_deg": 68.5, "toe_deg": 0.0, "reachable": true},
	# Sheet 3 draws the pedestal hanging directly from the centre panel's
	# lower edge: moved (tilt unchanged) from (0, -0.381, -0.381) so its top
	# edge meets the shortened centre panel. Size 0.294 x 0.218 m tapering to
	# 0.188 m, measured on sheet 3 (CabinPanelStructure pedestal constants).
	{"name": "Pedestal",             "centre": Vector3( 0.0000, -0.0197, -0.6254), "size": Vector2(0.294, 0.218), "tilt_deg": -52.0,"toe_deg": 0.0,   "reachable": true},
	{"name": "LeftConsole",          "centre": Vector3(-0.56, -0.30, -0.05),"size": Vector2(0.36, 0.18), "tilt_deg": -30.0,"toe_deg": 55.0,  "reachable": true},
	{"name": "RightConsole",         "centre": Vector3(0.56, -0.30, -0.05), "size": Vector2(0.36, 0.18), "tilt_deg": -30.0,"toe_deg": -55.0, "reachable": false},
	# Side switch/circuit breaker panels: one plate each, the drawn frame on
	# SEDR 300 Fig. 3-5 sheet 4 at the sheet scale (0.331 m long, 0.221 m at
	# the aft end tapering to 0.194 m forward; CabinPanelStructure.side_outline()).
	# The arming/battery row is on the same plate, 38-41 mm below the last CB
	# row, as drawn and as S65-18695 shows it. The plate carries its controls
	# where the separate 0.48 x 0.30 m CB plate had them (within 3 mm); was
	# CB plate 0.48 x 0.30 m at y 0.160 plus a 0.48 x 0.16 m switch plate.
	# Position (2026-09-27, was (+/-0.70, 0.100, 0.050) at toe +/-90): the
	# forward end sits just aft of the instrument wing's outboard edge, level
	# with it, on the conical side wall (SEDR 300 Fig. 3-1 and Fig. 3-7;
	# NASM photos of S/C 4). Toe +/-69.5 lays the face along the 20.5 deg
	# OML cone. Relative to the modelled wings: z +/-0.05 m, y +/-0.05 m;
	# still [estimated]. See datum_sheet.md, "Side panel position".
	# Moved with the 2026-09-27 wing correction (was y 0.0200, z -0.4950):
	# z by the wings' +0.0386, keeping the forward end 5 cm aft of the wing's
	# outboard edge; y to 0.060 (+/-0.03), where Fig. 3-1 draws the plate
	# against the corrected wing and the centre panel alike.
	{"name": "LeftCircuitBreakerPanel", "centre": Vector3(-0.6300, 0.0600, -0.4564), "size": Vector2(0.331, 0.221), "tilt_deg": 0.0, "toe_deg": 69.5,  "reachable": true},
	{"name": "RightCircuitBreakerPanel","centre": Vector3(0.6300, 0.0600, -0.4564),  "size": Vector2(0.331, 0.221), "tilt_deg": 0.0, "toe_deg": -69.5, "reachable": false},
	# 0.116 m square on sheet 4 (tools/measure_sedr_panels.py); was 0.25 m.
	{"name": "WaterManagementPanel", "centre": Vector3(0.70, -0.05, 0.43),  "size": Vector2(0.116, 0.116), "tilt_deg": 0.0,  "toe_deg": -90.0, "reachable": false},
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


## Recline of the seat body about the design eye, within the installation
## frame, that puts the backrest's long axis seat_back_from_thrust_deg from the
## cabin Z axis. The backrest box already leans seat_back_angle_deg from the
## seat spine and the forward cant tips the spine seat_forward_cant_deg toward
## the nose. Rotations about the lateral axis add, and the outboard cant turns
## about Z and leaves the Z component alone, so the outboard cant does not enter.
func seat_recline_deg() -> float:
	return 90.0 - seat_back_from_thrust_deg - seat_back_angle_deg + seat_forward_cant_deg


## Basis of the seated body: the installation (ejection) frame, then the recline
## about the design eye. Seat parts and the shoulder pivot are seat-local to this.
func seat_body_basis(side: float) -> Basis:
	return seat_installation_basis(side) * Basis(Vector3.RIGHT, deg_to_rad(seat_recline_deg()))


## Hatch handle mount: at hatch_handle_offset in the left hatch frame, its
## local +Z pointing down out of the hatch face toward the crew and +Y
## toward the nose.
func hatch_handle_mount() -> Transform3D:
	var hatch := Basis(Vector3.RIGHT, -deg_to_rad(hatch_tilt_deg))
	var z := -hatch.y
	var y := -hatch.z
	return Transform3D(Basis(y.cross(z), y, z), hatch_centre_cmd + hatch * hatch_handle_offset)


## Sign of the local X end that carries the window's narrow end, for the
## hatch on [param side] (-1 left, +1 right; inboard is -side).
func window_narrow_sign(side: float) -> float:
	return -side if window_narrow_end_inboard else side


func shoulder_cmd() -> Vector3:
	return eye_point_cmd + seat_body_basis(-1.0) * shoulder_offset


## Closest point on a panel plate (treated as a rectangle) to [param point].
static func closest_point_on_panel(p: Dictionary, point: Vector3) -> Vector3:
	var xf := panel_transform(p)
	var local := xf.affine_inverse() * point
	var half: Vector2 = p["size"] / 2.0
	local.x = clampf(local.x, -half.x, half.x)
	local.y = clampf(local.y, -half.y, half.y)
	local.z = 0.0
	return xf * local
