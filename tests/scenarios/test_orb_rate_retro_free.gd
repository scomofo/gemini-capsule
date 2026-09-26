## Gemini IV ORB RATE and retrofire FREE end to end (guidance.gd;
## reference/gemini_platform_gimbal_kinematics.json; SEDR 300 retrofire
## "puts the platform in the free mode"). From an orbit start the platform is
## aligned at SEF, then ORB RATE anchors it to the local vertical and torques
## pitch down at the 246.4 deg/hr Gemini IV preset while a 20-minute arc is
## coasted at 1000x. The target's pitch is the residual between that preset
## and the orbit's actual rotation of the local vertical, computed here from
## the flown state vectors. The arc is checkpointed mid-orbit through the
## runtime's own save_checkpoint / load_checkpoint into a fresh runtime, then
## flown on through retro preparation to a manual retrofire: the first motor
## latches FREE, the reference is held inertially through the burn and across
## a mid-burn checkpoint, and moving the selector afterwards clears the latch.
## The burn is flown in the ORB RATE (small-end-forward) attitude, so this
## scenario checks the platform logic, not the retro trajectory
## (test_retrofire.gd covers that).
extends GutTest

const GUIDANCE := preload("res://src/systems/guidance.gd")
const ORBIT_CKPT := "user://test_orb_rate_mid_orbit.json"
const RETRO_CKPT := "user://test_orb_rate_mid_retro.json"
## Arc length in seconds either side of the mid-orbit checkpoint (20 min in all).
const HALF_ARC_S := 600.0
## Pitch agreement with the residual computed from the orbit, degrees. The
## guidance frame and the reference share the same one-step state lag at both
## ends of the arc, so what remains is float rounding.
const PITCH_TOL_DEG := 0.02
## Roll and yaw stay near zero: only the nodal drift of the orbit plane over
## the arc moves them.
const ROLL_YAW_TOL_DEG := 0.2
## Saved guidance state across a checkpoint (JSON text round trip), degrees.
const RESTORE_TOL_DEG := 1e-3
## A published target against one recomputed from the published state: the
## guidance tick runs before Dynamics in a step, so its target trails the
## published state vector by one 20 ms step, 0.0014 deg of orbital turn. The
## restore republishes from the saved (newer) state, so the same step shows
## up across a checkpoint. Losing the anchor, epoch or free reference would
## show as degrees, not thousandths.
const STEP_LAG_TOL_DEG := 0.005

var rt: SimRuntime


func before_each() -> void:
	Bus.reset()
	SimClock.reset()


func after_each() -> void:
	SimClock.rate = 1.0
	for path in [ORBIT_CKPT, RETRO_CKPT]:
		for suffix in ["", ".tmp", ".bak"]:
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))


func _build() -> SimRuntime:
	var r := SimRuntime.build(self, "", false)
	autofree(r.dynamics)
	autofree(r.sequencer)
	for k in r.systems:
		autofree(r.systems[k])
	for k in r.displays:
		autofree(r.displays[k])
	return r


## Save through the runtime's checkpoint file path and resume in a fresh one.
func _checkpoint_and_resume(path: String) -> void:
	assert_true(rt.save_checkpoint(path), rt.last_checkpoint_error)
	Bus.reset()
	SimClock.reset()
	rt = _build()
	assert_true(rt.load_checkpoint(path), rt.last_checkpoint_error)


func _guidance() -> Node:
	return rt.systems["guidance"]


func _target() -> Quaternion:
	return Bus.get_value("guid.platform.target")


static func _vec(channel: String) -> Vector3:
	var a: Array = Bus.get_value(channel)
	return Vector3(a[0], a[1], a[2])


## Rotation angle between two attitudes, degrees. From the vector part, so
## it resolves small angles that acos(w) would round to zero.
static func _angle_deg(a: Quaternion, b: Quaternion) -> float:
	var d := (a.inverse() * b).normalized()
	return rad_to_deg(2.0 * atan2(Vector3(d.x, d.y, d.z).length(), absf(d.w)))


func _pulse(channel: String) -> void:
	Bus.set_value(channel, true)
	SimClock.advance(0.02)
	Bus.set_value(channel, false)
	SimClock.advance(0.02)


## Coast at 1000x (1 s steps), then one fine step so the last guidance tick
## lags the published state by one fine step, as the anchoring tick did.
func _coast(seconds: float) -> void:
	SimClock.rate = 1000.0
	SimClock.advance(seconds)
	SimClock.rate = 1.0
	SimClock.advance(0.02)


## The inertial platform frame the published target implies: the guidance
## LVLH frame (from the published state) times the LVLH-relative target.
func _inertial_reference() -> Quaternion:
	return ((GUIDANCE._lvlh_body_frame() as Quaternion) * _target()).normalized()


