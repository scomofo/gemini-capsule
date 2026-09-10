#!/usr/bin/env python3
"""Versioned Blender -> GLB export gate for gemini-capsule major assemblies.

Run from Blender:
  blender -b art/panels.blend --python tools/blender/export_m5a_glb.py -- \
    --asset-id GEO_PANELS
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

try:
    import bpy
except ImportError as exc:  # Blender-only entry point
    raise SystemExit("This script must be run with Blender's Python") from exc

REPO_ROOT = Path(__file__).resolve().parents[2]
MANIFEST = REPO_ROOT / "assets/data/art/m5a_asset_manifest.json"
EPS = 1.0e-5

def _args() -> argparse.Namespace:
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    parser = argparse.ArgumentParser()
    parser.add_argument("--asset-id", required=True)
    return parser.parse_args(argv)

def _asset(asset_id: str) -> dict:
    data = json.loads(MANIFEST.read_text(encoding="utf-8"))
    matches = [row for row in data["assets"] if row["id"] == asset_id and row["kind"] == "blender_geometry"]
    if len(matches) != 1:
        raise SystemExit(f"{asset_id}: expected exactly one blender_geometry manifest row")
    return matches[0]

def _near_one(v: float) -> bool:
    return abs(float(v) - 1.0) <= EPS

def _validate_scene(row: dict) -> list[str]:
    errors: list[str] = []
    scene = bpy.context.scene
    if abs(float(scene.unit_settings.scale_length) - 1.0) > EPS:
        errors.append("scene unit scale_length must be 1.0 (1 Blender unit = 1 metre)")
    if scene.unit_settings.system not in {"METRIC", "NONE"}:
        errors.append("scene units must be METRIC or raw Blender units at scale 1.0")
    required = set(row.get("required_datum_markers", []))
    names = {obj.name for obj in bpy.data.objects}
    missing = sorted(required - names)
    if missing:
        errors.append(f"missing required datum markers: {missing}")
    for obj in bpy.data.objects:
        if obj.name.startswith(("QA_", "REF_")):
            continue
        sx, sy, sz = obj.scale
        if not (_near_one(sx) and _near_one(sy) and _near_one(sz)):
            errors.append(f"{obj.name}: unapplied scale {tuple(round(float(v), 6) for v in obj.scale)}")
        if obj.matrix_world.to_3x3().determinant() < 0.0:
            errors.append(f"{obj.name}: negative transform determinant")
        if obj.name.startswith("DATUM_") and obj.type != "EMPTY":
            errors.append(f"{obj.name}: DATUM_* marker must be an Empty")
    return errors

def main() -> int:
    args = _args()
    row = _asset(args.asset_id)
    errors = _validate_scene(row)
    if errors:
        for error in errors:
            print(f"ERROR: {args.asset_id}: {error}", file=sys.stderr)
        return 2
    for obj in bpy.context.selected_objects:
        obj.select_set(False)
    for obj in bpy.context.scene.objects:
        if obj.name.startswith(("QA_", "REF_")):
            continue
        if obj.type in {"MESH", "EMPTY", "ARMATURE"}:
            obj.select_set(True)
    output = REPO_ROOT / row["glb_path"]
    output.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=str(output), export_format="GLB", use_selection=True,
        export_yup=True, export_extras=True, export_materials="EXPORT",
        export_cameras=False, export_lights=False,
    )
    print(f"exported {args.asset_id} -> {output.relative_to(REPO_ROOT)}")
    return 0

if __name__ == "__main__":
    raise SystemExit(main())
