# Mission and Procedure Testing Contract

This document defines how historical Gemini procedures, mission phases and
cross-system scenarios become repeatable automated tests. It complements
`ARCHITECTURE.md`, `PHYSICS.md`, `COCKPIT_DATA_CONTRACT.md`, and
`REFERENCE_POLICY.md`.

The objective is not merely to prove that code executes. A procedure test must
show that the simulator responds to crew actions and mission events in the same
causal order the documented spacecraft did, within the fidelity claimed for the
current milestone.

## 1. Test layers

Use the smallest layer that can prove the requirement.

| Layer | Purpose | Typical duration | XR required? |
|---|---|---:|---|
| Unit | Pure math, one control, one system rule | milliseconds | No |
| Procedure | Checklist/procedure actions across systems | seconds | No |
| Scenario | Multi-phase or long-running mission sequence | seconds–minutes with acceleration | No |
| Historical validation | Compare simulated outcome/timing with mission evidence | variable | No, unless visual/ergonomic |
| Hardware acceptance | Reach, controller interaction, comfort, audio, frame pacing | manual | Yes where applicable |

A manual hardware pass must never substitute for a repeatable procedure or
scenario test when the behavior can be asserted headlessly.

## 2. Sources and traceability

Every historical procedure test has:

- a stable test/procedure ID;
- mission/spacecraft variant;
- phase applicability;
- one or more source locators using `REFERENCE_POLICY.md`;
- preconditions;
- crew/automatic actions;
- expected observables;
- tolerance or timing window where appropriate;
- fidelity/status tag.

Procedure steps without a source are permitted only as explicit development
fixtures and must be tagged `synthetic`.

Recommended IDs:

```
G4-PRELAUNCH-POWER-001
G4-ORBIT-ACE-RATECMD-001
G4-RETRO-PREP-001
G4-RETRO-FIRE-001
G4-ENTRY-CHUTE-001
```

Do not encode source page numbers into the ID; sources can improve without
renaming the procedure.

## 3. Procedure data model

Procedure definitions should live under a mission-scoped data directory, for
example:

```
assets/data/missions/gemini_4/
  mission.json
  procedures/
    prelaunch_power.json
    orbit_rate_command.json
    retro_prep.json
    retrofire.json
    entry_chutes.json
```

A procedure should be data, not a GUT script containing an opaque sequence of
hard-coded node calls.

Illustrative schema:

```json
{
  "id": "G4-RETRO-PREP-001",
  "mission": "gemini_4",
  "phase": "orbit_coast",
  "fidelity": "functional",
  "sources": [
    {"id": "CREW-MAN", "locator": "page/step TODO"}
  ],
  "preconditions": [
    {"channel": "mission.phase", "equals": "orbit_coast"}
  ],
  "steps": [
    {
      "action": "set_control",
      "target": "L_RETRO_ARM",
      "value": "AUTO"
    },
    {
      "expect": "channel",
      "target": "seq.retro.arm",
      "equals": "AUTO",
      "within_s": 0.1
    }
  ]
}
```

The exact machine schema may evolve, but the semantic fields above must remain
representable.

## 4. Allowed actions

Procedure actions operate through the same public command surfaces as players
or mission automation. Tests must not mutate private system fields to simulate
crew actions.

Supported action classes should include:

| Action | Meaning |
|---|---|
| `set_control` | Move a stable cockpit control ID to a position/value |
| `press_control` | Press/release a momentary control |
| `pull_control` | Pull/hold/release a momentary mechanical handle, such as O2 HI RATE RECOCK |
| `pull_breaker` / `push_breaker` | Open / close a breaker. The checklist reads OFF / ON for a lever `switch_breaker` (every S/C 4 breaker) and PULL / PUSH for a push-pull `circuit_breaker` |
| `set_hand_controller` | Apply normalized attitude command for a duration |
| `set_translation_controller` | Apply translation command |
| `advance_time` | Run fixed-step simulation for a duration/rate |
| `wait_until` | Advance until an observable condition or timeout |
| `inject_mission_event` | Development/historical fixture for automatic event input |
| `load_checkpoint` | Start from a versioned scenario checkpoint |
| `set_channel` | Development fixture: writes a `ctl.*` command channel that has no control yet; allowed only in `synthetic` procedures |

`press_control` and `pull_control` use the target's public interaction method,
advance `SimClock` for `hold_s` (default 0.25 seconds), then call `release()`.
The hold must be finite and at least one fixed step (0.02 seconds). Validation
rejects incompatible control types before any step runs; a mechanical handle
must support `pull()` and `release()`. The runner adds no electrical power gate.

