"""The transmissive_material kind and its gate.

A pbr_set is described by a base_color, roughness and normal trio. A window is
not: what a photograph records at one is the reflection and whatever lies
behind it, so there is no diffuse albedo to sample and no roughness map to
author. PBR_WINDOW_GLASS sat unpromoted because the only way past the pbr_set
gate was to author three maps that describe nothing, and this kind exists so
that promotion can mean the optical values are recorded instead.
"""
from __future__ import annotations

import importlib.util
import json
import subprocess
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
MANIFEST = ROOT / "assets/data/art/m5a_asset_manifest.json"


def _load(name: str, path: Path):
    spec = importlib.util.spec_from_file_location(name, path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


validator = _load("validate_asset_pipeline_transmissive", ROOT / "tools/validate_asset_pipeline.py")


def _row(asset_id: str) -> dict:
    manifest = json.loads(MANIFEST.read_text(encoding="utf-8"))
    return next(a for a in manifest["assets"] if a["id"] == asset_id)


class TransmissiveKindTests(unittest.TestCase):
    def test_kind_is_registered(self) -> None:
        self.assertIn("transmissive_material", validator.VALID_KINDS)

    def test_window_glass_uses_it_and_carries_no_map_set(self) -> None:
        row = _row("PBR_WINDOW_GLASS")
        self.assertEqual(row["kind"], "transmissive_material")
        self.assertNotIn("master_maps", row)
        self.assertNotIn("runtime_maps", row)
        self.assertTrue(row["shader_path"].endswith("gemini_window_glass.gdshader"))
        self.assertTrue((ROOT / row["shader_path"]).is_file())

    def test_current_row_passes_its_gate(self) -> None:
        errors: list[str] = []
        validator._validate_transmissive(ROOT, _row("PBR_WINDOW_GLASS"), errors)
        self.assertEqual(errors, [], "\n".join(errors))

    def test_map_fields_are_refused(self) -> None:
        row = dict(_row("PBR_WINDOW_GLASS"))
        row["runtime_maps"] = {"base_color": "a.png", "roughness": "b.png", "normal": "c.png"}
        errors: list[str] = []
        validator._validate_transmissive(ROOT, row, errors)
        self.assertTrue(
            any("must not carry runtime_maps" in e for e in errors),
            "authoring three PNGs must not become a way past this gate: %s" % errors,
        )

    def test_promotion_is_blocked_on_the_undeclared_transmission(self) -> None:
        # The value the runtime uses, 0.92, is the shader uniform's default.
        # Until it is declared with its own basis, promoting would enter a
        # tuning number into the record as evidence.
        row = dict(_row("PBR_WINDOW_GLASS"))
        row["state"] = "runtime_ready"
        errors: list[str] = []
        validator._validate_transmissive(ROOT, row, errors)
        self.assertTrue(
            any("must declare 'transmission'" in e for e in errors),
            "runtime_ready must require a declared transmission: %s" % errors,
        )

    def test_declared_values_are_range_checked(self) -> None:
        record = json.loads((ROOT / "art/materials/window_glass/MEASUREMENT.json").read_text())
        self.assertGreater(record["ior"], 1.0)
        self.assertLessEqual(record["ior"], 3.0)
        self.assertEqual(record["metallic"]["value"], 0.0, "glass is a dielectric")

    def test_measure_material_refuses_a_transmissive_target(self) -> None:
        # The refusal this kind exists to make permanent: an eyedropper reading
        # of a window measures the reflection and the view through it.
        result = subprocess.run(
            [sys.executable, str(ROOT / "tools/measure_material.py"),
             "--asset-id", "PBR_WINDOW_GLASS", "--source-id", "NASA-IMG",
             "--source-file", "README.md",
             "--sample", "name=a;srgb=1,2,3", "--sample", "name=b;srgb=4,5,6"],
            capture_output=True, text=True, cwd=ROOT,
        )
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("not a pbr_set", result.stderr)


if __name__ == "__main__":
    unittest.main()
