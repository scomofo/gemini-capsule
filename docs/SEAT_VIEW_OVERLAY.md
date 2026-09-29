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

**S65-29642 handedness.**
- A second source (web search summaries citing NASM and Wikipedia; `[described]`)
  puts the US flag on the *left* shoulder of Gemini IV suits, the first missions to
  carry it. That matches the note above.
- Under that placement, the fitted pose is suspect. With a camera at the right
  (pilot's) hatch, the flag shoulders of both crew (their left) point away from the
  camera, and neither flag should show.
- Both flags would face the camera if it were at the *left* (command pilot's) hatch.
  In that case the near astronaut would be the command pilot, not the pilot, and the
  fitted pose is mirrored. The alternative is a mirrored print.
- To decide: open the image and check whether both suits, or only the far one, show a
  flag, and which way the visible collar and sleeve seams run. Then re-fit the pose
  from the correct hatch. Until then this photograph still cannot settle left/right.

**S65-30548 window position.** No new information without the image. The lead
stands: the window frame in the photograph looks larger and nearer than any seated
command-pilot camera puts the model's window. Re-check it after the S65-29642 pose is
corrected, because the same handedness assumption feeds both fits.
