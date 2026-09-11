#!/usr/bin/env python3
"""Author the three PBR maps of an M5A material set from its measurement.

The measurement decides the values; this decides only the variation around
them. ``tools/measure_material.py`` writes the mean linear base colour and the
roughness that were read off the reference, and this tool renders them into
the ``base_color`` / ``roughness`` / ``normal`` trio the asset validator
requires, at one shared pixel size, into both the master and runtime paths the
manifest names.

Everything is deterministic: the same measurement and the same ``--seed``
produce byte-identical PNGs, so a re-run is a no-op in the diff and a changed
map means a changed input.

PNG encoding is done here with ``zlib`` alone rather than through an imaging
library. The maps are flat-plus-noise, the repository has no imaging
dependency, and adding one to write a handful of bytes would be a poor trade.

  python3 tools/make_material_maps.py --asset-id PBR_CABIN_PAINTED_METAL \
      --size 1024 --grain 0.06 --relief 0.004
"""
from __future__ import annotations

import argparse
import json
import math
import struct
import sys
import zlib
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(Path(__file__).resolve().parent))
import corrugation  # noqa: E402
MANIFEST = REPO_ROOT / "assets/data/art/m5a_asset_manifest.json"

#: Written into PROVENANCE.json so a map can be traced to the authoring rule
#: that produced it, not merely to the measurement it used.
#: The authoring rule is derived rather than fixed, because one constant
#: cannot describe four combinations. It previously read
#: "flat_measured_plus_value_noise_v1" on every target, which was wrong twice
#: over for the declared metals: their values were declared, not measured, and
#: the Rene 41 normal came from corrugation, not value noise. A provenance
#: label that quietly misdescribes its own inputs is worse than none, because
#: it reads as a fact.
AUTHORING_VERSION = "v1"

#: Method prefixes the two recording tools write. Anything else is named
#: "unstated" rather than assumed measured: absence of a stated method is not
#: evidence of measurement, and this label is the one place a reader would
#: take it for one.
METHOD_ORIGINS = (
    ("declared_", "declared"),
    ("srgb_", "measured"),
)


def authoring_id(measurement: dict, normal_profile: str) -> str:
    """Name the authoring rule from what actually produced the maps."""
    method = str(measurement.get("method", ""))
    origin = "unstated"
    for prefix, name in METHOD_ORIGINS:
        if method.startswith(prefix):
            origin = name
            break
    normal = "corrugated_normal" if normal_profile == "corrugated" else "value_noise"
    return f"{origin}_albedo_plus_{normal}_{AUTHORING_VERSION}"

VALID_SIZES = (256, 512, 1024, 2048)

#: Corrugation options, packed into one string so a caller with a hard limit on
#: input count (GitHub workflow_dispatch allows ten) can pass them all.
CORRUGATION_KEYS = {
    "ridges": int,
    "seams": int,
    "corrugation_profile": str,
    "seam_width": float,
    "seam_depth": float,
    "pitch_mm": float,
    "tile_m": float,
    "bead_width_mm": float,
    "flat_mm": float,
    "depth_mm": float,
}


def parse_corrugation_spec(spec: str) -> dict:
    """Parse 'pitch_mm=38.10;flat_mm=12.70;depth_mm=6.35;tile_m=1.0'.

    Unknown keys are an error rather than a shrug: a typo in a dimension must
    not silently leave the default in place and produce a plausible-looking map
    at the wrong pitch.
    """
    out = {}
    for part in spec.split(";"):
        part = part.strip()
        if not part:
            continue
        if "=" not in part:
            raise SystemExit(f"corrugation field {part!r} is not key=value")
        key, value = (t.strip() for t in part.split("=", 1))
        if key not in CORRUGATION_KEYS:
            raise SystemExit(
                f"unknown corrugation key {key!r}; expected one of "
                f"{sorted(CORRUGATION_KEYS)}"
            )
        try:
            out[key] = CORRUGATION_KEYS[key](value)
        except ValueError as exc:
            raise SystemExit(f"corrugation {key}={value!r}: {exc}") from None
    return out


# --- PNG ---------------------------------------------------------------

def _chunk(tag: bytes, payload: bytes) -> bytes:
    return (
        struct.pack(">I", len(payload))
        + tag
        + payload
        + struct.pack(">I", zlib.crc32(tag + payload) & 0xFFFFFFFF)
    )


