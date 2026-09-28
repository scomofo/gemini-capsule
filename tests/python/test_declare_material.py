"""tools/declare_material.py: the declaration path and its refusals."""

import json
import subprocess
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))

import declare_material as dm  # noqa: E402
import measure_material as mm  # noqa: E402


class ColourTests(unittest.TestCase):
    def test_srgb_parsing_and_rejections(self) -> None:
        self.assertEqual(dm.parse_srgb("182,182,182"), [182, 182, 182])
        for bad in ("182,182", "182,182,300", "a,b,c", "-1,0,0"):
            with self.subTest(bad), self.assertRaises(mm.MeasureError):
                dm.parse_srgb(bad)

    def test_declared_colour_uses_the_srgb_transfer_not_a_naive_divide(self) -> None:
        # The distinction the supplied configuration note got wrong: 182/255
        # is 0.714, but #B6B6B6 is 0.468 linear.
        linear = dm.linear_of([182, 182, 182])[0]
        self.assertAlmostEqual(linear, 0.467784, places=6)
        self.assertNotAlmostEqual(linear, 182 / 255, places=2)

    def test_unit_range_is_enforced(self) -> None:
        self.assertEqual(dm.unit("--roughness", 0.3), 0.3)
        for bad in (-0.1, 1.1):
            with self.subTest(bad), self.assertRaises(mm.MeasureError):
                dm.unit("--roughness", bad)


class RecordTests(unittest.TestCase):
    def test_records_satisfy_the_validator_gate(self) -> None:
        """method non-empty, samples non-empty, asset_id matching."""
        manifest = json.loads((ROOT / "assets/data/art/m5a_asset_manifest.json").read_text())
        by_id = {a["id"]: a for a in manifest["assets"]}
        for asset_id in ("PBR_BERYLLIUM_SHINGLE", "PBR_RENE41_CONICAL", "PBR_WINDOW_GLASS"):
            path = ROOT / by_id[asset_id]["measurement_record"]
            with self.subTest(asset_id):
                self.assertTrue(path.is_file(), path)
                record = json.loads(path.read_text(encoding="utf-8"))
                self.assertEqual(record["asset_id"], asset_id)
                self.assertTrue(record["method"])
                self.assertTrue(record["samples"])
                self.assertTrue(record["basis"])

    def test_declarations_carry_both_colour_spaces(self) -> None:
        # Owner decision 2026-09-28: the flown dark oxidised finish, sRGB
        # median of NASM-GT4-OWNER-02/-04/-07 (was the declared #B6B6B6).
        path = ROOT / "art/materials/beryllium_shingle/MEASUREMENT.json"
        record = json.loads(path.read_text(encoding="utf-8"))
        self.assertEqual(record["base_color_srgb_8bit"], [88, 77, 72])
        self.assertAlmostEqual(record["base_color_linear"][0], 0.097587, places=6)

    def test_glass_declares_ior_and_is_not_metallic(self) -> None:
        record = json.loads((ROOT / "art/materials/window_glass/MEASUREMENT.json").read_text())
        self.assertAlmostEqual(record["ior"], 1.52, places=6)
        self.assertEqual(record["metallic"]["value"], 0.0)

    def test_pending_declarations_are_countable(self) -> None:
        pending = dm.pending_declarations()
        for asset_id in ("PBR_BERYLLIUM_SHINGLE", "PBR_RENE41_CONICAL", "PBR_WINDOW_GLASS"):
            self.assertIn(asset_id, pending)
        # A sampled measurement is not a pending declaration.
        self.assertNotIn("PBR_PANEL_FACE", pending)


class CommandLineTests(unittest.TestCase):
    def _run(self, *args):
        return subprocess.run([sys.executable, str(ROOT / "tools/declare_material.py"), *args],
                              capture_output=True, text=True, cwd=str(ROOT))

    def test_silence_about_sourcing_is_refused(self) -> None:
        r = self._run("--asset-id", "PBR_BERYLLIUM_SHINGLE", "--srgb", "182,182,182",
                      "--basis", "x")
        self.assertNotEqual(r.returncode, 0)
        self.assertIn("hide an unsourced value", r.stderr)

    def test_claiming_both_cited_and_pending_is_refused(self) -> None:
        r = self._run("--asset-id", "PBR_BERYLLIUM_SHINGLE", "--srgb", "182,182,182",
                      "--basis", "x", "--citation", "y", "--pending-citation")
        self.assertNotEqual(r.returncode, 0)
        self.assertIn("cannot both", r.stderr)

    def test_overwrite_needs_force(self) -> None:
        r = self._run("--asset-id", "PBR_BERYLLIUM_SHINGLE", "--srgb", "182,182,182",
                      "--basis", "x", "--pending-citation")
        self.assertNotEqual(r.returncode, 0)
        self.assertIn("--force", r.stderr)

    def test_unknown_asset_is_refused(self) -> None:
        r = self._run("--asset-id", "PBR_NOPE", "--srgb", "1,1,1", "--basis", "x",
                      "--pending-citation")
        self.assertNotEqual(r.returncode, 0)

    def test_list_pending_reports_the_three(self) -> None:
        r = self._run("--list-pending")
        self.assertEqual(r.returncode, 0)
        self.assertIn("PBR_RENE41_CONICAL", r.stdout)
        self.assertIn("awaiting a citation", r.stderr)


if __name__ == "__main__":
    unittest.main()
