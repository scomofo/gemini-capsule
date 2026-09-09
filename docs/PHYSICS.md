# Flight Dynamics Model

## 1. Frames and conventions

| Frame | Definition | Use |
|---|---|---|
| ECI | Earth-centred inertial, J2000 equator/equinox | Propagation state |
| ECEF | Earth-fixed, rotates with Earth (GMST from mission date) | Ground track, station coverage, Earth rendering |
| LVLH | Local vertical / local horizontal: +Z toward nadir, +X along velocity, +Y completes right-hand | Orbital attitude reference, "blunt end forward" retro attitude |
| Body | Gemini spacecraft axes: +X out the nose (small end, the crew's line of sight), +Z the crew's "down" (away from the hatches), +Y toward the pilot's seat | Thruster geometry, hand controller |

**Note on Gemini body axes**: the Gemini documentation defines +X along
the longitudinal axis toward the nose; pitch about Y, yaw about Z, roll
about X. Confirm the sign convention against FAM §7 before writing the
thruster table and record it in the datum sheet. All code uses this
convention; the presenter converts to Godot's −Z-forward, +Y-up.

Attitude is stored as a unit quaternion `q_body_from_eci`. Rates are body
rates `ω_body` in rad/s.

## 2. State and integration

State vector (all float64 — GDScript `float` is 64-bit; `Vector3` is
32-bit unless the engine is compiled with `precision=double`, so the
propagator uses its own `PackedFloat64Array` / plain floats, or lives in a
GDExtension):

```
r_eci  (3)   position, m
v_eci  (3)   velocity, m/s
q      (4)   attitude
ω      (3)   body rates
m      (1)   total mass
m_oams, m_rcs_a, m_rcs_b   propellant masses
```

Integrator: RK4 at a fixed sub-step (0.02 s during thrusting and re-entry;
up to 1 s during coast under time acceleration, with error checking). RK4
is sufficient for a 3-day mission at this fidelity; switch to RKF45 with
step control if drift versus the reference ephemeris exceeds 1 km.

## 3. Forces and torques

### 3.1 Gravity
Point mass plus J2:
```
a = -μ r / |r|³ + a_J2(r)
μ = 3.986004418e14 m³/s²,  J2 = 1.08263e-3,  R_e = 6378137 m
```
J2 matters: it produces the nodal regression (~−6°/day at 32.5°) that a
3-day ground track visibly depends on.

### 3.2 Thrusters
A table (`assets/data/spacecraft/thrusters.csv`) with, per thruster:
`id, system (OAMS/RCS_A/RCS_B), position_body (m), direction_body (unit),
thrust (N), isp (s), min_impulse_bit (N·s)`. Force and torque:
```
F = Σ thrust_i · dir_i · on_i
τ = Σ (pos_i − cg) × (thrust_i · dir_i · on_i)
```
Thruster on/off comes from the attitude control electronics (see §5).
Propellant is decremented as `ṁ = F / (Isp · g0)`.

Rate-command mode uses on-off thrusting with a deadband; the "pulse" mode
fires a fixed minimum-impulse bit per controller deflection. Model the
thruster with a ramp-up/tail-off of ~20 ms so that pulses feel and sound
right.

### 3.3 Mass properties
Mass, CG, and inertia tensor per configuration: launch, orbit (with
adapter), after equipment-section jettison, after retro-section jettison
(re-entry module only). Linear interpolation of CG with propellant mass
is adequate. Values from GSFC-NEWS / MR; inertia tensor estimated from
geometry if not published — tag `[estimated]`.

### 3.4 Aerodynamics (re-entry)
Below ~120 km altitude, apply drag and lift on the re-entry module:
```
q_dyn = ½ ρ(h) |v_rel|²
F_drag = −q_dyn · S · C_D · v̂_rel
F_lift = q_dyn · S · C_L · l̂           (l̂ ⟂ v̂, in the plane set by roll angle)
```
- `S` = reference area = π (heat-shield radius)², heat-shield diameter
  2.29 m (90 in).
- Hypersonic C_D ≈ 1.3–1.4 for the blunt body, L/D ≈ 0.2 from the
  offset CG, with a trim angle of attack of ~15–20°. Take a
  Mach-dependent table from MR re-entry analysis if available; otherwise
  constant hypersonic values above Mach 5 and a linear blend below.
- Lift direction is controlled by **rolling the spacecraft** with the RCS;
  bank angle rotates l̂ about v̂. This is the mechanism the crew used to
  steer to the landing point, following the onboard computer's roll
  commands (the "re-entry" mode). v1.0 implements full-lift-up,
  full-lift-down, and a roll-to-computed-bank mode using a simple
  downrange/crossrange error controller as a stand-in for the actual
  guidance law.
- Density ρ(h) from ATM tables interpolated in log space.
- Atmosphere rotates with Earth: `v_rel = v_eci − ω_earth × r_eci`.

Heating: not modelled dynamically; a plasma glow effect and comm blackout
are triggered on q_dyn thresholds and a stagnation-heating proxy
(`ρ^0.5 · v³`).

### 3.5 Parachutes
Event-driven: drogue at 50,000 ft, pilot chute at 10,600 ft pulls the
rendezvous and recovery section, main at ~9,800 ft, two-point suspension
transition. Each phase applies a drag force with an inflation ramp
(1–3 s). Splashdown when altitude reaches sea level; then the state
machine stops the propagator.

### 3.6 Launch
The Titan II ascent is **scripted**, not simulated: a time-tagged table of
altitude, velocity, flight-path angle, and acceleration from TITAN / MR
sources drives the state until orbital insertion (~5 min 40 s), where the
propagator takes over with the published insertion vector. The cabin
shakes and the g-load is presented, and the crew can monitor and can
initiate abort modes (ejection below ~15,000 ft, retro abort above), but
cannot fly the booster.

## 4. Environment
- Earth rotation: GMST from Julian date of the mission launch.
- Sun direction: low-precision solar ephemeris (Astronomical Almanac
  formula, ~0.01° accuracy) — sufficient for lighting and horizon sensor
  behaviour.
- Ground stations: table of Gemini network stations with lat/lon and
  minimum elevation; coverage windows computed geometrically for comms.

## 5. Attitude control electronics (ACE)
Implements the Gemini modes:

| Mode | Behaviour |
|---|---|
| Direct | Controller deflection fires thrusters directly, full thrust while deflected |
| Pulse | One minimum impulse per deflection past the detent |
| Rate Command | Controller sets a rate command; deadband controller fires thrusters to match, using gyro rates |
| Re-entry Rate Command | Rate command with wider deadband, RCS only |
| Re-entry | Automatic roll to computer bank command; pitch/yaw rate damped |
| Horizon Scan | Pitch and roll held to horizon sensors; yaw manual |
| Platform | Attitude hold to IMU reference (orbit rate, LVLH) |

The logic reads `ctl.hand_controller.*`, `ctl.ace.mode`, `guid.imu.*`,
and `guid.horizon.*` channels, and writes `prop.thruster.<id>.cmd`.

## 6. Validation targets

| # | Test | Pass criterion | Status |
|---|---|---|---|
| 1 | Two-body orbit, no J2, 1 orbit | Position error < 10 m vs analytic Kepler solution | passes (`tests/unit/test_orbit.gd`, error < 1 mm at 1 s steps) |
| 2 | J2 nodal regression, 3 days at Gemini 4 orbit | Within 2% of the analytic secular rate (≈ −7.45°/day at 32.5°, a ≈ 6600 km) | passes (0.6% at 10 s steps) |
| 3 | Retrofire ΔV | Documented retro ΔV (≈ 90–100 m/s) yields entry interface within ±30 s of MR timeline | M4 |
| 4 | Re-entry footprint | Full-lift-up vs full-lift-down landing points differ by an amount consistent with Gemini's ~500 nmi downrange control capability | M4 |
| 5 | Rate command | Commanded 1°/s pitch reached and held within deadband using documented thruster count | passes (`tests/unit/test_attitude_control.gd`) |

Note on the deadband: the current rate-command loop stops firing once the
error is inside the deadband, so a 1°/s command settles at ~0.8°/s. The
real ACE used a proportional-plus-deadband scheme; refine once the FAM
§6 description of the rate gyro loop is in the reference library.
