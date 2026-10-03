# Seat-view comparison against the S65 photographs — 2026-09-24

This is the last open M1C step (`docs/ROADMAP.md`): compare the rendered cabin with
the Gemini IV reference photographs in `reference/NASA-IMG/`
(`docs/GEMINI4_SEAT_VIEW_REFERENCES.md`). The result is qualitative. None of the
three photographs supports a metric overlay, and **no datum row changes**.

## Method

1. `tools/screenshot.tscn` in `reference` mode renders the three reference views,
   with both hatches open:

   ```
   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a -s "-screen 0 1600x900x24" \
     godot --path . --rendering-driver opengl3 --rendering-method gl_compatibility \
     tools/screenshot.tscn -- RENDER_DIR reference
   ```

   Each pose is a camera position, look target and image-up vector in the cabin
   frame (`REFERENCE_VIEWS` in `tools/screenshot.gd`).
2. The poses were fitted by hand over three render rounds. The landmarks were each
   photograph's visible structure, the direction the crew face, and the relative
   helmet sizes. The poses were not solved from correspondences: the photographs
   show too little rigid structure for that.
3. `python3 tools/seat_view_overlay.py RENDER_DIR OUT_DIR` puts each photograph
   beside its render, cropped to the photograph's aspect ratio. It also writes a
   50 % blend of the two.
4. The side-by-side sheets from this pass are in `docs/images/seat_view/`.

## What each photograph can show

The cabin model has no crew. In all three photographs the crew hide most of the
structure behind them.

### S65-29642: crew awaiting liftoff (NASA original, SHA-256 in the source record)

![S65-29642 beside its render](images/seat_view/ref_s65_29642_hatch_down.jpg)

**Pose reasoning:**
- Both crew are seen in profile, facing image-right and turned slightly toward
  the camera.
- The riveted centre sill runs along the top of the frame, carrying the latch
  fittings and a lamp.
- The only camera consistent with all of that, with image-up along the cabin +Y,
  is in the **right** hatch opening, forward of the helmets, looking aft and
  inboard beneath the sill. The near astronaut is then the pilot.
- Relative helmet sizes put the near helmet about 0.5 m from the camera and the
  far one about 1.3–1.4 m away. That is consistent with 0.84 m seat spacing
  seen from that opening.

**Unresolved:**
- The far astronaut's US flag patch is on the shoulder facing the camera. With
  the pose above, that is his right shoulder, and the Gemini IV suits are
  generally described as carrying the flag on the left.
- Either the patch placement is misremembered or the NASA original is itself
  mirrored. The reference note already warns about mirrored copies of this image.
- Until the orientation is settled against a second source, this photograph
  cannot decide left/right questions.

**Agreement:**
- The centre sill falls toward image-right, which is forward. In the model, the
  hatch forward edge dips toward the nose (`hatch_tilt_deg` 20°), so the sense
  agrees.
- The slope angle itself is mixed up with the camera's perspective and is not a
  measurement.

**Not comparable:** the seats, panels and side banks are all hidden by the crew.

### S65-29650 / 65-H-274: fisheye, white room (simulated exercises, Pad 19)

![S65-29650 beside its render](images/seat_view/ref_s65_29650_fisheye_aft.jpg)

**Pose reasoning:** the camera is on the hatch side in the white room, with the
nose section at the bottom of the frame and both hatches open. The render uses a
120° rectilinear lens, and the photograph is a circular fisheye, so the two
frames differ in scale away from the centre.

**Agreement (topology only):**
- The two crew sit side by side beneath the two openings.
- The hatches open outward to either side.
- The nose is on the far side of the cabin from the hatch hinges.

**Not comparable:**
- The model has no exterior hull, R&R section or white room.
- The lens model is unknown.
- This photograph shows the simulator configuration, not the flight article.

### S65-30548: in flight, from the command pilot's seat toward the pilot

![S65-30548 beside its render](images/seat_view/ref_s65_30548_across.jpg)

**Pose reasoning:**
- The pilot's face is seen from below, with his head centred.
- The right hatch window's frame and its copper-coloured seal arc across the
  top-left corner.
- A light-grey box with a fastener sits in the lower left, forward of and below
  his head.
- The fitted camera is low at the command pilot's side, looking up and inboard.

