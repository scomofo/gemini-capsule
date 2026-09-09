# M1A PR summary

This branch turns the M0 placeholder box into a parameterized Gemini cabin/reach harness without treating provisional geometry as historical truth.

Key changes:
- parameterized cabin shell, seats, panel planes, and window proxies;
- command-pilot seat/design-eye datums drive player placement;
- visible provisional reach envelope;
- GUT tests for datum and panel-plane invariants;
- explicit desktop/VR acceptance checklist.

The datum sheet still contains TBD crew-station values, so exact panel/window alignment remains a manual/sourcing gate rather than a claimed result. M1B should add `godot-xr-tools` interaction plus the switch → bus → lamp vertical slice.
