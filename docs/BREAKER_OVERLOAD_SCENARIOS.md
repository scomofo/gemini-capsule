# Synthetic breaker overload scenarios

Priority 4 follow-up: automatic branch opening, fault/reset consequences and
visible breaker state can now be exercised through the cockpit and checkpoints.
This is an opt-in **synthetic instantaneous threshold model**, not a historical
Gemini thermal or magnetic trip curve. Normal missions keep protection disabled.

## Use

Run `assets/data/missions/gemini_4/procedures/breaker_overload.json` with the
existing ProcedureRunner. This 15-step synthetic scenario powers ACE, injects an
overload, observes branch isolation, resets into the fault, clears it, and resets
successfully. The dedicated cockpit integration test runs the complete procedure.

- `ctl.elec.protection_enabled`: opt into threshold opening, default false.
- `ctl.elec.fault.<load_id>.extra_amps`: downstream constant-current overload,
  default zero. Finite values clamp to 0–100 A; non-finite values become zero.
  The fault exists independently of protection so source sag can be observed.
- `elec.load.<load_id>.demand_amps`: requested branch current after switch,
  breaker and inhibit gating. This is demand, not a calibrated current sensor.
- `elec.protection.enabled`: current protection mode.

On a real simulation step, a branch opens when its delivered current exceeds
its configured rating. Delivered current is separate from requested demand. Equality does not trip. An open,
switched-off or inhibited branch draws no fault load. No supply means no trip.
Fault current is accounted for over that step; the system then recalculates with
the opened breaker at zero elapsed time. Other branches remain connected.

The breaker command and physical handle stay synchronized through Bus updates.
Fault clearing does not close a breaker. The crew must reset it; a persistent
fault trips again on the next real step. Zero-time publication and checkpoint
restore do not consume pending trips. Existing command and charge snapshots
preserve fault settings, protection selection, breaker position and charge; no
new save schema or thermal state is introduced. Trip cause/history is not saved.

## Ratings and limits

`electrical.json` holds eight non-zero ratings, one per rated breaker control
(ACME INV, LIGHTS CABIN, LIGHTS ATT IND, AUDIO & UHF T/R 1 and 2, SUIT FANS 1
and 2, CABIN FAN, rated 5 A like the suit fans), and zero ratings (no automatic protection) for the two DC-DC
converters. The integration test checks that these agree. They are **not promoted to historical
ratings**. The INSTR, COMPUTER, SEQ and PLATFORM stand-in breakers were
retired once sheets 3-4 showed no such breakers. Missing, zero or invalid ratings receive
no automatic protection. Source-traced logic-only breakers are excluded because
their branch currents/ratings have not been calibrated.

This discrete overload approximation has no thermal accumulation, cooldown,
magnetic delay, arcing, hard-short impedance, wire damage or true current limiting.
Very large demand can collapse the lumped bus model. The
[current-balance follow-up](ELECTRICAL_CURRENT_BALANCE.md) allocates available
source current proportionally and permits threshold trips at zero bus voltage;
this still does not model real short-circuit or fault-energy behavior. Trip timing is one simulation
step, not a specified hardware response time. Do not use it to claim fault-energy
or flight protection fidelity.

Remaining priority 4: source actual breaker identities/ratings and applicable trip
curves, add thermal/fault physics against those sources, calibrate battery-test
resistance and source/load behavior. Headset acceptance remains separate.
