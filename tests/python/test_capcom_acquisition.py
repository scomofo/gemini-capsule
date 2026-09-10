from __future__ import annotations

import csv
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
TOOLS = ROOT / "tools"
if str(TOOLS) not in sys.path:
    sys.path.insert(0, str(TOOLS))

import acquire_capcom_audio as acquire  # noqa: E402


class CapcomAcquisitionTests(unittest.TestCase):
    def _cue_rows(self) -> dict[str, dict[str, str]]:
        path = ROOT / "assets/data/missions/gemini_4/audio_cues.csv"
        with path.open(newline="", encoding="utf-8") as stream:
            reader = csv.DictReader(line for line in stream if not line.lstrip().startswith("#"))
            return {row["id"]: row for row in reader if row.get("id")}

    def test_acquisition_map_exactly_covers_scheduled_cues(self) -> None:
        mapped = acquire.load_acquisition_map(ROOT / acquire.DEFAULT_MAP)
        cues = self._cue_rows()
        self.assertEqual(set(mapped), set(cues))
        self.assertEqual(len(mapped), 26)
        for cue_id, row in mapped.items():
            self.assertEqual(row["source_file"], cues[cue_id]["source_file"])
            self.assertEqual(row["source_ref"], cues[cue_id]["source_ref"])
            self.assertTrue(row["source_url"].startswith("https://honeysucklecreek.net/"))
            self.assertEqual(row["rights_status"], "review_required")

    def test_file_28_has_public_domain_jsc_master_mapping(self) -> None:
        rows = acquire.load_acquisition_map(ROOT / acquire.DEFAULT_MAP)
        spec = acquire.source_spec(rows["GT4_CRO_28"], "nasa-master")
        self.assertEqual(spec.source_ref, "JSC-AUDIO-GT04")
        self.assertEqual(spec.filename, "1330.flac")
        self.assertEqual(spec.url, "https://archive.org/download/Gemini4/1330.flac")
        self.assertEqual(spec.time_window, "096:56-100:14")
        self.assertIn("Public Domain Mark 1.0", spec.licence or "")

    def test_high_value_public_domain_master_mappings_are_bounded(self) -> None:
        rows = acquire.load_acquisition_map(ROOT / acquire.DEFAULT_MAP)
        mapped = {cue_id for cue_id, row in rows.items() if row["master_file"]}
        self.assertEqual(mapped, {"GT4_CRO_08", "GT4_CRO_17", "GT4_CRO_22", "GT4_CRO_23", "GT4_CRO_28"})
        for cue_id in mapped:
            spec = acquire.source_spec(rows[cue_id], "nasa-master")
            self.assertEqual(spec.source_ref, "JSC-AUDIO-GT04")
            self.assertTrue(spec.url.startswith("https://archive.org/download/Gemini4/"))
            self.assertTrue(spec.time_window)

    def test_curated_source_never_invents_a_licence(self) -> None:
        rows = acquire.load_acquisition_map(ROOT / acquire.DEFAULT_MAP)
        spec = acquire.source_spec(rows["GT4_CRO_28"], "curated")
        self.assertIsNone(spec.licence)
        explicit = acquire.source_spec(
            rows["GT4_CRO_28"], "curated", curated_licence="Reviewed permission"
        )
        self.assertEqual(explicit.licence, "Reviewed permission")

    def test_ingest_refuses_curated_source_before_network_without_licence(self) -> None:
        with tempfile.TemporaryDirectory() as temp:
            with self.assertRaisesRegex(acquire.AcquireError, "rights are not declared"):
                acquire.acquire(
                    "GT4_CRO_28",
                    acquisition_map=ROOT / acquire.DEFAULT_MAP,
                    incoming_root=Path(temp) / "incoming",
                    reference_root=Path(temp) / "reference",
                    sources_doc=ROOT / acquire.DEFAULT_SOURCES_DOC,
                    ingest=True,
                )

    def test_unmapped_nasa_master_is_explicitly_rejected(self) -> None:
        rows = acquire.load_acquisition_map(ROOT / acquire.DEFAULT_MAP)
        with self.assertRaisesRegex(acquire.AcquireError, "no mapped NASA/JSC archival master"):
            acquire.source_spec(rows["GT4_CRO_01"], "nasa-master")

    def test_dry_run_is_network_free_and_prints_exact_file_28_plan(self) -> None:
        result = subprocess.run(
            [
                sys.executable,
                str(ROOT / "tools/acquire_capcom_audio.py"),
                "--cue",
                "GT4_CRO_28",
                "--source",
                "nasa-master",
                "--dry-run",
            ],
            cwd=ROOT,
            capture_output=True,
            text=True,
            check=False,
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("JSC-AUDIO-GT04", result.stdout)
        self.assertIn("https://archive.org/download/Gemini4/1330.flac", result.stdout)
        self.assertIn("master MET window: 096:56-100:14", result.stdout)


if __name__ == "__main__":
    unittest.main()
