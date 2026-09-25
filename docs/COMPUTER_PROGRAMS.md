# Computer programs: current calculations and historical target

The target for full historical execution is Gemini IV **MF-3 Mod II, 6444909 C**.
That complete flown program has not been recovered in the inspected sources.
An [offline OBC instruction runner](OBC_EXECUTION.md) now provides the memory,
instruction and replay machinery for source reconstruction, with explicit
hardware ambiguities. It is not connected to capsule flight controls and does
not make the modern routine below a historical program. Catch-up and rendezvous
were not used on SC4; those detents now report `NOT_FLOWN_ON_SC4`.

The first executable computer subprogram is **ASC orbit velocity adjustment**.
It computes two signed velocity corrections from the spacecraft's current
orbit, updates two cockpit readouts, and is available in the crew guide as
**Computer: orbit adjustment**. It never fires a thruster.

This is a **functional reconstruction**, not recovered flight code, an OBC CPU
emulator, or a complete ASC mode. Its numerical method uses exact two-body
energy in place of the early design's local sensitivity equations. The
Gemini IV computer-program fidelity gate remains open.

## Source and version boundary

The primary-source inventory, hashes, timing constants and independent numeric
reference cases are in `reference/gemini_orbit_adjust_program.json`.
Acquisition records are in `reference/IGS-ASCENT-E/SOURCE.txt` and
`reference/MF3-DETAIL/SOURCE.txt`. The PDFs were downloaded and inspected locally;
their binary payloads await Git LFS publication because the available GitHub
connector has no LFS upload operation. The PR commits URLs/hashes, not dangling
LFS pointers. Runtime and numerical tests do not load these PDFs.

