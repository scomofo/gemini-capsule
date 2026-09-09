# Gemini Coordinate Mapping

This note resolves the axis-order/sign ambiguity that currently blocks copying mission-report center-of-gravity coordinates into runtime mass properties.

## Sources

Primary mission data:

- **Gemini Program Mission Report: Gemini IV**, MSC-G-R-65-3, §3.3, spacecraft weight and balance table.
  - NASA NTRS: https://ntrs.nasa.gov/citations/19670095754

Coordinate-system interpretation:

- **NESC-IB-22-05, GNC Best Practices — Spacecraft Handling Qualities**, Appendix B, "Gemini Spacecraft Data". This later NASA engineering note explicitly translates the obsolete Gemini documentation coordinate system into the modern right-handed convention.
  - NASA NTRS: https://ntrs.nasa.gov/citations/20220013375

The NESC note states that Gemini program documentation uses a legacy **left-handed** structural/body convention:

- legacy `+X`: starboard;
- legacy `+Y`: zenith;
- legacy `+Z`: forward;
- origin: 13.44 in aft of the launch-vehicle/spacecraft mating plane.

The simulator's documented body frame is the modern right-handed convention:

- simulator `+X`: forward / nose;
- simulator `+Y`: starboard / pilot side;
- simulator `+Z`: crew-down / heat-shield direction.

## Rotation/sign mapping

For a vector expressed about the **same origin**:

```text
x_body =  z_legacy
y_body =  x_legacy
z_body = -y_legacy
```

or, in matrix form:

```text
[ x_body ]   [ 0  0  1 ] [ x_legacy ]
[ y_body ] = [ 1  0  0 ] [ y_legacy ]
[ z_body ]   [ 0 -1  0 ] [ z_legacy ]
```

This preserves the physical directions while converting the old left-handed axis naming into the simulator's right-handed frame.

## Origin translation is still required

The axis mapping above is solved. The **origin mapping is not**.

The Gemini IV mission report's spacecraft weight-and-balance coordinates use an origin whose longitudinal reference is 13.44 in aft of the launch-vehicle/spacecraft mating plane. Current runtime mass-property values are expressed relative to the simulator's chosen body origin / nominal CG convention.

Therefore do **not** copy mission-report coordinates directly into `assets/data/spacecraft/mass_properties.json` until the simulator body origin is explicitly defined in a datum row.

Use this two-step conversion:

```text
p_body_about_report_origin_m = 0.0254 * (Z_report, X_report, -Y_report)
p_body_sim_m = p_body_about_report_origin_m - p_sim_origin_about_report_origin_m
```

`p_sim_origin_about_report_origin_m` must itself be source-backed or derived from source-backed station geometry.

## Gemini IV re-entry example

Mission-report §3.3 gives the re-entry (0.05 g) CG as:

```text
legacy X = +0.02 in
legacy Y = -1.58 in
legacy Z = 135.21 in
```

After **axis conversion only** (still about the report origin):

```text
body X = 135.21 in = 3.434334 m forward
body Y =   0.02 in = 0.000508 m starboard
body Z =   1.58 in = 0.040132 m crew-down
```

The positive body-Z result is consistent with later Gemini engineering summaries describing the re-entry CG offset as being toward the pilots' feet.

This is a useful cross-check of the sign mapping, not a substitute for the missing origin translation.

## Reported Gemini IV weight/CG table, converted axes only

| Condition | Weight | Legacy CG X/Y/Z (in) | Body-direction coordinates about report origin (m) |
|---|---:|---|---|
| Launch, gross | 7,879.05 lb | -1.29 / -1.43 / 105.32 | X 2.675128 / Y +0.032766 / Z +0.036322 |
| Retrograde | 5,432.44 lb | +0.05 / -1.65 / 129.49 | X 3.289046 / Y -0.001270 / Z +0.041910 |
| Re-entry (0.05 g) | 4,725.71 lb | +0.02 / -1.58 / 135.21 | X 3.434334 / Y -0.000508 / Z +0.040132 |
| Main parachute deployment | 4,415.30 lb | +0.02 / -1.74 / 129.94 | X 3.300476 / Y -0.000508 / Z +0.044196 |

The body Y column applies the weight-and-balance lateral sign rule below (report X positive to port), so body Y = −0.0254 · X_report for these rows. The longitudinal values are runtime CG offsets only because the body origin was later defined as the report origin (`reference/datum_sheet.md`).

## Weight-and-balance lateral sign (resolved 2026-09-09)

NESC App. B defines the general legacy frame with +X starboard, and the basis mapping above follows it. The mission report's §3.3 weight-and-balance table, however, reads its lateral X **positive to port**. Evidence, all internal to the sources already in the repository:

1. MR §5.1.4 records roll commands to TCAs 4 and 8 producing *negative* roll, and NESC Table B.7 with the Table B.1 positions makes 4 + 8 the left-roll (−X body) pair, so the report's roll sign is right-positive, the same as the body frame.
2. In that convention MR Table 5.1-VIII's full-pair pitch rows (+0.13 / −0.16 / −0.18 deg/s² roll for pitch-up / pitch-down / pitch-down) require the launch CG to sit *starboard* of the centreline; the coupling magnitude matches the reported 1.29 in exactly. Reading the −1.29 in as port gave the opposite sign on every row (THRUSTER_VALIDATION.md §7).
3. The single-jet B 5,6 row (TCA 6 starboard, −0.8 roll) and the flown left roll being "negative" (MR pp. 5-22) are consistent with the same convention.

Implementation: `mass_properties.json` keeps each row verbatim in `cg_report_in` and carries `cg_legacy_in` in the NESC legacy axes with only X reversed (`report_lateral_axis: port_positive`, `_lateral_note`); `GeminiFrame` is unchanged. `tests/unit/test_gemini_frame.gd` locks the rule. The re-entry and retrograde lateral offsets (0.02 / 0.05 in) change side but are negligible.

## Required implementation gate

Before source-backed CG values replace estimates in code:

1. add an explicit simulator body-origin datum with source/derivation;
2. implement one conversion helper or data-import transform for legacy Gemini coordinates;
3. unit-test the basis mapping (`legacy +Z -> body +X`, `legacy +X -> body +Y`, `legacy +Y -> body -Z`);
4. unit-test one known Gemini IV table row through the origin translation;
5. record both the original imperial coordinates and converted SI values in provenance metadata;
6. keep the 1.56 in re-entry offset as an independent sign/magnitude sanity check.

Until those gates pass, the mission-report CG table is **source-resolved but runtime-blocked**.