**Agreement:** with the pose fitted to the pilot's head, the model's right-hatch
window lands in the same image quadrant, top-left (forward and above his head).

**Candidate discrepancy (not a measurement):**
- In the photograph, the frame arc is large and close. It spans the corner from
  the top edge to about 60 % of the way down the left edge.
- From any command-seat camera that keeps the pilot's face centred, the model's
  window appears small and further away.
- So either the camera was nearer the window than a seated command pilot's hands
  put it, or the model's window sits higher or further outboard than the real one.
- The grey box in the lower left has no counterpart in the model at that position.
- The window row stays as sourced (register D7 extent, `window_offset_along`
  `[estimated]`). This is logged as a lead for the window installation position,
  not a correction.

S65-30549 is the same scene a moment later and adds nothing independent. S65-27493
(simulator, portrait) is not paired with a render.

## Outcome for M1C

- The seat-view comparison has now been done with the three reference photographs.
- The acceptance line "window and major panel edges align with seat-view reference
  imagery within the confidence of the source" is met only in the sense that the
  source's confidence is qualitative:
  - no photograph shows a panel edge the crew don't hide;
  - the one window view agrees in direction and raises one lead (window
    installation position);
  - S65-29642's left/right orientation needs a second source before it can be
    used for handedness.
- Metric seat-view calibration still needs a solved camera with visible rigid
  structure. That would be a photograph of an empty SC-4 cabin, or of the NASM
  article taken from a known position. None of those is in the repository.

## Follow-up check, 2026-09-29

Both leads were revisited without the photographs. The reference JPEGs are Git LFS
pointers in this checkout and could not be fetched, so nothing below is a measurement.

**S65-29642 handedness (settled 2026-09-29 from the photograph).**
- The print is not mirrored: the red tag at top left reads "RE..." with normal-handed
  letters (R bowl and E arms open to the right).
- Both crew face image-right. A person seen in profile facing image-right, in an
  unmirrored print, shows the camera their *right* side. So the camera is on the crew's
  right, at the pilot's (right) hatch, which is where the fitted pose already puts it.
  The fitted pose is therefore not mirrored.
- The far crewman's flag is on the camera-facing (his right) shoulder, canton toward his
  front. That contradicts the web summaries that put the flag on the left shoulder
  (`[described]`, above), so the photograph is the better evidence for this suit and the
  summaries are not relied on for handedness. The near crewman's flag is out of frame.
- No change to the pose is needed. The remaining photo-fit error is the position, not the
  hand.

**S65-30548 window position.** No new information without the image. The lead
stands: the window frame in the photograph looks larger and nearer than any seated
command-pilot camera puts the model's window. The S65-29642 handedness is now settled and
needs no correction; this lead still needs `tools/seat_view_overlay.py` run against the image.

## Re-run after the seat re-pitch, 2026-09-29

`tools/screenshot.tscn` in `reference` mode and `tools/seat_view_overlay.py` were re-run on
`main` after the 34 deg re-pitch, torso-length and seat-width changes (renders not committed;
the sheets in `docs/images/seat_view/` are the earlier ones). Qualitative only.

- **S65-29642:** the render from the right hatch shows the reclined seat with the pan
  rising toward the panels. The model has no crew, so posture cannot be compared; the
  camera side and direction agree with the photograph. No change.
- **S65-30548:** the window in the render is still smaller and further from the camera
  than the photograph's frame and copper seal, which fill the top-left. The window
  installation lead stands with the current seat. It is not a measurement, and no datum row
  changes.

## Original-asset repeat, 2026-10-01

The original non-archival LFS payloads were materialized and verified against
their committed pointer sizes and SHA-256 values: 120 files, approximately
240 MiB. The three NASA/JSC archival audio masters remain excluded, matching
the runtime screenshot job. They are not needed for this visual comparison.

The unchanged `tools/screenshot.gd` at baseline `03ae202` produced all six
design-eye seat views, three photo counterparts and eleven inspection views
with Godot 4.4.1 / Mesa OpenGL compatibility rendering at 1600×900. Import
and rendering completed with no engine or script errors. The three original
photographs match the hashes in `reference/NASA-IMG/SOURCE.txt`. The new
side-by-side and 50% blend sheets were reviewed; the older checked-in sheets
above have not been replaced. The capture script's SHA-256 was
`46d869c887d817301e554ba969e45e2cc84c983ae9be353a37c8e7316e07b542`.

