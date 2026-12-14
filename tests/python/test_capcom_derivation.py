from __future__ import annotations

import csv
import hashlib
import json
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

ROOT = Path(__file__).resolve().parents[2]
TOOLS = ROOT / "tools"
if str(TOOLS) not in sys.path:
    sys.path.insert(0, str(TOOLS))

import derive_capcom_clip as derive  # noqa: E402
import validate_asset_pipeline as validator  # noqa: E402


class CapcomDerivationTests(unittest.TestCase):
    def _fixture(self, root: Path) -> tuple[Path, Path, Path]:
        source_dir = root / "reference/JSC-AUDIO-GT04"
        source_dir.mkdir(parents=True)
        source = source_dir / "1330.flac"
        source.write_bytes(b"synthetic-jsc-master-bytes")
        digest = hashlib.sha256(source.read_bytes()).hexdigest()
        (source_dir / "SOURCE.txt").write_text(
            "# Reference source manifest\nFormat: gemini-capsule-reference-source-v1\n"
            "Source ID: JSC-AUDIO-GT04\n\n[asset GT4-JSC-1330]\n"
            "Asset ID: GT4-JSC-1330\nStored filename: 1330.flac\n"
            f"SHA-256: {digest}\n",
            encoding="utf-8",
        )

        cues = root / "assets/data/missions/gemini_4/audio_cues.csv"
        cues.parent.mkdir(parents=True)
        cues.write_text(
            "id,start_get_s,duration_s,source_ref,source_file,transcript_ref,transcript_page,alignment_confidence,event,audio_source_ref,audio_source_file,derivation_manifest,asset_path\n"
            "# timing locator remains Carnarvon even when JSC provides playback bytes\n"
            "GT4_CRO_28,349209,237,CRO-GT04,28_GT4_097-00-09.mp3,GT04-TEC,366,pass_aligned,pre_reentry_times,,,,\n",
            encoding="utf-8",
        )

        acquisition = root / "reference/gemini4_audio_acquisition.csv"
        acquisition.write_text(
            "cue_id,source_ref,source_file,source_url,rights_status,master_ref,master_file,master_url,master_met_window,notes\n"
            "GT4_CRO_28,CRO-GT04,28_GT4_097-00-09.mp3,https://example.test/pass.mp3,review_required,"
            "JSC-AUDIO-GT04,1330.flac,https://archive.org/download/Gemini4/1330.flac,096:56-100:14,test\n",
            encoding="utf-8",
        )
        return source, cues, acquisition

    @staticmethod
    def _fake_ffmpeg(command: list[str]) -> None:
        Path(command[-1]).write_bytes(b"derived-runtime-ogg")

    def test_derived_clip_preserves_timing_locator_and_records_byte_source(self) -> None:
        with tempfile.TemporaryDirectory() as td:
            root = Path(td)
            source, cues, acquisition = self._fixture(root)
            with mock.patch.object(derive, "_run_ffmpeg", side_effect=self._fake_ffmpeg):
                output, provenance = derive.derive_capcom_clip(
                    root,
                    cue_id="GT4_CRO_28",
                    source_path=source,
                    start_offset_s=252.375,
                    anchor_note="First intelligible File 28 exchange matched to GT04-TEC p366.",
                    alignment="pass_aligned",
                    acquisition_map=acquisition.relative_to(root),
                )
            self.assertEqual(output.read_bytes(), b"derived-runtime-ogg")
            with cues.open(newline="", encoding="utf-8") as stream:
                row = next(csv.DictReader(line for line in stream if not line.startswith("#")))
            self.assertEqual(row["source_ref"], "CRO-GT04")
            self.assertEqual(row["source_file"], "28_GT4_097-00-09.mp3")
            self.assertEqual(row["audio_source_ref"], "JSC-AUDIO-GT04")
            self.assertEqual(row["audio_source_file"], "1330.flac")
            self.assertEqual(row["derivation_manifest"], "art/audio/provenance/GT4_CRO_28.json")
            self.assertEqual(row["asset_path"], "res://assets/audio/comms/gemini_4/GT4_CRO_28.ogg")
            manifest = json.loads(provenance.read_text(encoding="utf-8"))
            self.assertEqual(manifest["alignment_locator"]["source_ref"], "CRO-GT04")
            self.assertEqual(manifest["runtime_audio_source"]["source_ref"], "JSC-AUDIO-GT04")
            self.assertEqual(manifest["runtime_audio_source"]["published_met_window"], "096:56-100:14")
            self.assertEqual(manifest["derivation"]["start_offset_s"], 252.375)
            self.assertFalse(manifest["derivation"]["time_stretch"])
            self.assertIn("GT04-TEC p366", manifest["derivation"]["anchor_note"])
            self.assertEqual(manifest["output"]["sha256"], hashlib.sha256(output.read_bytes()).hexdigest())

            errors: list[str] = []
            stats = validator._validate_capcom(
                root,
                {
                    "id": "CAPCOM_TEST",
                    "state": "blocked_source",
                    "cue_index": "assets/data/missions/gemini_4/audio_cues.csv",
                    "runtime_root": "assets/audio/comms/gemini_4",
                },
                errors,
            )
            self.assertEqual(errors, [], "\n".join(errors))
            self.assertEqual(stats, {"total": 1, "ready": 1})

    def test_derived_clip_checks_both_pointer_ids_against_derivation(self) -> None:
        with tempfile.TemporaryDirectory() as td:
            root = Path(td)
            source, cues, acquisition = self._fixture(root)
            with mock.patch.object(derive, "_run_ffmpeg", side_effect=self._fake_ffmpeg):
                output, provenance = derive.derive_capcom_clip(
                    root, cue_id="GT4_CRO_28", source_path=source, start_offset_s=252.375,
                    anchor_note="Reviewed anchor", alignment="pass_aligned",
                    acquisition_map=acquisition.relative_to(root),
                )
            asset = {
                "id": "CAPCOM_TEST", "state": "runtime_ready", "cue_index": str(cues.relative_to(root)),
                "runtime_root": "assets/audio/comms/gemini_4",
            }
            for path in (source, output):
                payload = path.read_bytes()
                path.write_text(
                    "version https://git-lfs.github.com/spec/v1\n"
                    f"oid sha256:{hashlib.sha256(payload).hexdigest()}\nsize {len(payload)}\n",
                    encoding="ascii",
                )
                errors = []
                validator._validate_capcom(root, asset, errors)
                self.assertEqual(errors, [], errors)
            manifest = json.loads(provenance.read_text(encoding="utf-8"))
            for section in ("runtime_audio_source", "output"):
                manifest[section]["sha256"] = "0" * 64
            provenance.write_text(json.dumps(manifest), encoding="utf-8")
            stats = validator._validate_capcom(root, asset, errors)
            self.assertEqual(stats["ready"], 0)
            for field in ("source", "output"):
                self.assertTrue(any(f"derivation {field} SHA-256" in error for error in errors), errors)

    def test_derivation_rejects_rounded_window_without_explicit_anchor(self) -> None:
        with tempfile.TemporaryDirectory() as td:
            root = Path(td)
            source, _, acquisition = self._fixture(root)
            with self.assertRaisesRegex(derive.DeriveError, "anchor_note is required"):
                derive.derive_capcom_clip(
                    root,
                    cue_id="GT4_CRO_28",
                    source_path=source,
                    start_offset_s=249.0,
                    anchor_note="",
                    alignment="pass_aligned",
                    acquisition_map=acquisition.relative_to(root),
                )

    def test_derivation_rejects_unmapped_or_wrong_master(self) -> None:
        with tempfile.TemporaryDirectory() as td:
            root = Path(td)
            source, _, acquisition = self._fixture(root)
            wrong = root / "reference/JSC-AUDIO-GT04/1322.flac"
            wrong.write_bytes(source.read_bytes())
            with self.assertRaisesRegex(derive.DeriveError, "maps to JSC-AUDIO-GT04/1330.flac"):
                derive.derive_capcom_clip(
                    root,
                    cue_id="GT4_CRO_28",
                    source_path=wrong,
                    start_offset_s=1.0,
                    anchor_note="reviewed anchor",
                    alignment="pass_aligned",
                    acquisition_map=acquisition.relative_to(root),
                )

    def test_derivation_rejects_master_tampered_after_ingest(self) -> None:
        with tempfile.TemporaryDirectory() as td:
            root = Path(td)
            source, _, acquisition = self._fixture(root)
            source.write_bytes(b"tampered")
            with self.assertRaisesRegex(derive.DeriveError, "do not match SOURCE.txt"):
                derive.derive_capcom_clip(
                    root,
                    cue_id="GT4_CRO_28",
                    source_path=source,
                    start_offset_s=252.375,
                    anchor_note="reviewed anchor",
                    alignment="pass_aligned",
                    acquisition_map=acquisition.relative_to(root),
                )

    def test_ffmpeg_plan_does_not_time_stretch_and_names_ogg_container(self) -> None:
        command = derive._ffmpeg_command(
            "ffmpeg", Path("master.flac"), Path("clip.ogg"), 12.5, 237.0
        )
        self.assertIn("-ss", command)
        self.assertIn("-t", command)
        self.assertNotIn("atempo", " ".join(command))
        self.assertEqual(command[-5:-3], ["-q:a", "6"])
        self.assertEqual(command[-3:-1], ["-f", "ogg"])


if __name__ == "__main__":
    unittest.main()
