# OAMS geometry decision gate

The OAMS runtime geometry remains deliberately unresolved. This is not a choice between a good source and a bad source; it is a conflict between two different kinds of evidence that are not independent of the current regression.

Machine-readable decision state: `reference/gemini_oams_geometry_decision.json`.

## Competing TCA 9/10 geometry

- **NESC Appendix B Tables B.4-B.5** place TCA 10 at `[20, 0, +54.7] in` with a nominal `[100, 0, 0] lbf force vector. Appendix B describes the OAMS positions/vectors as engineering estimates rather than drawing-grade installation data. Using that arm at the Gemini-IV launch CG gives about **456 ft·lbf**, materially above the Mission Report value.
- **THR-SC4-01-derived runtime geometry** uses approximately `z = +1.036 m` for TCA 10 because Gemini IV's Mission Report calculates **+340 ft·lbf** from TCA 10, **-334 ft·lbf** from the reacting pitch pair and about **+6 ft·lbf** net after TCA 9 failed.

The runtime value therefore reproduces THR-SC4-01 by construction. THR-SC4-01 is a regression on that derivation, not independent evidence that the arm is historically correct.

Do not average the two arms, tune NESC, widen THR-SC4-01 tolerance, or silently promote either hypothesis.

## Exact drawing lead

A McDonnell bibliography identifies a much more specific acquisition target than the previous generic “installation drawing” debt:

**Specification Control Drawing 52-52701, Revision F — `Model 133P Orbit Attitude and Maneuver System`, dated 9 August 1963.**

The citation is in McDonnell *Gemini Spacecraft Study, Final Report, Volume II*, Report A172 (13 Nov 1963), reference 7.1-2.

The drawing itself has not yet been located/inspected. Its title and revision make it a high-value lead, not permission to assume it contains dimensioned TCA coordinates or that Rev F is automatically the final SC-4 installation state.

## What would actually break the tie

Either of these can decide the TCA 9/10 arm:

1. a readable dimensioned OAMS installation/specification drawing with a known datum and applicable effectivity; or
2. a genuinely independent **free-flight** single/isolatable TCA 9 or 10 event with measured vector angular acceleration/rate change plus the applicable spacecraft mass, CG and inertia.

A Gemini VIII stuck attitude jet can cross-check the 25-lbf attitude-jet geometry but does not directly decide the TCA 9/10 translation arm. Likewise, the symmetric 9/10 separation pair is a weak discriminator of each individual vertical arm.

## THR-SC4-05: useful observation found, but still not the clean case

Gemini IV Mission Report Table 5.1-IV records a real individual OAMS firing:

- **TCA 14** fired **1.4 s** before spacecraft separation to damp GLV rates;
- pitch rate: `+0.05 -> -0.05 deg/s`;
- yaw rate: `+0.37 -> +0.01 deg/s`;
- roll rate: `+0.45 -> +0.18 deg/s`.

That is a source-backed individual-TCA observation, and is now preserved in the decision fixture. It is **not** used to fill THR-SC4-05 because it happened before spacecraft separation while damping launch-vehicle rates. Treating its rate change as pure spacecraft `torque / inertia` would silently substitute a free-flight model for a coupled pre-separation vehicle condition.

Accordingly `THR-SC4-05` remains `transcription_pending` with `observed_deg_s = null` until a clean free-flight event is found.

## Runtime disposition

Keep the current OAMS position rows visibly `[derived]` / `[estimated]`. The next geometry change should be evidence-driven, not a calibration preference.
