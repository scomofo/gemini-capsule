#!/usr/bin/env python3
"""Record a material's values where a photograph cannot supply them.

`tools/measure_material.py` reads a diffuse surface off a reference image.
That method breaks on specular metals and on glass: what the photograph
records there is the environment the surface reflects, not the surface. Over
NASM2022-02298, 90% of patches on the Gemini conical section and 76% on the
cylindrical section contain a clipped channel, and region means run from near
zero to 170. A reading of 40 in that frame means the metal is reflecting a
black backdrop, not that the metal is dark.

So those materials are declared rather than sampled, and this tool records the
declaration in the same shape the validator already gates on: an explicit
`method`, and a non-empty `samples` list whose entries say where each number
came from instead of which pixels it was read from.

A declaration without a published citation is recorded with
`citation_pending: true` and is listed by `--list-pending`, so the debt is
visible and countable rather than dissolving into the file.

  python3 tools/declare_material.py --asset-id PBR_BERYLLIUM_SHINGLE \
    --srgb 182,182,182 --roughness 0.30 --metallic 1.0 \
    --basis "owner decision 2026-09-11" --pending-citation
"""
from __future__ import annotations

import argparse
import datetime as _dt
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))

from measure_material import (  # noqa: E402
    MANIFEST,
    MeasureError,
    manifest_target,
    srgb_to_linear,
)

METHOD_ID = "declared_reflectance_v1"


def parse_srgb(spec: str) -> list[int]:
    try:
        rgb = [int(v) for v in spec.split(",")]
    except ValueError as exc:
        raise MeasureError(f"--srgb must be three integers: {spec!r}") from exc
    if len(rgb) != 3 or not all(0 <= v <= 255 for v in rgb):
        raise MeasureError(f"--srgb must be three 0-255 values: {spec!r}")
    return rgb


def linear_of(rgb: list[int]) -> list[float]:
    return [round(srgb_to_linear(v / 255.0), 6) for v in rgb]


def unit(name: str, value: float) -> float:
    if not 0.0 <= value <= 1.0:
        raise MeasureError(f"{name} must be between 0 and 1, got {value}")
    return value


def pending_declarations() -> list[str]:
    """Asset IDs whose measurement record is a declaration awaiting a citation."""
    data = json.loads(MANIFEST.read_text(encoding="utf-8"))
    out = []
    for asset in data.get("assets", []):
        rel = asset.get("measurement_record")
        if not rel:
            continue
        path = ROOT / rel
        if not path.is_file():
            continue
        try:
            record = json.loads(path.read_text(encoding="utf-8"))
        except json.JSONDecodeError:
            continue
        if record.get("citation_pending"):
            out.append(asset["id"])
    return sorted(out)


