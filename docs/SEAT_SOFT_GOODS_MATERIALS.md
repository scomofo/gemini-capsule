# Seat covering and restraint material delivery

Priority 5 continuation, September 22, 2026. Two material targets are now
runtime-ready: `PBR_SEAT_COVERING` and `PBR_RESTRAINT_WEBBING`. Each has a 256×256
base-colour, roughness and tangent-space normal map, with identical authoring and
runtime copies. Both installed seats consume the shared materials. Existing seat
and harness geometry, installation transforms and design-eye datums are unchanged.

## Source and confidence

The source is the existing NASM2022-02293 museum photograph, retrieved from its
recorded Smithsonian delivery URL and verified against SOURCE.txt SHA-256
`d8c9161a714b73b97d1db080e9472ce024231a25b5e55517a255ac4df85fa78f`.
Three 20×20 regions per material were visually identified on the actual covering
or strap surfaces, avoiding buckles and surrounding metal. The measurement records
contain exclusive crop bounds, RGB means, linear conversion, spread and provenance.

These are **photographic appearance estimates**. Illumination, white balance,
aging and exposure are not calibrated. Roughness (0.94 covering, 0.98 webbing),
subtle procedural microvariation and normal relief are explicit artistic estimates.
No physical weave pitch, measured BRDF, fabric specification or as-flown colour
is claimed. Runtime provenance retains `estimated` confidence.

Existing private-use authorization for NASM-derived assets applies. Both texture
sets are added to `reference/RESTRICTED.md`; no source photograph is added by this
change. These small reproducible tiles are stored as ordinary Git blobs through
four narrowly scoped `.gitattributes` patterns. Other LFS assets keep their policy.

## Runtime integration

`CabinMaterials` owns the two shared roles. `CabinSeatStructure` uses those roles
for its cushion and webbing surfaces. Texture colour replaces the previous scalar
tint. Local triplanar projection supplies texture coordinates for the existing
procedural profiles and ribbons, which have no authored UVs. The 0.25 m projection
tile is a visual choice, not a measured weave dimension. Missing maps retain the
previous fallback colours. The source image is never used directly as a texture.

## Reproduction and validation

With Pillow installed and the checksum-matching source JPEG hydrated:

```sh
python tools/author_seat_materials.py
```

The authoring script refuses another image or an LFS pointer. It derives each
sample from the recorded crop and invokes the existing deterministic map author.
The recorded licence comes from this photograph's own SOURCE.txt block.

- Both targets pass the repository's source and PBR asset validators.
- All six textures reproduce byte-for-byte; all six runtime copies match masters.
- Godot 4.4.1 headless: 17 tests / 459 assertions pass across material integration,
  seat structure, datum traceability and all-test-script compilation. Tests inspect
  the actual imported materials on both seat meshes and retain cushion-envelope,
  webbing-fit and closed-ribbon checks.
- Existing unhydrated exterior-material LFS pointers still produce load messages;
  their fallback behavior remains exercised. Existing material/orphan warnings remain.
- A rendered scene capture was attempted, but the environment rejected X11 display
  socket creation. No new rendered, headset or physical-material acceptance is claimed.

The run also exposed two prior integration debts: `abort_salvo` is now explicitly
silent because individual retro ignition events already produce their sounds;
five checkpoint-test locals now use explicit Variant types so independent script
compilation does not fail on inferred-Variant warnings. Neither changes mission truth.

## Remaining priority 5 work

This delivery closes the two material-target asset gaps. It does not promote
`GEO_SEATS`, `SOFT_SEAT_CUSHIONS` or `SOFT_RESTRAINTS` to final assembly readiness:
those still require the geometry deliverable and its acceptance. The source-backed
cabin installation dimensions remain unresolved. Sampled cockpit foley and new
reviewed/aligned historical recordings are still outstanding; synthesis has not
been relabelled as sampled sound. Headset acceptance remains assigned to the user.
