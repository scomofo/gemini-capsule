#!/usr/bin/env python3
"""Build the Gemini IV exterior assemblies from their drawing profiles.

Run from Blender:
  blender -b --factory-startup --python tools/blender/build_oml.py -- \
    --asset-id GEO_REENTRY_MODULE

The geometry itself lives in ``tools/blender/oml_profile.py``, which has no
Blender dependency and is covered by ``tests/python/test_oml_profile.py``.
This script only turns those vertices and faces into a scene that satisfies
the export gate: metric units at scale 1.0, applied transforms, positive
determinants, and ``DATUM_*`` markers that are Empties.

It writes the ``.blend`` and the provenance record named by
``assets/data/art/m5a_asset_manifest.json``. It does not export the GLB; run
``tools/blender/export_m5a_glb.py`` against the saved ``.blend`` for that, so
the gate stays a separate step from the build.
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

sys.path.insert(0, str(Path(__file__).resolve().parent))
import oml_profile as oml  # noqa: E402

DEFAULT_SEGMENTS = 96


def _args() -> argparse.Namespace:
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    parser = argparse.ArgumentParser()
    parser.add_argument("--asset-id", required=True, choices=list(oml.asset_ids()))
    parser.add_argument("--segments", type=int, default=DEFAULT_SEGMENTS)
    return parser.parse_args(argv)


def _asset(asset_id: str) -> dict:
    data = json.loads(MANIFEST.read_text(encoding="utf-8"))
    matches = [r for r in data["assets"] if r["id"] == asset_id and r["kind"] == "blender_geometry"]
    if len(matches) != 1:
        raise SystemExit(f"{asset_id}: expected exactly one blender_geometry manifest row")
    return matches[0]


def _clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1.0


def _add_mesh(asset_id: str, segments: int) -> None:
    verts, faces = oml.revolve(asset_id, segments)
    mesh = bpy.data.meshes.new(asset_id)
    mesh.from_pydata([tuple(v) for v in verts], [], [list(f) for f in faces])
    mesh.validate(verbose=False)
    mesh.update()
    obj = bpy.data.objects.new(asset_id, mesh)
    bpy.context.scene.collection.objects.link(obj)
    # Built directly in body-frame metres, so the object transform is identity
    # and nothing needs applying; assert that rather than trusting it.
    obj.location = (0.0, 0.0, 0.0)
    obj.rotation_euler = (0.0, 0.0, 0.0)
    obj.scale = (1.0, 1.0, 1.0)
    # Shading is left flat. Which bands read as smooth is an authoring
    # decision for the source-modelled pass, not something the envelope
    # drawing decides.


def _add_datums(asset_id: str) -> None:
    markers = {"DATUM_ROOT": 0.0}
    markers.update(oml.DATUM_STATIONS.get(asset_id, {}))
    for name, station_in in markers.items():
        empty = bpy.data.objects.new(name, None)
        empty.empty_display_type = "PLAIN_AXES"
        empty.empty_display_size = 0.25
        empty.location = (oml.station_to_body_x_m(station_in), 0.0, 0.0)
        bpy.context.scene.collection.objects.link(empty)


def main() -> int:
    args = _args()
    row = _asset(args.asset_id)
    _clear_scene()
    _add_mesh(args.asset_id, args.segments)
    _add_datums(args.asset_id)

    blend_path = REPO_ROOT / row["blend_path"]
    blend_path.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(blend_path))

    provenance = oml.provenance(args.asset_id)
    provenance["segments"] = args.segments
    provenance["blend_path"] = row["blend_path"]
    provenance["glb_path"] = row["glb_path"]
    provenance["built_by"] = "tools/blender/build_oml.py"
    provenance_path = REPO_ROOT / row["provenance_path"]
    provenance_path.parent.mkdir(parents=True, exist_ok=True)
    provenance_path.write_text(json.dumps(provenance, indent=2) + "\n", encoding="utf-8")

    print(f"built {args.asset_id} -> {row['blend_path']} ({args.segments} segments)")
    print(f"provenance -> {row['provenance_path']}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