def build_record(args, rgb: list[int]) -> dict:
    linear = linear_of(rgb)
    samples = [{
        "name": "declared_base_color",
        "srgb_8bit": rgb,
        "linear": linear,
        "basis": args.basis,
        "note": (
            "Declared, not sampled. In Godot a hex albedo is interpreted as sRGB and "
            "converted, so this sRGB triple is the authoritative form; the linear "
            "value beside it is what that converts to."
        ),
    }]
    record = {
        "schema": 1,
        "asset_id": args.asset_id,
        "method": (
            f"{METHOD_ID}: base colour and surface parameters declared from material "
            "identity rather than read off a photograph, because the surface is "
            "specular or transmissive and a photographic sample would record the "
            "environment it reflects."
        ),
        "declared_utc": _dt.datetime.now(_dt.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "basis": args.basis,
        "citation": args.citation or "",
        "citation_pending": bool(args.pending_citation),
        "samples": samples,
        "base_color_srgb_8bit": rgb,
        "base_color_linear": linear,
        "sample_spread_linear": 0.0,
    }
    if args.roughness is not None:
        record["roughness"] = {"value": unit("--roughness", args.roughness),
                               "method": args.roughness_method or args.basis}
    if args.metallic is not None:
        record["metallic"] = {"value": unit("--metallic", args.metallic),
                              "method": args.metallic_method or args.basis}
    for field, value in (("ior", args.ior), ("transmission", args.transmission),
                         ("alpha", args.alpha)):
        if value is not None:
            record[field] = value
    if args.note:
        record["notes"] = args.note
    return record


def build_transmissive_provenance(args, target: dict, record: dict) -> dict:
    """Provenance for a material that has no maps to author.

    tools/make_material_maps.py writes PROVENANCE.json for a pbr_set as a
    by-product of rendering its three maps, and records the authoring
    parameters that produced them. A transmissive material has no maps, so
    that route cannot reach it and the row would sit without provenance
    forever - not because nothing is known about it, but because the only
    writer was attached to a step it does not have.

    What is worth recording here is different in kind: not how pixels were
    generated, but which declared numbers the runtime reads and what consumes
    them. There is deliberately no source_id/source_file/source_sha256 trio.
    A declaration has no source image, and emitting empty fields would read as
    a missing source rather than an absent one.
    """
    return {
        "asset_id": args.asset_id,
        "authoring": METHOD_ID,
        "authored_by": "tools/declare_material.py",
        "measurement_record": target["measurement_record"],
        "measurement_method": record["method"],
        "consumed_by": target.get("shader_path", ""),
        "declared_values": {
            key: record[key]
            for key in ("base_color_linear", "roughness", "metallic", "ior", "transmission", "alpha")
            if key in record
        },
        "colour_space": {
            "base_color": "linear; a body tint, not a transmission term",
        },
        "basis": record["basis"],
        "citation": record["citation"],
        "citation_pending": record["citation_pending"],
        "no_source_image": (
            "Declared, not sampled. A photograph of a window records the reflection "
            "and the view through it, so there is no source frame to cite here. The "
            "citation this record still owes is to a specification, not to an image."
        ),
        "note": record.get("notes", ""),
    }


def main(argv=None) -> int:
    parser = argparse.ArgumentParser(description=__doc__,
                                     formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--list-pending", action="store_true",
                        help="list targets whose declaration still awaits a citation")
    parser.add_argument("--asset-id", help="PBR set ID from the M5A manifest")
    parser.add_argument("--srgb", help="base colour as three sRGB 0-255 values, e.g. 182,182,182")
    parser.add_argument("--basis", help="where these numbers come from; recorded verbatim")
    parser.add_argument("--citation", help="published citation, when there is one")
    parser.add_argument("--pending-citation", action="store_true",
                        help="mark the declaration as awaiting a published citation")
    parser.add_argument("--roughness", type=float)
    parser.add_argument("--roughness-method")
    parser.add_argument("--metallic", type=float)
    parser.add_argument("--metallic-method")
    parser.add_argument("--ior", type=float, help="index of refraction, for dielectrics")
    parser.add_argument("--transmission", type=float)
    parser.add_argument("--alpha", type=float)
    parser.add_argument("--note")
    parser.add_argument("--force", action="store_true")
    args = parser.parse_args(argv)

    if args.list_pending:
        pending = pending_declarations()
        for asset_id in pending:
            print(asset_id)
        print(f"{len(pending)} declaration(s) awaiting a citation", file=sys.stderr)
        return 0

    try:
        for required in ("asset_id", "srgb", "basis"):
            if not getattr(args, required):
                raise MeasureError(f"--{required.replace('_', '-')} is required")
        if args.citation and args.pending_citation:
            raise MeasureError("a declaration cannot both carry a citation and await one")
        if not args.citation and not args.pending_citation:
            raise MeasureError(
                "give --citation, or --pending-citation to record the debt explicitly. "
                "Declining to say which would hide an unsourced value."
            )
        # Declaring is the method a transmissive material needs, not one it is
        # excluded from: glass has no diffuse surface to photograph, which is
        # why measure_material refuses it and why this tool exists. The default
        # in manifest_target stays pbr_set so that refusal is unaffected.
        target = manifest_target(args.asset_id, kinds=("pbr_set", "transmissive_material"))
        rgb = parse_srgb(args.srgb)
        record = build_record(args, rgb)

        out = ROOT / target["measurement_record"]
        if out.exists() and not args.force:
            raise MeasureError(f"{target['measurement_record']} exists; pass --force to replace it")
        out.parent.mkdir(parents=True, exist_ok=True)
        out.write_text(json.dumps(record, indent=2) + "\n", encoding="utf-8")

        # Only for the kind with no map-authoring step. A pbr_set's
        # PROVENANCE.json is make_material_maps.py's to write, and it carries
        # the authoring parameters; overwriting it from here would drop them.
        provenance_out = None
        if target.get("kind") == "transmissive_material":
            declared = str(target.get("provenance_path", ""))
            if declared:
                provenance_out = ROOT / declared
                provenance_out.parent.mkdir(parents=True, exist_ok=True)
                provenance_out.write_text(
                    json.dumps(build_transmissive_provenance(args, target, record), indent=2) + "\n",
                    encoding="utf-8",
                )
    except MeasureError as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        return 1

    print(f"wrote {target['measurement_record']}")
    if provenance_out is not None:
        print(f"wrote {target['provenance_path']}")
    print(f"  base_color sRGB:   {record['base_color_srgb_8bit']}")
    print(f"  base_color linear: {record['base_color_linear']}")
    if record["citation_pending"]:
        print("  citation pending: listed by --list-pending until a source is recorded.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