- **S65-29642:** the original red tag's lettering supports the earlier
  unmirrored interpretation. The view remains consistent with a camera on
  the crew's right. Missing crew occlusion prevents seat-envelope and panel-edge
  alignment claims.
- **S65-29650:** the model retains the paired openings and outward-opening
  hatches. The 120° rectilinear render cannot match the circular fisheye's
  scale or framing. The photograph's simulator configuration, exterior
  structure, cables and crew further limit comparison.
- **S65-30548:** the original still shows a much larger frame/seal arc in the
  upper-left than the rendered window. The window installation lead remains
  unresolved. Both the fitted camera and the tool's 90° open-hatch assumption
  need checking before assigning this difference to the datum. S65-30549
  corroborates the visible configuration, not an independent camera solve.
- **Appearance:** the delivered materials are now visible, including texture
  relief. Broad, brightly lit plate areas and sparse interior detail remain
  realism review leads. The museum-derived material records and the period
  photographs have different lighting and exposure; darkening sourced albedo
  to match a shadowed film frame would not be supported by this comparison.

The next bounded comparison should preserve the camera poses and datum while
recording separate open/closed hatch variants for S65-30548. Resolve the
visible frame's identity and configuration before attempting a window-position
correction. The current photographs do not establish new dimensions.

The existing capture tool also warns that `LampTest` is absent from
`controls.csv`, so that staging action is skipped. These are captures of
the powered flight's actual indications, not proof that every lamp was tested.

## Hatch-configuration gate, 2026-10-03

The earlier tool applied 90° open leaves to every reference view, including
the S65-30548 in-flight counterpart. Its reference defaults now distinguish
the prelaunch/simulator openings from the closed-leaf in-flight configuration.
`reference-variants` preserves the old 90° setup as a labelled comparison.
Camera poses, lens models, datum and source assets are retained. Simulation
time is frozen across the captures rather than advancing between frames.

| Original photograph | Current counterpart |
| --- | --- |
| S65-29642, open prelaunch configuration | [Comparison](images/seat_view/hatch_configuration/ref_s65_29642_hatch_down_side.jpg) |
| S65-29650, open simulator configuration | [Comparison](images/seat_view/hatch_configuration/ref_s65_29650_fisheye_aft_side.jpg) |
| S65-30548, closed-leaf in-flight configuration | [Comparison](images/seat_view/hatch_configuration/ref_s65_30548_across_side.jpg) |
| S65-30548, legacy 90° open variant at the identical pose | [Comparison](images/seat_view/hatch_configuration/ref_s65_30548_across_open90_side.jpg) |

The [capture record](images/seat_view/hatch_configuration/reference-captures.json)
contains original-photo and render SHA-256 hashes, numeric camera and hatch
transforms, viewport, FOV, engine/renderer, datum/script hashes and each frame's
GET (2756.09999999782). The four rendered files match their hashes. The two
in-flight variants have exactly equal camera transforms, source-photo hashes,
FOV, viewport and GET; their recorded hatch transforms differ.

Closing the leaves moves the visible window surround nearer the top/left
and changes its projected extent. This confirms that the old blanket hatch
assumption confounded the installation-position review. The close frame/seal
in the original still cannot be metrically aligned with this hand-fitted
camera, and the grey equipment box remains unmodelled. No datum row or source
confidence has been promoted. M1C still needs source-supported crew/panel/window
planes and a solved camera with visible rigid landmarks.

Reproduce with a display and Godot 4.4.1:

```sh
godot --xr-mode off --path . --audio-driver Dummy --rendering-method gl_compatibility --resolution 1600x900 tools/screenshot.tscn -- RENDER_DIRECTORY reference-variants
python3 tools/seat_view_overlay.py RENDER_DIRECTORY OUTPUT_DIRECTORY --variants
```

Rendering completed with no engine or script errors. Existing legacy-material,
V-Sync and absent-`LampTest` warnings remain. A separate displayed guide pass
completed GUI Find, checklist reading, actual control inputs, pad/checkpoint/
orbit replacement and comfort continuity with no detached-playback diagnostics.
It does not establish headset, audible-speech or metric cabin acceptance.