def encode_png(width: int, height: int, channels: int, pixels: bytes) -> bytes:
    """Encode 8-bit greyscale (1) or RGB (3) pixel bytes as a PNG."""
    if channels not in (1, 3):
        raise ValueError("only 8-bit greyscale and RGB are supported")
    if len(pixels) != width * height * channels:
        raise ValueError(
            "pixel buffer is %d bytes, expected %d" % (len(pixels), width * height * channels)
        )
    colour_type = 0 if channels == 1 else 2
    stride = width * channels
    # Filter type 0 (None) on every scanline: the images are noise, so the
    # adaptive filters buy little and cost determinism headaches.
    raw = bytearray()
    for y in range(height):
        raw.append(0)
        raw += pixels[y * stride:(y + 1) * stride]
    header = struct.pack(">IIBBBBB", width, height, 8, colour_type, 0, 0, 0)
    return (
        b"\x89PNG\r\n\x1a\n"
        + _chunk(b"IHDR", header)
        + _chunk(b"IDAT", zlib.compress(bytes(raw), 9))
        + _chunk(b"IEND", b"")
    )


# --- colour ------------------------------------------------------------

def linear_to_srgb(channel: float) -> float:
    """IEC 61966-2-1, the inverse of tools/measure_material.py's transfer."""
    channel = min(max(channel, 0.0), 1.0)
    if channel <= 0.0031308:
        return channel * 12.92
    return 1.055 * (channel ** (1.0 / 2.4)) - 0.055


def quantise(value: float) -> int:
    return min(255, max(0, int(round(min(max(value, 0.0), 1.0) * 255.0))))


# --- noise -------------------------------------------------------------

def _hash01(x: int, y: int, seed: int) -> float:
    """A deterministic value in [0, 1) for an integer lattice point."""
    h = (x * 374761393 + y * 668265263 + seed * 2246822519) & 0xFFFFFFFF
    h = (h ^ (h >> 13)) * 1274126177 & 0xFFFFFFFF
    return ((h ^ (h >> 16)) & 0xFFFFFFFF) / 4294967296.0


def _smooth(t: float) -> float:
    return t * t * (3.0 - 2.0 * t)


def value_noise(x: float, y: float, period: int, seed: int) -> float:
    """Tiling bilinear value noise in [0, 1); wraps on ``period``."""
    x0, y0 = math.floor(x), math.floor(y)
    fx, fy = _smooth(x - x0), _smooth(y - y0)
    x0, y0 = x0 % period, y0 % period
    x1, y1 = (x0 + 1) % period, (y0 + 1) % period
    top = _hash01(x0, y0, seed) * (1 - fx) + _hash01(x1, y0, seed) * fx
    bottom = _hash01(x0, y1, seed) * (1 - fx) + _hash01(x1, y1, seed) * fx
    return top * (1 - fy) + bottom * fy


def fractal(u: float, v: float, seed: int, octaves: int = 4, base_period: int = 8) -> float:
    """Sum of octaves in [0, 1), tiling over the unit square."""
    total = 0.0
    amplitude = 1.0
    norm = 0.0
    period = base_period
    for octave in range(octaves):
        total += amplitude * value_noise(u * period, v * period, period, seed + octave * 7919)
        norm += amplitude
        amplitude *= 0.5
        period *= 2
    return total / norm


def height_field(size: int, seed: int, octaves: int = 4) -> list:
    return [
        [fractal((x + 0.5) / size, (y + 0.5) / size, seed, octaves) for x in range(size)]
        for y in range(size)
    ]


# --- maps --------------------------------------------------------------

def base_color_png(size: int, linear_rgb, height, grain: float) -> bytes:
    """Flat measured colour, modulated by the height field, encoded to sRGB."""
    pixels = bytearray()
    for y in range(size):
        row = height[y]
        for x in range(size):
            gain = 1.0 + grain * (row[x] - 0.5) * 2.0
            for channel in linear_rgb:
                pixels.append(quantise(linear_to_srgb(channel * gain)))
    return encode_png(size, size, 3, bytes(pixels))


def roughness_png(size: int, roughness: float, height, spread: float) -> bytes:
    """Roughness is a non-colour channel: written linearly, no sRGB encode."""
    pixels = bytearray()
    for y in range(size):
        row = height[y]
        for x in range(size):
            pixels.append(quantise(roughness + spread * (row[x] - 0.5) * 2.0))
    return encode_png(size, size, 1, bytes(pixels))