`oxygen_high_rate_check.json` is a functional SC-4 routing demonstration from a
normal orbit start: supply Main and Common Control power, verify the existing
suit-fan load, select HI RATE, then pull RECOCK to restore normal routing and
fan power. It uses real cockpit controls and works on either side of TR-5
without changing the mission clock. Its order is a simulator exercise, not a
transcribed flight checklist; the fan load is aggregated and the flow observable
is nominal demand, not delivered oxygen or reservoir depletion.

`inject_mission_event` is reserved for events external to crew control such as
ground command, booster timeline or recovery logic. It must not bypass the
subsystem that is actually under test.

## 5. Observables and assertions

Prefer assertions on authoritative truth or published Bus state, not visual
nodes.

Useful assertion types:

- exact state/enum equality;
- boolean state;
- numeric range/tolerance;
- monotonic increase/decrease;
- event occurred exactly once;
- event ordering;
- duration/timing window;
- conservation/quantity delta;
- subsystem powered/unpowered state;
- configuration/phase transition;
- snapshot/replay equivalence.

Visual instrument assertions should usually verify the source channel and the
instrument mapping separately. A screenshot is supplemental unless the gate is
specifically historical visual alignment/readability.

## 6. Timing semantics

Historical spacecraft procedures include both crew-paced actions and automatic
sequencing. Tests must distinguish them.

### 6.1 Crew-paced steps

For a crew action, test the causal result rather than an arbitrary reaction
speed unless the source specifies a timing requirement.

Example:

```
crew flips ACE POWER ON
→ electrical gate powers ACE
→ ACE reports available
```

The test may allow a small simulation-response window such as one or two fixed
steps.

### 6.2 Automatic events

Automatic sequencer events require explicit timing assertions when timing is
part of the documented behavior. Record:

- trigger GET/condition;
- expected event GET;
- allowed tolerance;
- source for nominal timing;
- whether timing is exact, derived, or estimated.

Do not silently widen a tolerance to make a failing test pass. A tolerance
change is a validation change and must be reviewed with its evidence.

## 7. Preconditions and checkpoints

Long mission procedures should not replay hours of mission history merely to
reach the test subject.

Use versioned checkpoints produced by the architecture snapshot contract.
A checkpoint records sufficient truth to resume deterministically and includes:

- schema version;
- mission data version;
- mission phase/event cursor;
- GET;
- dynamics state;
- system state;
- relevant control positions;
- deterministic seed/state.

Checkpoint provenance must identify how it was generated:

- `historical_initial_condition` — derived from sourced mission data;
- `simulation_checkpoint` — generated by a prior validated scenario;
- `synthetic_fixture` — intentionally constructed for a narrow test.

A procedure test must not present a synthetic fixture as historical state.

## 8. Procedure runner behavior

The runner should:

1. load/restore the declared start state;
2. validate procedure schema and cockpit IDs;
3. verify preconditions before the first action;
4. execute actions through public control/mission APIs;
5. advance only through the fixed-step clock;
6. collect timestamped observables/events;
7. fail immediately on impossible IDs/schema errors;
8. report assertion failures with GET, step ID, expected and actual values;
9. optionally emit a compact replay trace for debugging.

The runner must behave identically with no renderer or XR runtime present.

## 9. Mission phase transition contract

Each mission phase has explicit entry and exit semantics.

Recommended v1.0 phases:

```
prelaunch
launch
insertion
orbit_coast
retro_prep
retrofire
reentry
chute_descent
splashdown
```

The exact phase model may use subphases, but transitions must define:

- preconditions;
- one-time automatic events;
- configuration/mass/system changes;
- allowed crew controls;
- expected next phase(s);
- abort/error branches where modeled.

A scenario test must assert that a phase transition occurs exactly once and
that replay/restore around the boundary does not duplicate separation,
retrofire, chute deployment or other one-shot events.

## 10. Historical fidelity levels

Use a fidelity tag so test names do not overclaim accuracy.

| Level | Meaning |
|---|---|
| `structural` | Correct code path/state transition, placeholder parameters allowed |
| `functional` | Crew/system causality matches documented behavior |
| `timing` | Key event timing validated against source within stated tolerance |
| `dynamic` | Physical outcome validated against PHYSICS.md target/source |
| `historical` | Procedure, timing, configuration and outcome all traced to mission-specific evidence |

A test can pass at `functional` while still carrying estimated numerical data.
Roadmap status should report the highest validated level, not merely “passes”.

## 11. Negative and protection tests

Historical procedure coverage also requires tests for invalid actions where the
real system should prevent or neutralize them.

Examples:

- an unpowered instrument remains off even if its source channel is active;
- a guarded control cannot actuate until the guard is open;
- a breaker-gated load loses power when opened;
- RCS/OAMS command does not fire an unavailable system;
- phase-inappropriate one-shot sequence actions do not duplicate after restore;
- high time acceleration disables interactive controls where required;
- a mission procedure with the wrong spacecraft variant fails validation.

