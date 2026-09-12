#!/usr/bin/env python3
"""Create or refresh art/panels.blend from the owner panel datum.

Run from the repo root with Blender 4.x:

    blender --background --python tools/blender/build_panels.py

Then export:

    blender -b art/panels.blend --python tools/blender/export_m5a_glb.py -- \\
        --asset-id GEO_PANELS

Does not place switches. Does not read FAM-PANEL millimetres.
"""
from __future__ import annotations

import sys
from pathlib import Path

try:
    import bpy
except ImportError as exc:
    raise SystemExit(
        "Run this with Blender: blender --background --python tools/blender/build_panels.py"
    ) from exc

ROOT = Path(__file__).resolve().parents[2]
if str(Path(__file__).resolve().parent) not in sys.path:
    sys.path.insert(0, str(Path(__file__).resolve().parent))

from panels_datum import PANELS, blender_basis_columns, blender_location  # noqa: E402

BLEND_PATH = ROOT / "art/panels.blend"


def _reset_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1.0
    scene.unit_settings.length_unit = "METERS"


def _empty(name: str, location=(0.0, 0.0, 0.0)):
    empty = bpy.data.objects.new(name, None)
    empty.empty_display_type = "PLAIN_AXES"
    empty.empty_display_size = 0.08
    empty.location = location
    bpy.context.collection.objects.link(empty)
    return empty


def _basis_to_matrix(cols):
    from mathutils import Matrix

    c0, c1, c2 = cols
    return Matrix(
        (
            (c0[0], c1[0], c2[0], 0.0),
            (c0[1], c1[1], c2[1], 0.0),
            (c0[2], c1[2], c2[2], 0.0),
            (0.0, 0.0, 0.0, 1.0),
        )
    )


def _add_plate(panel: dict):
    sx, sy = panel["size"]
    t = panel["thickness"]
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, 0.0, 0.0))
    obj = bpy.context.active_object
    obj.name = panel["name"]
    obj.scale = (sx, sy, t)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    loc = blender_location(panel)
    mat = _basis_to_matrix(blender_basis_columns(panel))
    # Do not assign matrix_world: after factory-settings + transform_apply
    # Blender 4.2 drops that write on save. Location + quaternion persist.
    obj.rotation_mode = "QUATERNION"
    obj.rotation_quaternion = mat.to_quaternion()
    obj.location = loc
    obj["reachable"] = bool(panel["reachable"])
    obj["source"] = "OWNER_DECISION-20260911-panel-planes"
    return obj


def main() -> int:
    _reset_scene()
    _empty("DATUM_ROOT")
    eye = _empty("QA_EYE_CMD", location=(-0.42, 0.0, 0.20))
    eye.empty_display_type = "SPHERE"
    eye.empty_display_size = 0.02
    for panel in PANELS:
        obj = _add_plate(panel)
        loc = tuple(round(v, 4) for v in obj.location)
        print(f"  {obj.name:28s} loc={loc}")
    bpy.context.view_layer.update()
    centre = bpy.data.objects.get("CentreInstrumentPanel")
    if centre is None or centre.location.length < 0.5:
        raise SystemExit(
            "CentreInstrumentPanel did not keep its world location; "
            "refusing to write a stacked-at-origin blend"
        )
    BLEND_PATH.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(BLEND_PATH))
    print(f"wrote {BLEND_PATH.relative_to(ROOT)} with {len(PANELS)} plates + DATUM_ROOT")
    print("expected world box is metres across the cabin, not ±0.28 m at the origin")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