def normal_png(size: int, height, relief: float) -> bytes:
    """Tangent-space normal from the height field by central difference.

    OpenGL convention (+Y up), which is what Godot expects. A flat surface
    encodes to (128, 128, 255).
    """
    pixels = bytearray()
    scale = relief * size
    for y in range(size):
        up = height[(y - 1) % size]
        down = height[(y + 1) % size]
        row = height[y]
        for x in range(size):
            dx = (row[(x + 1) % size] - row[(x - 1) % size]) * 0.5 * scale
            dy = (down[x] - up[x]) * 0.5 * scale
            nx, ny, nz = -dx, -dy, 1.0
            length = math.sqrt(nx * nx + ny * ny + nz * nz)
            pixels.append(quantise((nx / length) * 0.5 + 0.5))
            pixels.append(quantise((ny / length) * 0.5 + 0.5))
            pixels.append(quantise((nz / length) * 0.5 + 0.5))
    return encode_png(size, size, 3, bytes(pixels))


# --- manifest glue -----------------------------------------------------

def asset_row(asset_id: str) -> dict:
    data = json.loads(MANIFEST.read_text(encoding="utf-8"))
    rows = [a for a in data["assets"] if a["id"] == asset_id]
    if not rows:
        raise SystemExit(f"{asset_id}: not in {MANIFEST.relative_to(REPO_ROOT)}")
    if rows[0].get("kind") != "pbr_set":
        raise SystemExit(f"{asset_id}: not a pbr_set")
    return rows[0]


def read_measurement(row: dict) -> dict:
    path = REPO_ROOT / row["measurement_record"]
    if not path.is_file():
        raise SystemExit(
            f"{row['id']}: no measurement at {row['measurement_record']}; "
            "run tools/measure_material.py first. The maps take their values "
            "from the measurement and this tool will not invent them."
        )
    record = json.loads(path.read_text(encoding="utf-8"))
    if record.get("asset_id") != row["id"]:
        raise SystemExit(f"{row['id']}: measurement asset_id does not match")
    if "base_color_linear" not in record:
        raise SystemExit(f"{row['id']}: measurement has no base_color_linear")
    roughness = record.get("roughness")
    if not isinstance(roughness, dict) or "value" not in roughness:
        raise SystemExit(
            f"{row['id']}: measurement records no roughness. Re-run "
            "tools/measure_material.py with --roughness and --roughness-method; "
            "a roughness map cannot be authored from a value nobody stated."
        )
    return record