These tests are valuable because they catch accidental “everything always
works” simulator behavior.

## 12. Coverage metrics

Do not use a single “percent complete” number for mission fidelity. Report at
least:

- **procedure inventory coverage** — documented procedures represented;
- **automated procedure coverage** — represented procedures runnable headless;
- **functional pass coverage** — procedures passing functional assertions;
- **historical timing coverage** — procedures with sourced timing checks;
- **mission-phase coverage** — phases with at least one entry/exit scenario;
- **checkpoint/replay coverage** — critical boundaries tested across restore;
- **hardware acceptance coverage** — procedures/interactions manually exercised in XR where needed.

## 13. Minimum Gemini IV scenario ladder

Build end-to-end confidence progressively rather than starting with one giant
pad-to-splashdown test.

### Scenario A — powered cabin

- establish Gemini IV electrical configuration;
- power required control/instrument buses;
- confirm representative breaker/load behavior.

### Scenario B — orbit attitude maneuver

- start at validated insertion checkpoint;
- power/select ACE mode;
- command a documented-rate maneuver;
- verify attitude/FDAI/system result.

### Scenario C — retro preparation

- begin from orbit-coast checkpoint;
- execute sourced retro-prep controls;
- verify sequencing state and retro attitude readiness.

### Scenario D — retrofire to entry interface

- execute retrofire sequence;
- verify one-shot motor sequence/timing;
- validate resulting trajectory against PHYSICS.md target 3.

### Scenario D2 — ORB RATE arc and retrofire FREE

`tests/scenarios/test_orb_rate_retro_free.gd` (about 10 s headless):

- **Start and align.** Start at `orbit_coast` with the platform powered, then
  align at SEF with the ACE flying PLATFORM.
- **ORB RATE arc.** Select ORB RATE and coast a 20-minute arc at 1000x. The
  arc asserts that `guid.platform.target` pitch equals the residual between
  the 246.4 deg/hr preset and the local vertical's actual turn, computed from
  the flown state vectors, not hard-coded. Roll and yaw stay near zero.
- **Mid-orbit checkpoint.** Checkpoint mid-arc through `save_checkpoint` /
  `load_checkpoint` into a fresh runtime. The ORB RATE anchor and epoch
  survive, and the target is continuous to within the one-step guidance lag.
- **Retrofire.** Fly on through retro preparation (RCS activation, retro
  arming, adapter separation) to MAN FIRE RETRO. The first motor latches
  `guid.platform.auto_free` over the ORB RATE selection, and the reference is
  held inertially through the burn.
- **Mid-burn checkpoint.** A mid-burn checkpoint keeps the latch and the free
  reference.
- **Selector moved.** After the burn, moving the selector clears the latch,
  and the latch does not re-arm.

The burn is flown in the ORB RATE (small-end-forward) attitude, so the
scenario checks platform logic, not the retro trajectory (Scenario D).

### Scenario E — entry through splashdown

- restore at entry interface;
- exercise re-entry guidance mode;
- verify drogue/pilot/main/landing-attitude sequence;
- end in splashdown state.

Two procedures cover this rung and must stay distinct: `entry_chutes.json`
exercises the nominal lifting **capability** (RE-ENT mode, bank command),
while `entry_zero_lift_manual.json` reproduces the Gemini IV **flown**
procedure (manual zero-lift rolling entry in RE-ENT RATE CMD after the
onboard computer could not be used, `mission.json` `reentry_flown`). A
historical Gemini IV acceptance run uses the flown procedure; the nominal
one may not be silently substituted.

### Scenario F — full Gemini IV

Only after A–E are independently green, run scripted launch/insertion through
splashdown with time acceleration and checkpoints disabled except for debug.

## 14. CI gates

A mission/procedure PR should not merge if:

- a procedure references an unknown cockpit/control/channel ID;
- source-required fields are missing for a claimed historical/timing test;
- automatic event ordering is nondeterministic;
- a one-shot event duplicates across save/restore;
- procedure execution depends on render frame rate;
- headless and interactive results disagree in truth state;
- a tolerance or historical fixture changes without an explicit review note.

CI should produce a concise summary grouped by mission, phase and fidelity
level, with failing GET/step details.

## 15. PR checklist for mission/system work

Before declaring a mission slice complete:

- [ ] procedure IDs and source locators exist;
- [ ] preconditions and phase applicability are explicit;
- [ ] actions use public control/mission APIs;
- [ ] authoritative truth assertions exist;
- [ ] timing tolerances are sourced or explicitly estimated;
- [ ] negative/protection behavior is tested where applicable;
- [ ] save/restore across any new one-shot event is covered;
- [ ] scenario can run headless and deterministically;
- [ ] claimed fidelity level matches the evidence;
- [ ] manual XR/audio/visual gates are separated from automated results.
