#!/usr/bin/env python3
"""Turn eyedropper readings into a validated M5A MEASUREMENT.json.

Every PBR set in the M5A manifest is gated on a measurement record with an
explicit method and real samples. This writes that record.

It deliberately does not open the source image. The reference photographs are
JPEGs, several are licence-restricted, and a decoder here would add a
dependency for no gain: you already have the image open in an editor to pick
sample points. What this does instead is the part that is easy to get wrong or
skip — sRGB to linear conversion, averaging, sample spread, byte-level
provenance of the file you sampled, and the restricted-source bookkeeping.

    python3 tools/measure_material.py \\
      --asset-id PBR_BERYLLIUM_SHINGLE \\
      --source-id NASM --source-file reference/NASM/NASM2022-02293.jpg \\
      --sample 'name=shingle_lit;srgb=178,180,172;px=1204x388;n=2500' \\
      --sample 'name=shingle_shadow;srgb=96,98,95;px=880x612;n=1600' \\
      --roughness 0.42 --roughness-method 'specular lobe width, visual match' \\
      --note 'Recovered article; re-entry weathering present.'

Writes art/materials/<slug>/MEASUREMENT.json and, unless it already exists,
PROVENANCE.json beside it.
"""

from __future__ import annotations

import argparse
import datetime as _dt
import hashlib
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
MANIFEST = ROOT / "assets" / "data" / "art" / "m5a_asset_manifest.json"
REGISTER = ROOT / "reference" / "RESTRICTED.md"
METHOD_ID = "srgb_eyedropper_v1"
# A licence is unrestricted only in these terms; anything else fails closed.
UNRESTRICTED = ("public domain", "cc0", "original work")


class MeasureError(Exception):
    pass


def srgb_to_linear(channel: float) -> float:
    """IEC 61966-2-1 transfer function. channel is 0..1."""
    if channel <= 0.04045:
        return channel / 12.92
    return ((channel + 0.055) / 1.055) ** 2.4


def parse_sample(spec: str) -> dict:
    """Parse 'name=x;srgb=R,G,B;px=WxH;n=N;note=...' into a sample dict."""
    fields: dict[str, str] = {}
    for part in spec.split(";"):
        part = part.strip()
        if not part:
            continue
        if "=" not in part:
            raise MeasureError(f"sample field {part!r} is not key=value")
        key, value = part.split("=", 1)
        fields[key.strip()] = value.strip()
    for required in ("name", "srgb"):
        if required not in fields:
            raise MeasureError(f"sample is missing {required}=: {spec!r}")
    try:
        rgb = [int(v) for v in fields["srgb"].split(",")]
    except ValueError as exc:
        raise MeasureError(f"srgb must be three integers: {fields['srgb']!r}") from exc
    if len(rgb) != 3 or not all(0 <= v <= 255 for v in rgb):
        raise MeasureError(f"srgb must be three 0-255 values: {fields['srgb']!r}")
    sample = {
        "name": fields["name"],
        "srgb_8bit": rgb,
        "linear": [round(srgb_to_linear(v / 255.0), 6) for v in rgb],
    }
    if "px" in fields:
        if not re.fullmatch(r"\d+x\d+", fields["px"]):
            raise MeasureError(f"px must look like 1204x388: {fields['px']!r}")
        sample["pixel"] = fields["px"]
    if "n" in fields:
        try:
            sample["pixels_averaged"] = int(fields["n"])
        except ValueError as exc:
            raise MeasureError(f"n must be an integer: {fields['n']!r}") from exc
    if "note" in fields:
        sample["note"] = fields["note"]
    return sample


def mean_linear(samples: list[dict]) -> list[float]:
    count = len(samples)
    return [round(sum(s["linear"][i] for s in samples) / count, 6) for i in range(3)]


def spread(samples: list[dict]) -> float:
    """Largest per-channel range across samples, in linear units."""
    worst = 0.0
    for i in range(3):
        values = [s["linear"][i] for s in samples]
        worst = max(worst, max(values) - min(values))
    return round(worst, 6)


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for block in iter(lambda: stream.read(1 << 20), b""):
            digest.update(block)
    return digest.hexdigest()


def is_lfs_pointer(path: Path) -> bool:
    with path.open("rb") as stream:
        return stream.read(40).startswith(b"version https://git-lfs")


def source_licence(source_id: str) -> str:
    manifest = ROOT / "reference" / source_id / "SOURCE.txt"
    if not manifest.is_file():
        raise MeasureError(f"reference/{source_id}/SOURCE.txt does not exist; ingest the source first")
    for line in manifest.read_text(encoding="utf-8").splitlines():
        if line.startswith("Licence:"):
            return line.split(":", 1)[1].strip()
    raise MeasureError(f"reference/{source_id}/SOURCE.txt records no Licence line")


def is_restricted(licence: str) -> bool:
    low = licence.lower()
    return not any(token in low for token in UNRESTRICTED)


