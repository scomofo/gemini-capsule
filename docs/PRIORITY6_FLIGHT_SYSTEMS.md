# Priority 6: higher-fidelity flight systems

Implemented slices are **staged parachute deployment** and a **functional ASC
orbit-adjust computer subprogram**. These do not complete priority 6, historical
flight-dynamics validation, or headset acceptance.

## Current scope

| Workstream | Current implementation | Remaining gate |
|---|---|---|
| Computer programs | Powered functional ASC orbit-adjust reconstruction; offline OBC instruction runner with memory-image validation and replay; identified SC4 program 6444909 C; CTCH-UP/RNDZ correctly excluded for SC4 | Complete same-revision SC4 program/constants/address set, unresolved CPU details, physical interfaces and historical validation; see [computer program scope](COMPUTER_PROGRAMS.md) and [historical execution gate](OBC_EXECUTION.md) |
| Titan abort dynamics | Powered shutdown/abort consequences and state handoff | Titan mass/aero, engine tail-off, separation clearance and independently validated abort trajectories |
| Separation effects | Accepted one-shot events and configuration changes; R&R release now has its own timed event | Section mass/inertia changes, recoil, multiple-body motion and clearance validation |
| Parachute deployment | Separate normal/emergency pilot initiation, MDF delay, R&R release, reefed/disreefing/open states, crew LDG ATT and water-contact jettison | Pilot force, measured reefed drag, line stretch, opening shock, canopy/bridle dynamics and flight-record validation |

## Reviewed primary source

