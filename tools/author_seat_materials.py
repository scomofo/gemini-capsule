#!/usr/bin/env python3
"""Reproduce the two private-use photographic seat material sets.

Requires Pillow and hydrated reference/NASM/NASM2022-02293.jpg. Does not change
geometry, promote manifest states, or infer physical reflectance/weave dimensions.
Run from any directory: python tools/author_seat_materials.py
"""
from __future__ import annotations

import hashlib
import json
import subprocess
import sys
from pathlib import Path

from measure_material import mean_linear, parse_sample, spread
from promote_capcom_audio import _asset_block_for_filename

ROOT = Path(__file__).resolve().parents[1]
SOURCE = Path("reference/NASM/NASM2022-02293.jpg")
SOURCE_HASH = "d8c9161a714b73b97d1db080e9472ce024231a25b5e55517a255ac4df85fa78f"
REGIONS = {
    "seat_covering": ("PBR_SEAT_COVERING", 0.94, [(1875, 1979), (1918, 1824), (2772, 1146)]),
    "restraint_webbing": ("PBR_RESTRAINT_WEBBING", 0.98, [(1342, 1557), (1699, 1422), (3029, 1309)]),
}


def main() -> None:
    from PIL import Image

    source = ROOT / SOURCE
    if hashlib.sha256(source.read_bytes()).hexdigest() != SOURCE_HASH:
        raise SystemExit("Source must be the checksum-verified JPEG, not an LFS pointer or another reproduction")
    block = _asset_block_for_filename(ROOT / "reference/NASM/SOURCE.txt", SOURCE.name)
    if block["SHA-256"] != SOURCE_HASH:
        raise SystemExit("Source manifest checksum mismatch")
    image = Image.open(source).convert("RGB")
    if image.size != (4000, 2667):
        raise SystemExit("Unexpected image dimensions")
    for slug, (asset_id, roughness, centres) in REGIONS.items():
        samples = []
        for index, (x, y) in enumerate(centres, 1):
            box = (x - 10, y - 10, x + 10, y + 10)
            crop = image.crop(box)
            raw = crop.tobytes()
            rgb = [round(sum(raw[channel::3]) / 400) for channel in range(3)]
            sample = parse_sample(f"name=region_{index};srgb={','.join(map(str, rgb))};px={x}x{y};n=400")
            sample["region_xyxy_exclusive"] = list(box)
            samples.append(sample)
        record = {
            "asset_id": asset_id,
            "method": "srgb_region_mean_v1: arithmetic mean RGB of each explicit 20x20 crop from the decoded 4000x2667 JPEG, rounded to 8-bit integers, converted with IEC 61966-2-1 and averaged across regions. Photographic appearance estimate, not instrumented reflectance.",
            "sampled_date": "2026-09-22",
            "source": {"source_id": "NASM", "path": SOURCE.as_posix(), "sha256": SOURCE_HASH,
                       "url": block["Source URL"], "licence": block["Licence"], "restricted": True,
                       "image_size_px": list(image.size)},
            "samples": samples,
            "base_color_linear": mean_linear(samples),
            "sample_spread_linear": spread(samples),
            "roughness": {"value": roughness, "method": "Artist estimate for a matte museum-photo match; not a measured BRDF."},
            "metallic": {"value": 0, "method": "Nonmetallic covering/webbing appearance; no metallic component claimed."},
            "notes": "Museum object under uncontrolled lighting, not flight-era reflectance. No white-balance, illumination or aging correction. Grain, normal relief and 0.25m projection tile are provisional visual choices, not measured fabric or weave dimensions.",
            "reproduce": "python tools/author_seat_materials.py",
        }
        folder = ROOT / "art/materials" / slug
        folder.mkdir(parents=True, exist_ok=True)
        (folder / "MEASUREMENT.json").write_text(json.dumps(record, indent=2) + "\n")
        subprocess.run([sys.executable, str(ROOT / "tools/make_material_maps.py"),
                        "--asset-id", asset_id, "--size", "256", "--seed", "1965",
                        "--grain", "0.025", "--spread", "0.02", "--relief", "0.0004"], check=True)


if __name__ == "__main__":
    main()
