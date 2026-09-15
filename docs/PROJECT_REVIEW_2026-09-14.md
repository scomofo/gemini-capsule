# Project review — 2026-09-14

## Executive summary

Gemini Capsule is an unusually well documented simulation prototype. Its
strongest property is traceability: mission data, geometry, physics assumptions,
and acceptance gates are kept separate from runtime code and are covered by a
large automated test suite. The architecture also has a clear ownership model:
the fixed-step clock orders simulation stages, systems communicate through the
signal bus, and presentation reads published state rather than owning truth.

The project is not yet production-ready. That is consistent with its own
roadmap: much of the cabin remains estimated, headset acceptance is manual, and
visual assets are still being promoted through the provenance pipeline. The
most important engineering risks are checkpoint compatibility, fail-fast data
loading in the shipped runtime, and a long CI critical path.

## Review scope and method

This review covered the first-party GDScript under `src/` and `scenes/`, the
Python authoring and provenance tools, runtime data under `assets/data`, the GUT
and Python tests, project/export configuration, and GitHub Actions. The vendored
`addons/gut` implementation and binary art/reference contents were excluded
from source review.

Checks performed locally:

- compiled all Python sources with `python3 -m compileall -q tools tests/python`;
- ran the asset-tree guard;
- ran all 165 Python unit tests;
- inspected the CI workflow, scene/runtime composition, simulation clock and
  stage ordering, mission sequencing, dynamics, electrical, retro, recovery,
  interaction, and provenance tooling;
- inspected tracked-file and Git LFS state.

Godot was not installed in the review environment, and the Git LFS remote was
not configured. Consequently the GUT suite could not be executed locally and
one Python asset-pipeline test correctly rejected LFS pointer text in place of
PNG, GLB, and audio payloads. This is an environment limitation rather than
evidence of invalid assets.

## Architecture assessment

### Strengths

1. **Deterministic simulation boundary.** `SimClock` uses fixed steps, explicit
   stage ordering, a bounded render-frame workload, and a separately documented
   coarse-coast policy. This is a sound base for replay and numerical regression.
2. **Clear truth ownership.** Dynamics owns orbit, attitude, mass, and
   propellant; subsystem nodes publish derived state; presentation consumes bus
   values. This avoids scene-node transforms becoming accidental simulation
   state.
3. **Data-driven mission and cockpit.** Controls, channels, procedures, mission
   phases, spacecraft properties, and source fixtures are externalized. The
   project has validators and malformed fixtures rather than silently trusting
   those files.
4. **Evidence-aware development.** Estimated, derived, structural, and sourced
   values are distinguished in data and documentation. The ingestion and audio
   promotion tools verify provenance and hashes before making assets citable or
   runtime-ready.
5. **Broad test shape.** Tests cover units, subsystem chains, full scenarios,
   procedures, long-running soak behavior, source reconciliation, authoring
   tools, and repository structure. This is much stronger than relying only on
   unit-level numerical tests.

### Maintainability observations

- The first-party GDScript/Python surface is about 21,000 lines. Responsibilities
  are mostly cohesive, but `scenes/main.gd` is becoming a composition root,
  platform bootstrapper, input router, HUD formatter, and checklist controller.
  Future presentation features should be moved behind dedicated nodes rather
  than extending this file further.
- Autoload singletons make the runtime convenient but increase fixture cleanup
  obligations. The consistent `Bus.reset()` / `SimClock.reset()` pattern helps;
  new global state should follow the same explicit reset contract.
- Runtime JSON and CSV readers frequently use assertions. Assertions are useful
  for CI-owned canonical data, but user-facing checkpoint and startup failures
  need actionable errors rather than an abrupt assertion failure.

## Findings and recommendations

### Implementation update

The checkpoint recommendations below are implemented by `SimRuntime`: restore
now validates integral version metadata, mission identity, and every nested
restore contract before mutation. It checks required owner state, vector
lengths, finite numbers, known configurations, and control property types while
preserving documented optional defaults and legacy event arrays. Save uses a
verified temporary file and recoverable replacement; both save and load recover
a backup-only interrupted transaction before proceeding, including through F9.
Negative tests cover incompatibility, malformed nested state, mutation safety,
backup preservation on failure, and file/control round-tripping.
`tools/preflight.py` implements the contributor preflight recommendation with
distinct prerequisite and test-failure exit codes and blocks when Git LFS cannot
be inventoried or its files cannot be read. A GUT test also checks that every
configured test script can compile, preventing silent loss of scenario coverage.
The full-mission JSON caller now explicitly types its decoded dictionary. The
remaining architectural and CI items are intentionally retained as follow-up
work rather than being conflated with checkpoint hardening.

### P1 — Checkpoint compatibility metadata was not enforced (resolved)

At review time, `SimRuntime.snapshot()` recorded both `schema_version` and
`mission_data_version`, but `restore()` validated only the schema and mission
identifier. A checkpoint from an older revision of the same mission could
therefore be accepted after phase tables, control semantics, system state, or
mission data changed. Restore now rejects incompatible metadata and malformed
top-level sections before it mutates runtime state.

**Implemented:** `mission_data_version` is validated before clearing the bus or
mutating any runtime owner. Restore returns a success/failure outcome and retains
a diagnostic message so the desktop/VR entry point can report why a checkpoint
cannot be loaded. Regression tests cover data-version mismatch, malformed JSON,
and proof that a rejected restore does not mutate live state.

