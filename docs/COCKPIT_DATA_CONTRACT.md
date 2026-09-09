# Cockpit Data Contract

This document turns `COCKPIT_SPEC.md` into a machine-oriented contract for M3B and later panel generation. `COCKPIT_SPEC.md` remains the human-readable master list; generated CSV/JSON must preserve the semantics defined here.

## 1. Stable identity

Every cockpit item has a permanent `id`. IDs are never reused for a different physical control or display, even if a later mission variant removes the original item.

Recommended pattern:

`<region>_<system>_<function>`

Examples: `L_ACE_PWR`, `C_ATT_MODE`, `L_FDAI`, `CB_L_CABIN_LTS`.

Scene node names may change; the stable ID must not.

## 2. Required fields

Every generated control/display record must include:

| Field | Required | Meaning |
|---|---:|---|
| `id` | yes | Stable cockpit identity |
| `spacecraft` | yes | Applicability, e.g. `4`, `5-7`, `8-12`, `all` |
| `panel` | yes | Canonical panel/region name |
| `type` | yes | Prefab family |
| `label` | yes | As-flown visible label or explicit `UNCONFIRMED` |
| `channel` | yes for functional items | Bus channel or channel prefix |
| `source` | yes | Source ID plus locator where available |
| `confidence` | yes | A/B/C/D per `COCKPIT_SPEC.md` |
| `status` | yes | `placeholder`, `implemented`, `validated` |
| `role` | yes | `historical` (realises its `spec_id`, counts toward inventory completeness), `proxy` (stands in for its `spec_id` with a different type/scale; never counts), `untraced` (plausible function, no spec row yet; `spec_id` must be `-`), `dev` (development helper; `spec_id` must be `-`) |

Geometry-driven generation also requires a transform source: measured/drawing coordinates or an explicitly provisional transform.

## 3. Type contracts

### Toggle switch

Required behavioural metadata:

- ordered positions and published values;
- rest position;
- momentary positions, if any;
- guarded state, if any;
- lever-lock requirement, if any;
- interaction axis/detent direction.

### Rotary switch

- ordered detents;
- wrap vs hard stops;
- published value per detent;
- knob rotation range;
- far-field step behaviour.

### Pushbutton

- momentary vs latching;
- normal/rest value;
- lamp channel if integral;
- guarded/covered behaviour if applicable.

### Circuit breaker

- electrical branch/load identifier;
- normal configuration;
- push-to-close/pull-to-open interaction;
- trip behaviour when simulated.

### Gauge/display

- input channel(s);
- source units and display units;
- calibration mapping/range;
- unpowered behaviour;
- mechanical limits/flags where visible.

## 4. Source and confidence rules

Confidence A requires a reproducible source locator and enough information to validate placement/label/behaviour. Confidence B may be implemented but cannot satisfy the <1 cm historical geometry gate by itself. Confidence C/D items must remain visually or metadata-marked as provisional in development tooling.

See `REFERENCE_POLICY.md` for conflict and graduation rules.

## 5. Geometry contract

Final panel placement must be data-driven rather than hand-authored. For each item record either:

- panel-local `x`, `y`, `z`, orientation and source locator; or
- a named drawing coordinate/station that the generator resolves deterministically.

All generated nodes must retain their `id` as metadata so automated QA can map scene nodes back to source rows.

A generator run must be deterministic: identical source data + generator version produces equivalent node transforms and bindings.

## 6. Variant handling

Do not duplicate whole panel definitions for minor mission differences. Use applicability/override records:

- baseline: spacecraft 4;
- variant changes identify added, removed, relabelled, relocated, or rebound items;
- a variant must never silently inherit an item known not to exist on that spacecraft.

Every variant override needs its own source/confidence.

## 7. Validation states

An item moves through these states:

### `placeholder`

May use estimated geometry or incomplete behaviour. Must not count toward historical-completeness metrics.

### `implemented`

Prefab exists, bus binding works, deterministic automated tests pass, and desktop actuation works.

### `validated`

Additionally:

- source/confidence satisfies the required milestone gate;
- placement/label/scale matches the accepted reference;
- required XR/manual interaction check passes;
- system/instrument behaviour passes its functional acceptance test.

## 8. Automated consistency gates

M3B tooling should fail CI when:

- IDs are duplicated;
- a functional record has no channel;
- a generated node has no matching master-spec record;
- a spec record expected in the active spacecraft variant produces no node;
- a channel is malformed or references an unknown system namespace;
- a confidence-A record lacks a source locator;
- a non-placeholder record lacks deterministic positions/ranges where its prefab requires them.

## 9. Panel completeness metrics

Report completeness separately; do not collapse everything into one percentage:

- **inventory completeness**: known spec rows represented by `historical` rows (`CockpitLayout.coverage()`; `proxy` rows are reported separately and never count);
- **functional completeness**: rows with working bus/system behaviour;
- **geometry confidence**: A/B/C/D distribution;
- **XR acceptance**: controls manually exercised on target hardware;
- **historical validation**: rows that have graduated to `validated`.

This prevents a visually populated but weakly sourced panel from being described as 100% complete.

## 10. Change discipline

A change to a stable control ID, channel meaning, position semantics, or variant applicability is a schema-level change. Update generator tests and dependent procedure tests in the same PR. Cosmetic mesh/material work does not change the contract unless it changes the physical interaction envelope or readable label.