def main(argv=None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--asset-id", required=True)
    parser.add_argument("--size", type=int, default=1024, choices=VALID_SIZES)
    parser.add_argument("--seed", type=int, default=1965)
    parser.add_argument("--octaves", type=int, default=4)
    parser.add_argument(
        "--grain", type=float, default=0.05,
        help="albedo variation as a fraction of the measured colour",
    )
    parser.add_argument(
        "--spread", type=float, default=0.07,
        help="roughness variation about the measured value",
    )
    parser.add_argument(
        "--relief", type=float, default=0.0025,
        help="normal-map relief; 0 writes a flat normal map",
    )
    parser.add_argument(
        "--normal-profile", choices=("noise", "corrugated"), default="noise",
        help="shape of the normal map: grain from the value noise, or regular "
             "corrugation for shingled skin",
    )
    parser.add_argument("--ridges", type=int, default=24,
                        help="corrugation periods across the tile (--normal-profile corrugated)")
    parser.add_argument("--corrugation-profile", choices=corrugation.PROFILES,
                        default="trapezoid")
    parser.add_argument("--seams", type=int, default=0,
                        help="lap joints across the tile; 0 for none")
    parser.add_argument("--seam-width", type=float, default=0.02)
    parser.add_argument("--seam-depth", type=float, default=0.6)
    parser.add_argument("--pitch-mm", type=float,
                        help="physical corrugation pitch; with --tile-m this derives "
                             "the ridge count instead of --ridges guessing it")
    parser.add_argument("--tile-m", type=float,
                        help="physical width the tile covers on the article, in metres")
    parser.add_argument("--flat-mm", type=float,
                        help="flat crest width in mm; with --pitch-mm this sets the "
                             "trapezoid crest fraction directly")
    parser.add_argument("--depth-mm", type=float,
                        help="bead depth in mm; with --tile-m this derives --relief so "
                             "the normal map encodes the true flank angle")
    parser.add_argument("--bead-width-mm", type=float,
                        help="bead footprint, for deriving the crest fraction")
    parser.add_argument("--flank-mm", type=float, default=2.0,
                        help="how much of each side of the bead is sloped rather than flat")
    parser.add_argument(
        "--corrugation-spec", default="",
        help="all corrugation options in one string, e.g. "
             "'pitch_mm=38.10;flat_mm=12.70;depth_mm=6.35;tile_m=1.0;seams=3'",
    )
    args = parser.parse_args(argv)

    for key, value in parse_corrugation_spec(args.corrugation_spec).items():
        setattr(args, key, value)

    row = asset_row(args.asset_id)
    record = read_measurement(row)
    linear_rgb = [float(c) for c in record["base_color_linear"]]
    if len(linear_rgb) != 3:
        raise SystemExit(f"{args.asset_id}: base_color_linear must have three channels")
    roughness = float(record["roughness"]["value"])
    source = record.get("source", {})

    relief = args.relief
    if args.depth_mm and args.tile_m:
        relief = corrugation.relief_for(args.depth_mm, args.tile_m)
        print(f"depth {args.depth_mm} mm over a {args.tile_m} m tile derives relief {relief:.6f}")
    elif args.depth_mm:
        raise SystemExit("--depth-mm needs --tile-m")

    height = height_field(args.size, args.seed, args.octaves)
    # Albedo and roughness keep the fine grain. The normal map may instead take
    # a regular corrugation, because shingle ridges are a shape of the panel
    # rather than a variation in its surface.
    if args.normal_profile == "corrugated":
        ridges = args.ridges
        flat = 0.35
        if args.pitch_mm and args.tile_m:
            exact = corrugation.ridges_for(args.pitch_mm, args.tile_m)
            ridges = max(1, round(exact))
            print(f"pitch {args.pitch_mm} mm over {args.tile_m} m asks for "
                  f"{exact:.3f} ridges; using {ridges} so the tile stays seamless")
        elif bool(args.pitch_mm) != bool(args.tile_m):
            raise SystemExit("--pitch-mm and --tile-m must be given together")
        if args.flat_mm:
            if not args.pitch_mm:
                raise SystemExit("--flat-mm needs --pitch-mm")
            flat = corrugation.flat_fraction_of(args.pitch_mm, args.flat_mm)
        if args.bead_width_mm:
            if not args.pitch_mm:
                raise SystemExit("--bead-width-mm needs --pitch-mm")
            flat = corrugation.flat_fraction(args.pitch_mm, args.bead_width_mm, args.flank_mm)
        normal_height = corrugation.height_field(
            args.size, ridges, args.corrugation_profile,
            args.seams, args.seam_width, args.seam_depth, flat,
        )
    else:
        normal_height = height
    maps = {
        "base_color": base_color_png(args.size, linear_rgb, height, args.grain),
        "roughness": roughness_png(args.size, roughness, height, args.spread),
        "normal": normal_png(args.size, normal_height, relief),
    }

    written = []
    for group in ("master_maps", "runtime_maps"):
        for key, rel in row[group].items():
            path = REPO_ROOT / rel
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(maps[key])
            written.append(rel)

    provenance = {
        "asset_id": args.asset_id,
        "authoring": authoring_id(record, args.normal_profile),
        "authored_by": "tools/make_material_maps.py",
        "measurement_record": row["measurement_record"],
        "measurement_method": record.get("method"),
        "roughness_method": record["roughness"].get("method"),
        "source_id": source.get("source_id"),
        "source_file": source.get("path"),
        "source_sha256": source.get("sha256"),
        "source_licence": source.get("licence"),
        "restricted_source": bool(source.get("restricted")),
        "size_px": [args.size, args.size],
        "seed": args.seed,
        "octaves": args.octaves,
        "grain": args.grain,
        "roughness_spread": args.spread,
        "relief": relief,
        "normal_profile": args.normal_profile,
        "base_color_linear": linear_rgb,
        "roughness": roughness,
        "colour_space": {
            "base_color": "sRGB, IEC 61966-2-1",
            "roughness": "linear, non-colour",
            "normal": "tangent space, OpenGL +Y",
        },
        "maps": written,
        "note": (
            "Values come from the measurement; this tool contributes only the "
            "variation around them. Re-running with the same measurement and "
            "seed reproduces these files byte for byte."
        ),
    }
    if args.normal_profile == "corrugated":
        provenance["corrugation"] = corrugation.describe(
            ridges, args.corrugation_profile, args.seams,
            args.seam_width, args.seam_depth,
            args.pitch_mm or 0.0, args.tile_m or 0.0, flat,
        )
    provenance_path = REPO_ROOT / row["provenance_path"]
    provenance_path.parent.mkdir(parents=True, exist_ok=True)
    provenance_path.write_text(json.dumps(provenance, indent=2) + "\n", encoding="utf-8")

    for rel in written:
        print(f"wrote {rel}")
    print(f"wrote {row['provenance_path']}")
    if source.get("restricted"):
        print(
            "NOTE: authored from restricted reference material. Add "
            f"{args.asset_id} to the derived-asset table in reference/RESTRICTED.md.",
            file=sys.stderr,
        )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