| Primary source | Locator | Supported behavior / limit |
|---|---|---|
| [IGS guidance equations, Appendix E](https://www.ibiblio.org/apollo/Documents/GeminiAscentAppendixE.pdf) | E-3, E-15/E-16; Fig. E-1B, PDF p.4, A249/A281 and A246/A247 | Approximately 0.5-second computations; approximately 20 seconds after cutoff before insertion-adjust outputs; perigee burn changes apogee, apogee burn changes perigee; pilot performs the burns |
| [Detailed MF-3 math flow](https://www.ibiblio.org/apollo/Documents/GeminiMinnickMathFlow.pdf) | Drawing 6444540 / 62-542-3, sheets 21–23 and 27 | Early ASC, executor and standby structure; inspected as an earlier design, not substituted for SC4's flown revision |
| [IBM software-history memo](https://www.ibiblio.org/apollo/Documents/GeminiSoftwareHistory.pdf) | 10 February 1966 memo, attached table | GT-4 used MF-3 Mod II, program 6444909 revision C |

The diagrams were visually inspected. Neither early diagram establishes all
SC4 coefficients, limits, word scaling, I/O behavior or timing. This change
does not recover the SC4 flown listing or constants. The separate SEDR guidance
section has since been acquired and inspected (FAM-OBC; see OBC_EXECUTION.md),
but it is a systems description. The operational
description supports the selected task, but **does not validate the substituted
numerical method as the flown program**.

## Crew operation

In orbital coast, power the main bus, PLATFORM and COMPUTER, close their
breakers, select COMPUTER MODE **ASC**, then press **START COMP**. The two
readouts beside the existing retro-velocity proxy show ft/s:

| Readout | Meaning |
|---|---|
| PERIGEE DV | Tangential velocity to add (+) or remove (−) at the current perigee to reach the target apogee |
| APOGEE DV | Tangential velocity to add (+) or remove (−) at the current apogee to reach the target perigee |

These are burns at the specified apsis, **not immediate body-axis commands**.
Each answer assumes the other apsis is unchanged by that burn. Recompute after
the first maneuver before using the second answer. The computer does not yet
provide burn timing, steering, inclination correction, or an attitude cue.
The guide exercise powers and checks the program without performing a burn.

The readouts are explicitly classified as **proxies** for the IVI function;
their layout is estimated and they do not reproduce the historical three-axis
counter hardware. The existing retro-velocity proxy is retained.

## Runtime contract

- The existing powered START edge starts the computer latch. Mode changes
  discard an old answer; only ASC has an implemented subprogram. Other modes
  expose no orbit-adjust answer. CTCH-UP/RNDZ are not applicable to SC4;
  PRE-LN/RE-ENT remain unimplemented. `guid.comp.mode_implemented` remains false
  because none of the five complete modes is implemented.
- An accepted SECO must be at least 20 seconds old, and the mission must be in
  `insertion` or `orbit_coast`. The existing direct-orbit preset seeds its
  completed ascent events at GET 0, so it is already eligible. Normal launch
  uses the actual accepted SECO GET. The delay is a nominal early-design value.
- Sampling runs in the DEPENDENT stage, after Dynamics publishes the position
  and velocity for that GET. It updates at 0.5-second simulation intervals.
  The active program and post-SECO wait disable coarse coast steps, preserving
  this cadence under time acceleration. Pausing does not advance computations.
- The ideal ECI navigation tap keeps three double-precision components per
  vector. Platform power is required, but accelerometer/resolver interfaces,
  alignment error, drift, outages of individual sensors and navigation
  integration are not modeled.
- Each mission's insertion perigee/apogee initialize the target through both
  headless and scene construction paths. Gemini IV currently uses 162/282 km.
  These are the repository's insertion elements used as **scenario targets**,
  not recovered onboard guidance constants or the documented planned orbit.
- Outputs blank on computer/platform power loss, unsupported modes, later
  mission phases, invalid navigation, non-elliptic or Earth-intersecting orbits,
  and an opposite-apsis target that cannot be achieved by the stated burn.
  Computer power loss clears START; platform power recovery takes a fresh
  sample while the computer remains running.

`orbit_adjust_program.gd` derives osculating apsides using energy and angular
momentum, then differences the current apsis speed and the required transfer
ellipse speed. It uses the runtime's Earth radius and gravitational parameter.
The eccentricity vector avoids cancellation around circular orbits. J2 and
other forces may change the next measured orbit, but the answer itself is an
instantaneous two-body, impulsive-burn approximation. It has no flight-record
accuracy claim.

`guid.comp.program`, `status`, `output_valid`, `sample_get_s` and the four result
channels distinguish selection, readiness, the held result, and validity.
All bus quantities are SI; instruments alone convert velocity to ft/s.

## Checkpoints and validation

Guidance owns the held sample, its GET, prior mode and existing START history.
Restore only republishes that state. It neither consumes a pending START edge
nor samples navigation. Validation rejects malformed/nonfinite samples, unknown
statuses, bad mode indices, impossible apsides and future sample times before
mutating live state.

This is additive to mission data version 8 and runtime schema 1. Existing v8
saves without the new optional fields remain valid: no answer is displayed
until the next eligible sample. The existing v7 rejection remains unchanged.

Automated coverage includes independent high-precision apsis cases, orbital
phase/frame invariance, a known 5 m/s insertion shortfall, Kepler propagation
after the computed burns, circular and invalid inputs, installed controls and
display blanking, the guide procedure, power/mode/phase transitions, cutoff
delay, sample hold, pending START, legacy and fresh-runtime replay, malformed
saves, pause and 1000× time acceleration. These are software/math checks,
not historical flight or headset acceptance.

## Remaining computer work

| Mode / area | Still missing |
|---|---|
| PRE-LN | Original executor, diagnostics and memory checks; platform alignment and initialization |
| ASC | Boost steering, navigation integration, cutoff calculation, full attitude-error outputs and abort branches; SC4 coefficients and validation |
| CTCH-UP / RNDZ | Not flown on SC4 (SEDR 300 8-103/8-108); separate later-mission work, not missing Gemini IV programs |
| RE-ENT | Flown-version prediction and bank guidance, initialization constants, failure chronology and reference cases; until then a stand-in law (not the historical one) commands full lift while the computer runs in RE-ENT with ATT CONTROL at RE-ENT, and the cockpit bank selector is retired (`ctl.guid.bank_mode` is a row-less dev override) |
| OBC hardware / interface | Offline documented-instruction interpreter implemented; exact hardware ambiguities, physical MDIU/DCS/TRS interfaces, authentic displays and flight integration remain open |

The next source gate is a verified SC4 program/constant/address set or a clearly
chosen earlier reference revision with reproducible input/output cases. The
exact acquisition and execution requirements are in [OBC_EXECUTION.md](OBC_EXECUTION.md).
An earlier revision must remain separately identified; it cannot close the
Gemini IV flown-program gate.

## Executed checks (2026-09-22)

Godot 4.4.1 headless, Linux: **102 tests / 3,271 assertions passed**.
This comprises 91 focused tests across the new program, checkpoint, cockpit,
platform, clock, event-timer and guide/compiler suites, plus 11 existing
launch/checkpoint scenarios. The new guided procedure executes through the
installed controls in the program integration suite.

All 11 reference-ingestion/restriction Python tests pass. A broader Python run
passed 170 of 171 tests; its asset-integrity check fails on pre-existing missing
LFS textures/models/audio in this checkout. No asset-integrity, rendered panel,
full CI, historical-flight or hardware acceptance pass is claimed.
