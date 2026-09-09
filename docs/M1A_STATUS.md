# M1A implementation status

Implemented on this branch:

- Parameterized provisional cabin shell and seat envelopes.
- Explicit command-pilot seat anchor and design-eye datum.
- Three primary panel planes and two provisional window proxies.
- Main-scene player anchoring to the cabin datum.
- Visible provisional reach envelope.
- GUT coverage for datum invariants and panel-plane presence.
- Manual desktop/VR acceptance checklist in `docs/M1A_ACCEPTANCE.md`.

Outstanding before historical-accuracy claims:

- Replace crew-station TBD values in `reference/datum_sheet.md` with sourced dimensions.
- Validate panel/window alignment against seat-view reference imagery.
- Add `godot-xr-tools` hand interaction and the switch → bus → lamp vertical slice in M1B.
