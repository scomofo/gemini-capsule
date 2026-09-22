# Priority 4 electrical implementation and calibration status

Reviewed 2026-09-22. **Historical priority 4 acceptance remains blocked.**
The behavior below is implemented in the PR stack through the depleted-path
follow-up to #110; this is not a statement that those PRs are merged.
Headset acceptance remains deferred and separate.

## Implemented behavior

| Area | Implemented behavior | Evidence or model boundary |
| --- | --- | --- |
| Inventory and switching | 4 main, 3 squib, 6 adapter batteries; source controls, stack monitoring, separation | SEDR 300 Vol I Section V, S/C 3/4 figures |
| Feed topology | Four buses, two bus ties, protected squib Common Control outputs and adapter outputs | Fig. 5-4; ideal diodes, estimated resistance |
| Ground support | AGE feed, UMB selection, automatic prelaunch disconnect, flight inhibition | Documented topology/timing; estimated supply impedance |
| MAIN TEST | Shared load, selector indication, charge consumption, multiple TEST contacts | Documented circuit; 3 ohm load is estimated |
| Breakers | Manual feeds and opt-in overload/reset scenarios; handles follow trips | Nine synthetic thresholds; not historical trip behavior |
| Network accounting | Demand/delivery separation, collapse allocation, signed source currents, one shared squib terminal resistance | Analytical circuit regressions; constant-current approximation |
| Depletion and saves | Empty batteries supply/absorb no current while selected wiring remains; OFF opens selected paths; out-of-capacity saves rejected atomically | Simulator depleted-source boundary; no chemistry/damage claim |

The depletion follow-up also prefers blocked zero-current diode states. A healthy
Common Control supply cannot give a floating, depleted OAMS terminal a powered
indication through a reverse path. Bus ties can still supply Common Control
through a selected squib terminal when that battery is empty.

## Source findings and calibration blockers

The [evidence ledger](../reference/sc4_electrical_calibration_ledger.json) records
values, page locators, applicability limits and required evidence. The
[Final GT-4 Flight Plan](https://www.ibiblio.org/apollo/Documents/GT-4%20Flight%20Plan.pdf),
Section II pp. 20–21 (PDF pages 175–176), supplies useful planning targets:

| Planning quantity | Value | Interpretation |
| --- | --- | --- |
| Power-down baseline | 17.06 A | Aggregate continuous load; not the sum of today's nine modeled branches |
| PLAT increment in translation rows | 16.29 A | Additional planned operating load; equipment/mode mapping required |
| COMP increment in translation rows | 6.31 A | Additional planned operating load; not a measured branch rating |
| UHF T/R | 1.00 A | Duty-averaged planning current, not instantaneous transmit draw |
| Atlantic adapter consumption | 2115.17 Ah | Preflight plan through TR−5 at 97.32 h |
| Pacific adapter consumption | 2216.17 Ah | Alternate preflight plan through TR−5 at 103.26 h |

Page 20 specifies that other summary loads add to the power-down baseline, and
that adapter accounting starts two hours before launch, excluding ten minutes
after liftoff supplied by the main batteries. It also contains an inconsistent
main-battery total (185 Ah for four 45 Ah units); retain the independently
supported per-unit capacity. These planning values are transcribed for calibration
work, not silently substituted for live branch currents. Substituting 16.29 A into
the current generic platform branch would conflict with its untraced 10 A
synthetic threshold; that mismatch cannot establish a historical breaker rating.

| Requirement still open | Evidence needed to close it |
| --- | --- |
| Actual breaker ratings and trip behavior | S/C-4-effective circuit schedule, physical breaker mapping, applicable manufacturer curves/thermal conditions |
| MAIN TEST calibration | Shared resistor/shunt value and tolerance, or traceable test measurements at known battery conditions |
| Battery/feed analog model | Discharge curves against temperature/current/state of charge, resistance and diode-drop data |
| Mission consumption validation | Full duty-cycle/equipment mapping and source-switch schedule, followed by an energy replay against planning and observed flight data separately |

The incoming electrical schedule is an untraced candidate with inventory conflicts;
its historical label cannot graduate its ratings. The power-down configuration
transcription establishes operational positions, not ratings. The squib
75 A/one-second/18 V capability is a bound, not an exact internal-resistance
measurement. Reviewed source pages have not supplied the missing component data;
this is not a claim that no such documents exist.

## Acceptance boundary

Existing automated checks establish the implemented circuit and crew-control
behavior. They do not establish real thermal trip curves, temperature-dependent
battery performance, pyrotechnic fault energy or a calibrated four-day mission
energy profile. Constant-current loads, ideal wiring/diodes and fixed-step charge
integration remain modeling approximations. Passing these checks cannot close
historical calibration by renaming estimates.

The next historical acceptance requires the four evidence/mapping items above.
Until then, retain the explicit estimated/synthetic labels and keep synthetic
protection disabled by default. Cabin calibration remains the next product
milestone; headset checks remain assigned to the user.
