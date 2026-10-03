# Current product gates (2026-09-22)

M4 physics is deep enough to pause as the *product* path. Do not open a
new dynamics slice until these gates have a recorded pass:

1. **Headset acceptance** — tick every row in [VR_ACCEPTANCE.md](VR_ACCEPTANCE.md)
   on Quest Link or SteamVR, following [HEADSET_RUN.md](HEADSET_RUN.md). Desktop-only XR code is not a shippable
   interaction path.
2. **M1C cabin calibration** — replace owner/estimated crew-station values with source-backed dimensions
   and align a seat-view screenshot against photographs.

**Completed:** the README screenshot exists at `docs/images/forward.png`.
CI also produces current seat/checklist captures. Issue #50's missing-file
description is stale; screenshot existence is no longer an outstanding gate.

The [replay and acceptance corrections](REPLAY_AND_ACCEPTANCE_FIXES.md)
repair software defects and the evidence workflow. They do not record a
hardware pass or promote the cabin's dimensional confidence.

Station-keeping residuals and source fixtures stay on the *validation*
track. They do not substitute for the gates above.

The [ROADMAP.md](ROADMAP.md) gate ledger records which milestone gates
were deferred with debt carried (M1, M3) and what discharges them; this
file stays the short version.

The [CB8-14 timer implementation](CB8_14_TIMER_IMPLEMENTATION.md) adds the
dedicated feed and live-liftoff start. The [abort and sequence-feed implementation](ABORT_AND_SEQUENCE_FEEDS.md)
adds functional SHUTDOWN/ABORT consequences and 19 protected sequence paths.
Its documented trajectory, relay, and calibration limits remain; neither
change records physical headset acceptance.

The [platform-power and attitude-indicator slice](PLATFORM_POWER_AND_ATTITUDE.md)
makes powered references and held FDAI indication functional. Cabin calibration
remains the next product milestone; instrument wiring does not resolve the
crew-station geometry source debt.

The [September 22 cabin calibration assessment](CABIN_CALIBRATION_20260922.md)
records the remaining dimensional evidence and the corrected independent-panel
measurement harness. Its synthetic checks do not close M1C/M3C.

The owner-approved [estimated cockpit data delivery](ESTIMATED_COCKPIT_DATA.md)
completes working seat/soft-goods assets and procedural sound data. Missing
historical dimensions no longer block that estimated working build. The
source-calibrated M1C result and headset acceptance remain separate gates.

The [2026-10-03 hatch comparison](SEAT_VIEW_OVERLAY.md#hatch-configuration-gate-2026-10-03)
closes the reference tool's blanket open-hatch assumption: the in-flight pose
has separate closed/90° open captures at identical cameras and frozen GET,
with original-LFS photo hashes and actual transforms recorded. It does not
close the window installation or crew-station dimensional calibration gate.
