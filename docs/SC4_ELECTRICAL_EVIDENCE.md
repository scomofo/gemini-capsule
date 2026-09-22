# Gemini IV Electrical Evidence

Implementation status: AGE/UMB support, protected outputs, MAIN TEST loading, opt-in synthetic trips, current balance and shared-source sag are implemented in the priority 4 PR stack. Historical calibration remains blocked. See [current acceptance and evidence gaps](PRIORITY4_ELECTRICAL_STATUS.md) and the [machine-readable evidence ledger](../reference/sc4_electrical_calibration_ledger.json).

This note records SC-4 electrical source findings; the implementation status above supersedes its original sequencing recommendations. It separates **source-backed topology/capacity facts** from values that remain modelling/tuning estimates.

## Primary sources

### SEDR 300 Volume I — Electrical Power System

Public scan:

- https://www.ibiblio.org/apollo/Documents/GeminiManualVol1.pdf

The SC-3/SC-4 electrical section explicitly states:

- four silver-zinc **main batteries**;
- three silver-zinc **squib batteries**;
- SC-4 uses **six 400 ampere-hour adapter-module batteries** in lieu of fuel-cell batteries;
- the adapter-module batteries and four main batteries feed the main bus;
- the three squib batteries feed the common-control bus and the two OAMS squib buses.

The manual's system-unit data gives:

| Battery family | Quantity on SC-4 | Capacity | Cells | Open-circuit voltage | Approx. wet weight |
|---|---:|---:|---:|---:|---:|
| Re-entry main battery | 4 | 45 Ah each | 16 | 28.8–29.9 V | 17 lb each |
| Squib battery | 3 | 15 Ah each | 16 | 28.8–29.9 V | 8 lb each |
| Adapter-module battery | 6 | 400 Ah each | 16 | 28.8–29.9 V | 118 lb each |

The squib batteries are described as high-discharge-rate batteries capable of maintaining 18 V for one second under a 75 A load.

### Gemini IV Mission Report — MSC-G-R-65-3

NASA NTRS:

- https://ntrs.nasa.gov/citations/19670095754

The mission report independently confirms that SC-4's adapter equipment section used a **six-battery silver-zinc module rather than fuel cells**, and that the remaining electrical configuration was substantially the SC-3 configuration.

Flight-performance evidence includes:

- electrical system performance was satisfactory;
- real-time accounting maintained an estimated **300–400 Ah mission margin**;
- re-entry batteries sometimes tested low before use, attributed to low battery temperatures of roughly 53–54 °F;
- once placed on the main bus from about retrofire minus five minutes through post-landing shutdown, re-entry battery performance was nominal;
- the squib batteries tolerated pyrotechnic transients with a reported minimum bus voltage of **20.75 V** during the observed event sequence.

## Important correction to the current runtime data

The original M3D implementation modelled three 400-Ah `main_batt_*` sources and two squib batteries, which did **not** match the source-backed SC-4 source inventory. The calibration pass replaced it with the inventory below (`assets/data/spacecraft/electrical.json`, families `reentry_main` / `squib` / `adapter`), with the adapter batteries removed from the network at equipment-section separation.

The source-backed physical source inventory is:

```text
re-entry main: 4 x 45 Ah
squib:         3 x 15 Ah
adapter:       6 x 400 Ah
```

However, **battery count is not automatically cockpit-switch count**. Before rewriting control labels or assuming one switch per battery, Figure 5-2 / Figure 5-4 for the SC-3/4 configuration must be used to establish crew switching/contactors and monitor-selector semantics.

## Values now safe to graduate from `[estimated]`

These values are directly supported by SEDR 300 Volume I for the SC-4 configuration:

- battery-family quantities;
- rated capacities above;
- 16-cell construction;
- open-circuit range 28.8–29.9 V;
- the role of adapter/main batteries on the main bus;
- the role of squib batteries on common-control/OAMS squib buses;
- approximate wet battery weights.

Graduating these values should preserve their original imperial/electrical units and page/figure locator in data provenance.

## Values that remain unresolved / should stay estimates

The public material reviewed here does **not** yet justify source-backed values for:

- equivalent battery internal resistance used by the simplified voltage-sag model;
- calibrated per-load continuous current for ACE, computer, platform, UHF, lighting, fans, etc. (GT-4 planning increments are now indexed separately in the evidence ledger);
- exact undervoltage trip/warning thresholds;
- detailed discharge curve vs state of charge and temperature;
- contactor resistance / diode drop;
- exact breaker ratings in the current generated fixture;
- crew switch grouping/labels for each source unless traced to SC-3/4 control figures.

Do not derive an undervoltage threshold merely from the crew seeing ~22–22.5 V late in flight; that is an observation, not a documented design trip point.

## Flight-derived validation targets

These are useful tests once the topology is corrected.

### SC4-ELEC-01 — source inventory

At a Gemini IV mission reset, source inventory must contain:

- 4 re-entry main batteries;
- 3 squib batteries;
- 6 adapter-module batteries;
- no operational fuel-cell source.

### SC4-ELEC-02 — mission phase source role

Before adapter separation, adapter batteries and re-entry main batteries must be capable of supplying the main bus according to the crew-switch/contact logic. After adapter separation, the adapter source must disappear from the network and re-entry main batteries must support the remaining mission/recovery load.

### SC4-ELEC-03 — squib isolation

Squib/common-control operation must remain logically isolated from ordinary main-bus loads except through the documented tie/emergency paths. A pyrotechnic firing must not be represented as an ordinary main-bus load spike.

### SC4-ELEC-04 — squib transient bound

A representative high-current squib event should remain powered with bus voltage behavior consistent with the mission report's observed **20.75 V transient minimum**. This is a flight-data validation bound, not a direct prescription for internal resistance.

### SC4-ELEC-05 — long-duration energy sanity

The model should be able to reproduce a four-day Gemini IV power profile without artificial depletion when using source-backed battery capacities and plausible/tuned loads. The mission report's 300–400 Ah remaining margin is a useful aggregate check once the load schedule is better sourced.

## Crew-debrief cross-check (secondary operational evidence)

Gemini IV crew debrief material reports qualitative/observed behavior consistent with the source model:

- re-entry main battery voltage progressively decreased late in mission, with readings around 22–22.5 V noted by the crew;
- squib battery readings began around the high-20-V range and decreased over the mission;
- adapter battery/load sharing was visible on stack-current indications during launch.

Use these observations for behavior plausibility, not as replacements for component specifications.

## Recommended implementation sequence

1. correct source families/counts/capacities in a small dedicated PR;
2. preserve internal resistance/load currents as explicitly tuned values;
3. add adapter-source removal at adapter separation if not already represented;
4. derive crew source-switch and meter-selector controls from the SC-3/4 electrical figures;
5. replace synthetic breaker labels/ratings only after SC-4 schedule evidence is indexed;
6. add flight-derived validation targets above;
7. only then tune voltage sag/load currents against Gemini IV mission/debrief behavior.

This lets the software become **topologically and energetically historical first**, without pretending the analog battery model is already component-accurate.
