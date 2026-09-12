"""tools/measure_material.py: the maths, the gates, and the refusals."""

import json
import subprocess
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))

import measure_material as mm  # noqa: E402

sys.path.insert(0, str(Path(__file__).resolve().parent))
from asset_tree_guard import preserved_tree  # noqa: E402


class TransferFunctionTests(unittest.TestCase):
    def test_srgb_to_linear_anchors(self) -> None:
        self.assertAlmostEqual(mm.srgb_to_linear(0.0), 0.0, places=9)
        self.assertAlmostEqual(mm.srgb_to_linear(1.0), 1.0, places=9)
        # Mid grey 128/255 is famously ~0.2159 linear, not 0.5.
        self.assertAlmostEqual(mm.srgb_to_linear(128 / 255), 0.2158605, places=6)
        # The piecewise knee is continuous at 0.04045.
        self.assertAlmostEqual(mm.srgb_to_linear(0.04045), 0.04045 / 12.92, places=9)

    def test_monotonic(self) -> None:
        values = [mm.srgb_to_linear(i / 255) for i in range(256)]
        self.assertEqual(values, sorted(values))


class SampleParsingTests(unittest.TestCase):
    def test_parses_full_spec(self) -> None:
        s = mm.parse_sample("name=lit;srgb=178,180,172;px=1204x388;n=2500;note=upper shingle")
        self.assertEqual(s["name"], "lit")
        self.assertEqual(s["srgb_8bit"], [178, 180, 172])
        self.assertEqual(s["pixel"], "1204x388")
        self.assertEqual(s["pixels_averaged"], 2500)
        self.assertEqual(s["note"], "upper shingle")
        self.assertEqual(len(s["linear"]), 3)
        self.assertLess(s["linear"][0], 178 / 255, "linear must be darker than the sRGB value")

    def test_rejects_bad_input(self) -> None:
        for bad in ("srgb=1,2,3", "name=x", "name=x;srgb=1,2", "name=x;srgb=1,2,300",
                    "name=x;srgb=a,b,c", "name=x;srgb=1,2,3;px=12", "name=x;srgb=1,2,3;n=many"):
            with self.assertRaises(mm.MeasureError, msg=bad):
                mm.parse_sample(bad)


class StatisticsTests(unittest.TestCase):
    def test_mean_and_spread(self) -> None:
        a = mm.parse_sample("name=a;srgb=0,0,0")
        b = mm.parse_sample("name=b;srgb=255,255,255")
        self.assertEqual(mm.mean_linear([a, b]), [0.5, 0.5, 0.5])
        self.assertEqual(mm.spread([a, b]), 1.0)
        self.assertEqual(mm.spread([a, a]), 0.0)


class RestrictionTests(unittest.TestCase):
    def test_classification_fails_closed(self) -> None:
        self.assertFalse(mm.is_restricted("NASA public domain"))
        self.assertFalse(mm.is_restricted("Public Domain Mark 1.0"))
        self.assertFalse(mm.is_restricted("CC0 1.0"))
        self.assertTrue(mm.is_restricted("Smithsonian; usage conditions apply"))
        self.assertTrue(mm.is_restricted("All rights reserved"))
        self.assertTrue(mm.is_restricted(""))


def _run(*args: str) -> subprocess.CompletedProcess:
    return subprocess.run(
        [sys.executable, str(ROOT / "tools" / "measure_material.py"), *args],
        capture_output=True, text=True,
    )