def manifest_target(asset_id: str, kinds: tuple[str, ...] = ("pbr_set",)) -> dict:
    data = json.loads(MANIFEST.read_text(encoding="utf-8"))

    def walk(node):
        if isinstance(node, dict):
            if node.get("id") == asset_id:
                yield node
            for value in node.values():
                yield from walk(value)
        elif isinstance(node, list):
            for value in node:
                yield from walk(value)

    found = list(walk(data))
    if not found:
        raise MeasureError(f"{asset_id} is not in the M5A manifest")
    target = found[0]
    if target.get("kind") not in kinds:
        wanted = " or ".join(sorted(kinds))
        raise MeasureError(f"{asset_id} is a {target.get('kind')}, not a {wanted}")
    return target


def build_record(args, samples: list[dict], licence: str, digest: str) -> dict:
    record = {
        "asset_id": args.asset_id,
        "method": (
            f"{METHOD_ID}: sRGB values read with an image editor eyedropper over a stated "
            "pixel region, converted to linear with IEC 61966-2-1 and averaged. Values are "
            "scene-referred estimates from photography, not instrumented reflectance."
        ),
        "measured_utc": _dt.datetime.now(_dt.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "source": {
            "source_id": args.source_id,
            "path": args.source_file,
            "sha256": digest,
            "licence": licence,
            "restricted": is_restricted(licence),
        },
        "samples": samples,
        "base_color_linear": mean_linear(samples),
        "sample_spread_linear": spread(samples),
    }
    if args.roughness is not None:
        record["roughness"] = {
            "value": args.roughness,
            "method": args.roughness_method or "not stated",
        }
    if args.metallic is not None:
        record["metallic"] = {
            "value": args.metallic,
            "method": args.metallic_method or "not stated",
        }
    if args.note:
        record["notes"] = args.note
    return record


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--asset-id", required=True, help="PBR set ID from the M5A manifest")
    parser.add_argument("--source-id", required=True, help="reference source ID the samples came from")
    parser.add_argument("--source-file", required=True, help="repo-relative path to the sampled image")
    parser.add_argument("--sample", action="append", required=True, metavar="SPEC",
                        help="name=x;srgb=R,G,B;px=WxH;n=N;note=... (repeatable, at least two)")
    parser.add_argument("--roughness", type=float, help="estimated roughness 0..1")
    parser.add_argument("--roughness-method", help="how the roughness estimate was obtained")
    parser.add_argument("--metallic", type=float, help="estimated metallic 0..1")
    parser.add_argument("--metallic-method", help="how the metallic estimate was obtained")
    parser.add_argument("--note", help="free-text note recorded with the measurement")
    parser.add_argument("--force", action="store_true", help="overwrite an existing MEASUREMENT.json")
    args = parser.parse_args(argv)

    try:
        target = manifest_target(args.asset_id)
        if len(args.sample) < 2:
            raise MeasureError("give at least two samples; one reading is not a measurement")
        samples = [parse_sample(spec) for spec in args.sample]
        names = [s["name"] for s in samples]
        if len(set(names)) != len(names):
            raise MeasureError("sample names must be unique")

        source_path = ROOT / args.source_file
        if not source_path.is_file():
            raise MeasureError(f"{args.source_file} does not exist")
        if is_lfs_pointer(source_path):
            raise MeasureError(
                f"{args.source_file} is a Git LFS pointer, not image bytes. Run 'git lfs pull' "
                "and sample the real image; measuring a pointer file would record a fiction."
            )
        licence = source_licence(args.source_id)
        digest = sha256(source_path)

        record = build_record(args, samples, licence, digest)
        out = ROOT / target["measurement_record"]
        if out.exists() and not args.force:
            raise MeasureError(f"{target['measurement_record']} exists; pass --force to replace it")
        out.parent.mkdir(parents=True, exist_ok=True)
        out.write_text(json.dumps(record, indent=2) + "\n", encoding="utf-8")

        provenance = ROOT / target["provenance_path"]
        if not provenance.exists():
            provenance.write_text(json.dumps({
                "asset_id": args.asset_id,
                "source_ids": target.get("source_ids", []),
                "measurement_record": target["measurement_record"],
                "derived_from_restricted": record["source"]["restricted"],
                "notes": "Created by tools/measure_material.py alongside the measurement record.",
            }, indent=2) + "\n", encoding="utf-8")
    except MeasureError as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        return 1

    print(f"wrote {target['measurement_record']}")
    print(f"  base_color linear: {record['base_color_linear']}")
    print(f"  sample spread:     {record['sample_spread_linear']}")
    if record["sample_spread_linear"] > 0.25:
        print("  NOTE: samples disagree widely; check they are the same material and lighting.")
    if record["source"]["restricted"]:
        print(f"  {args.source_id} is restricted-reference. Maps authored from it belong in")
        print(f"  the derived-asset table in {REGISTER.relative_to(ROOT)}.")
    print("Next: author the three maps at one pixel size, deliver the runtime copies,")
    print("then promote the target to runtime_ready and run tools/validate_asset_pipeline.py.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