func test_orb_rate_arc_and_retrofire_free_across_checkpoints() -> void:
	rt = _build()
	rt.sequencer.start("orbit_coast")
	Bus.set_value("ctl.elec.main_batt_1", 1)
	Bus.set_value("ctl.elec.main_batt_2", 1)
	# Align: SEF with the ACE flying PLATFORM on OAMS brings the body to the
	# local vertical before ORB RATE is selected.
	Bus.set_value("ctl.platform.mode", GUIDANCE.Platform.SEF)
	Bus.set_value("ctl.ctlpwr.oams", 1)
	Bus.set_value("ctl.ace.mode", 6)
	SimClock.advance(60.0)
	assert_true(Bus.get_value("elec.load.platform.powered"), "platform powered")
	assert_true(Bus.get_value("guid.platform.valid"))
	assert_lt(rad_to_deg((Bus.get_value("guid.att.lvlh") as Quaternion).get_angle()), 2.0, "aligned to the local vertical")

	# ORB RATE: anchored on selection. OAMS control power off leaves the ACE
	# unpowered so the arc coasts at 1000x; the target does not depend on it.
	Bus.set_value("ctl.ctlpwr.oams", 0)
	Bus.set_value("ctl.platform.mode", GUIDANCE.Platform.ORB_RATE)
	SimClock.advance(0.02)
	assert_true(_guidance().orb_rate_reference is Quaternion, "ORB RATE anchors on selection")
	var epoch: float = _guidance().orb_rate_epoch_s
	assert_almost_eq(epoch, SimClock.get_seconds, 1e-9)
	assert_lt(_angle_deg(_target(), Quaternion.IDENTITY), STEP_LAG_TOL_DEG, "anchored to the local vertical")
	var r0 := _vec("dyn.r_eci_m")
	var h := r0.cross(_vec("dyn.v_eci_mps")).normalized()

	var steps0 := SimClock.step_count
	_coast(HALF_ARC_S)
	assert_lt(SimClock.step_count - steps0, 1000, "the arc coasts in 1 s steps at 1000x")
	var anchor: Quaternion = _guidance().orb_rate_reference
	var before := _target()
	var get_s := SimClock.get_seconds
	_checkpoint_and_resume(ORBIT_CKPT)
	assert_almost_eq(SimClock.get_seconds, get_s, 1e-9, "GET restored")
	assert_true(_guidance().orb_rate_reference is Quaternion, "the ORB RATE anchor survives the checkpoint")
	assert_lt(_angle_deg(_guidance().orb_rate_reference, anchor), RESTORE_TOL_DEG)
	assert_almost_eq(_guidance().orb_rate_epoch_s, epoch, 1e-6, "the ORB RATE epoch survives the checkpoint")
	assert_lt(_angle_deg(_target(), before), STEP_LAG_TOL_DEG, "target continuous across the restore")
	SimClock.advance(0.02)
	assert_lt(_angle_deg(_target(), before), 0.01, "and continuous on the first step after it (one more step of orbit)")

	_coast(HALF_ARC_S)
	var elapsed := SimClock.get_seconds - epoch
	var r := _vec("dyn.r_eci_m")
	var turned := rad_to_deg(atan2(r0.cross(r).dot(h), r0.dot(r)))
	var residual := turned - GeminiPlatformKinematics.GEMINI_IV_ORBIT_RATE_BIAS_DEG_HR * elapsed / 3600.0
	var euler := Basis(_target()).get_euler()
	gut.p("ORB RATE after %.0f s: local vertical turned %.3f deg (%.1f deg/hr), residual %.3f deg; target pitch %.3f, roll %.4f, yaw %.4f deg" % [
		elapsed, turned, turned / elapsed * 3600.0, residual, rad_to_deg(euler.y), rad_to_deg(euler.x), rad_to_deg(euler.z)])
	assert_gt(elapsed, 1199.0, "a 20-minute arc")
	assert_almost_eq(rad_to_deg(euler.y), residual, PITCH_TOL_DEG, "pitch is the preset-rate residual of the actual orbit")
	assert_gt(absf(residual), 0.1, "the preset is not the actual rate: the residual is visible")
	assert_lt(absf(rad_to_deg(euler.x)), ROLL_YAW_TOL_DEG, "no roll")
	assert_lt(absf(rad_to_deg(euler.z)), ROLL_YAW_TOL_DEG, "no yaw")

	# Retro preparation: squib batteries, RCS activation, the rings at ACME
	# with the ACE holding the platform, retro arming and adapter separation.
	Bus.set_value("ctl.elec.squib_batt_1", 2)
	Bus.set_value("ctl.elec.squib_batt_2", 2)
	Bus.set_value("ctl.elec.squib_batt_3", 1)
	Bus.set_value("ctl.seq.retro_power_arm", 1)
	SimClock.advance(0.04)
	_pulse("ctl.seq.rcs_activate")
	assert_true(Bus.get_value("seq.rcs_activated", false))
	Bus.set_value("ctl.ctlpwr.rcs_a", 1)
	Bus.set_value("ctl.ctlpwr.rcs_b", 1)
	Bus.set_value("ctl.prop.rcs_a", 1)
	Bus.set_value("ctl.prop.rcs_b", 1)
	Bus.set_value("ctl.ace.mode", 6)
	for i in range(1, 5):
		Bus.set_value("ctl.seq.retro_squib_%d" % i, 1)
	SimClock.advance(5.0)
	assert_eq(Bus.get_value("mission.phase"), "retro_prep")
	_pulse("ctl.seq.sep_oams")
	_pulse("ctl.seq.sep_elec")
	_pulse("ctl.seq.sep_adapt")
	assert_eq(rt.dynamics.config, "retro")
	assert_true(_guidance().orb_rate_reference is Quaternion, "still in ORB RATE")
	assert_false(Bus.get_value("guid.platform.auto_free"), "no latch before retrofire")
	var pre_fire := _target()

	# First retro motor: FREE latches, stopping where ORB RATE left it.
	_pulse("ctl.seq.man_fire_retro")
	assert_eq(Bus.get_value("mission.phase"), "retrofire")
	assert_true(Bus.get_value("retro.motor.retro_1.on"))
	assert_true(_guidance().auto_free, "retrofire latches FREE")
	assert_eq(_guidance().auto_free_mode, GUIDANCE.Platform.ORB_RATE, "over the ORB RATE selection")
	assert_true(Bus.get_value("guid.platform.auto_free"))
	assert_eq(int(Bus.get_value("ctl.platform.mode")), GUIDANCE.Platform.ORB_RATE, "the selector itself is not moved")
	assert_true(_guidance().free_reference is Quaternion)
	assert_null(_guidance().orb_rate_reference, "ORB RATE torquing stops")
	var free_ref: Quaternion = _guidance().free_reference
	assert_lt(_angle_deg(_target(), pre_fire), STEP_LAG_TOL_DEG, "FREE picks up where ORB RATE left the platform")
	var at_latch := _target()
	for i in 8:
		SimClock.advance(1.0)
		assert_lt(_angle_deg(_inertial_reference(), free_ref), STEP_LAG_TOL_DEG, "held inertially through the burn (t+%d s)" % (i + 1))
	assert_true(Bus.get_value("retro.motor.retro_3.on"), "mid-burn: the second motor is firing")

	var before_retro := _target()
	_checkpoint_and_resume(RETRO_CKPT)
	assert_true(_guidance().auto_free, "the latch survives the checkpoint")
	assert_eq(_guidance().auto_free_mode, GUIDANCE.Platform.ORB_RATE)
	assert_true(_guidance().retro_seen)
	assert_true(Bus.get_value("guid.platform.auto_free"))
	assert_true(_guidance().free_reference is Quaternion, "the free reference survives the checkpoint")
	assert_lt(_angle_deg(_guidance().free_reference, free_ref), RESTORE_TOL_DEG)
	assert_lt(_angle_deg(_target(), before_retro), STEP_LAG_TOL_DEG, "target continuous across the restore")
	var t0 := SimClock.get_seconds
	while not Bus.get_value("retro.complete", false) and SimClock.get_seconds - t0 < 40.0:
		SimClock.advance(1.0)
		assert_lt(_angle_deg(_inertial_reference(), free_ref), STEP_LAG_TOL_DEG, "held inertially after the restore")
	assert_true(Bus.get_value("retro.complete"), "all four motors burned")
	assert_true(_guidance().auto_free, "FREE holds after the burn until the selector moves")
	assert_gt(_angle_deg(_target(), at_latch), 1.0, "the LVLH-relative target has turned with the orbit")

	# Moving the selector hands the platform back to the crew.
	Bus.set_value("ctl.platform.mode", GUIDANCE.Platform.SEF)
	SimClock.advance(0.02)
	assert_false(_guidance().auto_free, "moving the selector clears the latch")
	assert_false(Bus.get_value("guid.platform.auto_free"))
	assert_null(_guidance().free_reference)
	assert_lt(_angle_deg(_target(), Quaternion.IDENTITY), 1e-6, "SEF: the local vertical")
	Bus.set_value("ctl.platform.mode", GUIDANCE.Platform.ORB_RATE)
	SimClock.advance(0.02)
	assert_false(_guidance().auto_free, "the latch is one-shot")
	assert_true(_guidance().orb_rate_reference is Quaternion, "ORB RATE re-anchors")