FAM, McDonnell **SEDR 300, Volume I**, Section XII, in
`reference/FAM/SEDR300-VOL1.pdf`. The source manifest records
[the original scan](https://www.ibiblio.org/apollo/Documents/GeminiManualVol1.pdf)
and SHA-256 `4206e4684fd24d35ade8242e9dceebc6466c6648cd7dc9b040f2101313c16907`.
Figures 12-2 and 12-4 and printed p. 12-11 were visually inspected for this slice.
Printed pages and PDF page numbers are different:

| Source locator | PDF page (1-based) | Implemented fact |
|---|---:|---|
| Fig. 12-2, p. 12-4 | 470 | Normal PARA initiates parallel 80-ms drogue-disconnect and 2.5-s electrical-delay paths; MDF propagation is 50-70 ms |
| p. 12-6 | 472 | Drogue, pilot and main cutter delays are respectively 16, 6 and 10 seconds from each deployment; LDG ATT is crew-operated after main disreefing |
| Fig. 12-4, p. 12-8 | 474 | Emergency pilot mortar has its own 0.5-s delay; MDF delay runs in parallel, not after pilot deployment |
| p. 12-11 | 477 | Drogue is initially reefed to 43% diameter; the disconnected drogue extracts the pilot |
| pp. 12-12, 12-14 | 478, 480 | Pilot stays attached to the R&R section during its separate descent |

The diagrams resolve an ambiguity in the p. 12-6 prose: the 2.5-s electrical
timer starts at PARA/EMERG actuation, in parallel with pilot initiation.
It is not restarted when the pilot appears.

## Timing and force contract

`mission.json` owns accepted deployment events and their absolute GETs. Normal
PARA exposes drogue release/pilot extraction at +0.08 s. Emergency retains
its +0.5-s pilot-mortar delay and the existing immediate cut-drogue abstraction.
Both paths expose MDF at +2.5 s, then R&R separation and main extraction at
+2.56 s. The 60-ms MDF increment is the midpoint of the documented 50-70-ms
range, not a Gemini IV measurement. Additional extraction travel is unresolved;
main deployment coincides with the modeled separation boundary. Events execute
on the existing 20-ms simulation grid and are latched once.
The accepted electrical chain still assumes successful completion; relay
dropout during the 2.5-s interval and individual pyrotechnic failures are not
modeled by this slice. Post-deployment lanyard cutters continue without power.

`recovery.gd` derives canopy progress from those accepted GETs, with a 1-ns
numerical comparison tolerance for JSON round trips. No second countdown owner
is introduced. Each drogue/main deployment first ramps toward its reefed drag
area, holds until the source-backed cutter delay, then ramps toward its full
area. Cutter action never resets drag to zero. Normal drogue drag stops at its
disconnect; the old drogue cannot reappear during main inflation or after PARA
JETT. Pilot reefing continues on the discarded R&R section after separation and
does not act on the landing module.

The force model remains a surrogate:

| Parameter | Value | Evidence status |
|---|---:|---|
| Drogue full / reefed CdS | 1.6 / 0.3 m² | Estimated |
| Main full / reefed CdS | 386 / 40 m² | Estimated |
| Drogue inflation and post-cutter ramp | 2 s each | Estimated |
| Main inflation and post-cutter ramp | 4 s each | Estimated |
| Pilot force | Omitted | Uncalibrated; attachment/stage is represented separately |
| R&R mass, recoil and detached-body integration | Unchanged / omitted | This slice adds sequence and attachment state only |

The manual's reefing percentages are **not** treated as measured CdS ratios.
No opening-load or historical descent-time claim follows from these values.
The physical limitations remain visible in `aero.json` as well as this document.

`recovery.main_full_open` becomes true after the main cutter delay and its
estimated expansion ramp. Both landing procedures wait for that signal before
asking for LDG ATT. LDG ATT itself retains the existing electrical/crew path;
no unsourced automatic deployment or new hardware interlock is introduced.

## Checkpoints and validation

Mission data version **8** rejects v7 saves before mutating live state because
the old simultaneous pilot/main chronology cannot safely be reinterpreted.
The three shipped checkpoint fixtures are regenerated by the pad-to-splashdown
scenario, not relabelled by hand. The runtime snapshot schema remains version 1.

Regression coverage in `test_recovery_stages.gd` includes normal and emergency
timelines, future event times, the reefed plateau and continuous cutter boundary,
power loss after deployment, pause/time acceleration, restores before and after
extraction and during reefing, free-descent replay through full opening, and
atomic rejection of an obsolete save. `test_recovery_controls.gd` continues to
exercise installed controls, power/arm rejection and jettison. Entry and full
mission scenarios exercise the changed drag through splashdown and checkpoint
resumption; both data-driven entry procedures wait for full opening.

The initial validation also exposed inherited prerequisites:
the prior electrical slices had undeclared output channels, and five checkpoint
test locals inferred Variant under a warnings-as-errors configuration. Their
registry/type declarations are repaired without changing electrical behavior or
weakening the registry/compiler gates.
The event-audio ledger now covers the prior abort-salvo event, and the passive
equipment inventory assertion includes CB8-14 and the 19 sequence-feed breakers
already present in the baseline. Geometry and interaction checks are retained.

No hardware, measured canopy loads or historical Titan trajectory validation is
claimed. The parachute work is the first priority 6 slice. The later computer
slice is documented separately in [COMPUTER_PROGRAMS.md](COMPUTER_PROGRAMS.md);
every workstream still has unresolved fidelity gates.

## Executed validation (2026-09-22)

Godot 4.4.1 headless on Linux:

- Targeted recovery, control, checkpoint, source-data, registry, compiler and
  presentation checks: **90 tests / 3,095 assertions passed**.
- Pad-to-splashdown, fresh-runtime checkpoint resume and shipped fixture checks:
  **3 tests / 129 assertions passed**.
- Lift-up, flown rolling entry, lift-down and manual chute control scenarios:
  **4 tests / 94 assertions passed**.

The GUT scripts are invoked with `-gconfig=` (to avoid implicitly running the
whole suite), `-gpre_run_script=res://tests/gut_pre_run.gd`, `-gexit`, and an
explicit comma-separated `-gtest=` list. The full-mission suite is
`res://tests/scenarios/test_full_mission.gd`; the additional entry and procedure
suites are `test_reentry.gd` and `tests/procedures/test_procedures_from_data.gd`.
Full GitHub CI, rendered appearance, sampled audio, hardware performance and
headset acceptance are separate evidence; no new visual or hardware pass is
claimed here. Local imports have missing LFS media and existing material/orphan
warnings, so the passing assertions are software evidence, not asset QA.
