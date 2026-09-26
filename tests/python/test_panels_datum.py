from __future__ import annotations

import math
import re
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/blender"))

from panels_datum import (  # noqa: E402
    PANELS,
    blender_basis_columns,
    blender_location,
    godot_basis,
    godot_to_blender,
)

DATUM = ROOT / "src/cabin/cabin_datum.gd"


class PanelsDatumTests(unittest.TestCase):
    def test_ten_named_plates(self) -> None:
        # The side switch plates are part of the side CB plates (sheet 4).
        names = [p["name"] for p in PANELS]
        self.assertEqual(len(names), 10)
        self.assertEqual(len(set(names)), 10)
        self.assertNotIn("LeftSwitchPanel", names)
        self.assertNotIn("RightSwitchPanel", names)
        self.assertIn("CentreInstrumentPanel", names)
        self.assertIn("Pedestal", names)

    def test_matches_cabin_datum_literals(self) -> None:
        text = DATUM.read_text(encoding="utf-8")
        rows = {}
        for match in re.finditer(
            r'\{"name":\s*"([^"]+)".*?"centre":\s*Vector3\(([^)]+)\).*?'
            r'"size":\s*Vector2\(([^)]+)\).*?"tilt_deg":\s*([-\d.]+).*?'
            r'"toe_deg":\s*([-\d.]+)(?:,\s*"roll_deg":\s*([-\d.]+))?',
            text,
            re.S,
        ):
            name = match.group(1)
            centre = tuple(float(p.strip()) for p in match.group(2).split(","))
            size = tuple(float(p.strip()) for p in match.group(3).split(","))
            tilt = float(match.group(4))
            toe = float(match.group(5))
            roll = float(match.group(6) or 0)
            rows[name] = (centre, size, tilt, toe, roll)
        self.assertGreaterEqual(len(rows), 10)
        for panel in PANELS:
            self.assertIn(panel["name"], rows)
            centre, size, tilt, toe, roll = rows[panel["name"]]
            for a, b in zip(centre, panel["centre_godot"]):
                self.assertAlmostEqual(a, b, places=4, msg=panel["name"])
            for a, b in zip(size, panel["size"]):
                self.assertAlmostEqual(a, b, places=4, msg=panel["name"])
            self.assertAlmostEqual(tilt, panel["tilt_deg"], places=4, msg=panel["name"])
            self.assertAlmostEqual(toe, panel["toe_deg"], places=4, msg=panel["name"])
            self.assertAlmostEqual(roll, panel["roll_deg"], places=4, msg=panel["name"])

    def test_godot_basis_is_ry_times_rx(self) -> None:
        b = godot_basis(0.0, 90.0)
        face = (b[0][2], b[1][2], b[2][2])
        self.assertAlmostEqual(face[0], 1.0, places=6)
        self.assertAlmostEqual(face[1], 0.0, places=6)
        self.assertAlmostEqual(face[2], 0.0, places=6)

    def test_frame_map_sends_nose_to_blender_y(self) -> None:
        self.assertEqual(godot_to_blender((0.0, 0.0, -1.0)), (0.0, 1.0, 0.0))
        self.assertEqual(godot_to_blender((0.0, 1.0, 0.0)), (0.0, 0.0, 1.0))
        self.assertEqual(godot_to_blender((1.0, 0.0, 0.0)), (1.0, 0.0, 0.0))

    def test_blender_basis_is_orthonormal(self) -> None:
        for panel in PANELS:
            cols = blender_basis_columns(panel)
            for col in cols:
                length = math.sqrt(sum(c * c for c in col))
                self.assertAlmostEqual(length, 1.0, places=6, msg=panel["name"])
            c0, c1, c2 = cols
            cross = (
                c0[1] * c1[2] - c0[2] * c1[1],
                c0[2] * c1[0] - c0[0] * c1[2],
                c0[0] * c1[1] - c0[1] * c1[0],
            )
            for a, b in zip(cross, c2):
                self.assertAlmostEqual(a, b, places=6, msg=panel["name"])

    def test_centre_plate_maps_in_front_of_eye(self) -> None:
        plate = next(p for p in PANELS if p["name"] == "CentreInstrumentPanel")
        loc = blender_location(plate)
        self.assertGreater(loc[1], 0.70)
        self.assertAlmostEqual(loc[0], 0.0, places=4)


if __name__ == "__main__":
    unittest.main()