### P1 — Checkpoint writes were not failure-safe (resolved)

At review time, `save_checkpoint()` did not verify that `FileAccess.open()`
succeeded and wrote directly to the final path. A full disk, interrupted write,
or platform filesystem error could destroy the last usable checkpoint. Save now
verifies a temporary file before replacement and preserves a recoverable backup.

**Implemented:** save writes to a sibling temporary file, flushes and closes it,
validates that it can be parsed, and installs it with a recoverable replacement.
Load and save return errors to the caller instead of asserting, and the main
scene reports those diagnostics.

### P1 — Runtime data failures are generally process-fatal

Mission, atmosphere, mass-property, thruster, electrical, communications, and
procedure loaders assume repository-controlled files and mostly assert on open
or parse failures. That is reasonable in tests, but exported builds can also see
missing imports, incomplete packaging, storage corruption, or hand-edited
mission content.

**Recommendation:** centralize JSON/CSV loading in a small validated data-loader
layer that returns typed errors with the resource path and violated invariant.
Keep strict startup failure, but surface one diagnostic screen and a nonzero
automation exit rather than cascading null access or assertion messages.

### P2 — CI feedback is comprehensive but slow and partly duplicated

The main GUT job is budgeted for 45 minutes, screenshots wait on that job, and
multiple jobs separately download/cache and import the same Godot version.
Coverage is broad, but a regression in a small unit can take a long time to
surface and screenshot feedback sits behind the full suite.

**Recommendation:** split fast unit/data-contract tests from long scenarios and
soak tests; publish JUnit results for both; let rendering depend on import plus a
small scene smoke test rather than every scenario; and record duration trends.
Keep the existing conservative docs-only classifier and independent panel QA
gate, which are good fail-safe choices.

### P2 — Test coverage is extensive but not measured

The suite protects many named behaviors, yet there is no coverage report or
explicit inventory mapping runtime modules to tests. Important negative paths
such as failed checkpoint I/O, malformed canonical runtime JSON, and recovery
from incompatible saved state are easy to miss.

**Recommendation:** add a lightweight test-ownership matrix (module, primary
test, negative-path test) even if GDScript line coverage is not introduced.
For Python, add branch coverage with a checked-in threshold after establishing
a baseline. Prefer risk-based thresholds over pursuing 100% line coverage.

### P2 — `main.gd` is approaching a change hotspot

The main scene script currently performs runtime assembly, XR lifecycle setup,
desktop fallback, control population, comfort/checklist construction, checkpoint
keyboard handling, and a large per-frame HUD string build.

**Recommendation:** extract a session/bootstrap node and a HUD presenter first.
This will make startup failures testable without rendering and prevent XR,
checkpoint, and checklist changes from colliding in the same file.

### P3 — Python tooling has repeated provenance/CSV primitives

Audio derivation and direct promotion each implement closely related manifest
block parsing, source containment, cue lookup, hashing, temporary output, and CSV
replacement. The implementations are careful, but duplicated policy can drift.

**Recommendation:** move these primitives into a dependency-free internal
module under `tools/` and retain command-specific policy in the two entry points.
Tests should continue exercising each CLI boundary as well as the shared helper.

### P3 — Local onboarding does not offer a single preflight command

The README documents Godot import and GUT commands, while CI additionally runs
the Python provenance suite and specialized gates. Contributors can easily run
only a subset or encounter opaque LFS-pointer failures.

**Recommendation:** add a `tools/preflight.py` or `Makefile` target that checks
the exact Godot version, reports whether required LFS objects are materialized,
runs Python tests, imports the project, and optionally runs GUT. It should
distinguish missing prerequisites from test failures.

## Security and integrity notes

- The reference ingestion path validates identifiers and stored filenames,
  requires an explicit licence, hashes copied bytes, and refuses silent
  replacement. These are strong supply-chain controls for curated evidence.
- Audio acquisition requires HTTPS and constrains filenames. Promotion checks
  that bytes match `SOURCE.txt` before copying them into runtime assets.
- External downloads in CI are version-pinned but not checksum-verified.
  Checksums for Godot archives and action revisions pinned to commit SHAs would
  further reduce CI supply-chain exposure.
- No secrets, network listeners, dynamic code evaluation, or general-purpose
  subprocess execution were found in the runtime. Python invokes `ffmpeg` with
  an argument vector rather than a shell command.

## Suggested execution order

1. Make checkpoint validation and writes transactional, with negative-path
   tests.
2. Add a contributor preflight command that diagnoses Godot and LFS state.
3. Split fast and long CI feedback while preserving all current gates.
4. Extract bootstrap and HUD responsibilities from `main.gd`.
5. Consolidate shared provenance-tool helpers.
6. Continue the existing source-promotion and headset acceptance work; do not
   trade historical traceability for visual scope.

## Overall assessment

The project has a credible simulation architecture and excellent discipline
around historical claims. Its principal shortcomings are operational hardening
and delivery speed, not a need for wholesale redesign. Preserving the current
data contracts, deterministic tick stages, and evidence policy while improving
checkpoint safety and failure reporting should be the next engineering focus.