class CommandLineTests(unittest.TestCase):
    def test_rejects_unknown_asset(self) -> None:
        r = _run("--asset-id", "PBR_NOT_A_THING", "--source-id", "NASA-IMG",
                 "--source-file", "README.md", "--sample", "name=a;srgb=1,2,3",
                 "--sample", "name=b;srgb=4,5,6")
        self.assertEqual(r.returncode, 1)
        self.assertIn("not in the M5A manifest", r.stderr)

    def test_rejects_single_sample(self) -> None:
        r = _run("--asset-id", "PBR_SEAT_COVERING", "--source-id", "NASA-IMG",
                 "--source-file", "README.md", "--sample", "name=a;srgb=1,2,3")
        self.assertEqual(r.returncode, 1)
        self.assertIn("one reading is not a measurement", r.stderr)

    def test_refuses_to_measure_an_lfs_pointer(self) -> None:
        pointer = next(
            (p for p in (ROOT / "reference").rglob("*.jpg") if mm.is_lfs_pointer(p)),
            None,
        )
        if pointer is None:
            self.skipTest("no LFS pointer present in this checkout")
        rel = pointer.relative_to(ROOT).as_posix()
        r = _run("--asset-id", "PBR_BERYLLIUM_SHINGLE", "--source-id", "NASM",
                 "--source-file", rel, "--sample", "name=a;srgb=178,180,172",
                 "--sample", "name=b;srgb=96,98,95")
        self.assertEqual(r.returncode, 1)
        self.assertIn("Git LFS pointer", r.stderr)
        self.assertIn("would record a fiction", r.stderr)

    def test_rejects_unregistered_source(self) -> None:
        """A source with no SOURCE.txt is refused.

        This used to name SEAT, which had no package at the time. #70 then
        ingested one, so the test silently stopped testing refusal and instead
        ran the tool to completion, writing a real measurement into
        art/materials/seat_covering/. A synthetic id cannot be invalidated by
        a future ingest, and the guard makes the blast radius nil either way.
        """
        with preserved_tree("art/materials/seat_covering"):
            r = _run("--asset-id", "PBR_SEAT_COVERING", "--source-id", "NO-SUCH-SOURCE",
                     "--source-file", "README.md", "--sample", "name=a;srgb=1,2,3",
                     "--sample", "name=b;srgb=4,5,6")
        self.assertEqual(r.returncode, 1, r.stderr)
        self.assertIn("SOURCE.txt does not exist", r.stderr)

    def test_writes_a_record_the_validator_accepts(self) -> None:
        # Uses a real unrestricted source and a real file so the run is honest.
        # Guarded: this writes to a path that now holds a committed declaration.
        with preserved_tree("art/materials/seat_covering"):
            self._writes_a_record_the_validator_accepts()

    def _writes_a_record_the_validator_accepts(self) -> None:
        r = _run("--asset-id", "PBR_SEAT_COVERING", "--source-id", "SEDR-DWG",
                 "--source-file", "README.md",
                 "--sample", "name=a;srgb=200,205,210;px=10x10;n=100",
                 "--sample", "name=b;srgb=190,195,200;px=20x20;n=100",
                 "--roughness", "0.08", "--roughness-method", "specular lobe",
                 "--force")
        self.assertEqual(r.returncode, 0, r.stderr)
        record_path = ROOT / "art" / "materials" / "seat_covering" / "MEASUREMENT.json"
        try:
            record = json.loads(record_path.read_text())
            # Exactly the fields tools/validate_asset_pipeline.py gates on.
            self.assertEqual(record["asset_id"], "PBR_SEAT_COVERING")
            self.assertTrue(record["method"])
            self.assertTrue(record["samples"])
            self.assertEqual(len(record["samples"]), 2)
            self.assertEqual(record["source"]["sha256"], mm.sha256(ROOT / "README.md"))
            self.assertFalse(record["source"]["restricted"])
            self.assertEqual(record["roughness"]["value"], 0.08)
            self.assertEqual(len(record["base_color_linear"]), 3)
        finally:
            for leftover in (record_path, record_path.parent / "PROVENANCE.json"):
                if leftover.exists():
                    leftover.unlink()
            for parent in (record_path.parent, record_path.parent.parent, record_path.parent.parent.parent):
                if parent.is_dir() and not any(parent.iterdir()):
                    parent.rmdir()


if __name__ == "__main__":
    unittest.main()
