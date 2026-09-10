from __future__ import annotations

import hashlib
import importlib.util
import json
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]

def load_module(name: str, path: Path):
    spec = importlib.util.spec_from_file_location(name, path)
    module = importlib.util.module_from_spec(spec)
    assert spec.loader is not None
    spec.loader.exec_module(module)
    return module

validator = load_module("validate_asset_pipeline", ROOT / "tools/validate_asset_pipeline.py")
promoter = load_module("promote_capcom_audio", ROOT / "tools/promote_capcom_audio.py")

class M5AAssetPipelineTests(unittest.TestCase):
    def test_repository_manifest_is_structurally_valid_while_assets_are_blocked(self):
        errors, report = validator.validate_manifest(ROOT)
        self.assertEqual(errors, [], "\n".join(errors))
        self.assertEqual(report["capcom_total"], 26)
        self.assertEqual(report["capcom_ready"], 0)
        self.assertGreaterEqual(report["kinds"].get("pbr_set", 0), 1)
        self.assertGreaterEqual(report["kinds"].get("soft_goods", 0), 1)
        self.assertGreaterEqual(report["kinds"].get("blender_geometry", 0), 1)

    def test_runtime_ready_pbr_requires_measurement_and_maps(self):
        with tempfile.TemporaryDirectory() as td:
            root = Path(td)
            (root / "docs").mkdir()
            (root / "assets/data/art").mkdir(parents=True)
            (root / "assets/data/presentation").mkdir(parents=True)
            (root / "assets/data/missions/gemini_4").mkdir(parents=True)
            (root / "docs/REFERENCE_SOURCES.md").write_text("| ID | Title | Use |\n|---|---|---|\n", encoding="utf-8")
            manifest = {
                "schema": 1,
                "required_audio_registry": "assets/data/presentation/audio_assets.json",
                "assets": [
                    {"id": "PBR_TEST", "kind": "pbr_set", "state": "runtime_ready", "source_ids": [], "measurement_record": "art/materials/test/MEASUREMENT.json", "provenance_path": "art/materials/test/PROVENANCE.json", "master_maps": {"base_color": "art/materials/test/base_color.png", "roughness": "art/materials/test/roughness.png", "normal": "art/materials/test/normal.png"}, "runtime_maps": {"base_color": "assets/textures/materials/test/base_color.png", "roughness": "assets/textures/materials/test/roughness.png", "normal": "assets/textures/materials/test/normal.png"}},
                    {"id": "AUDIO", "kind": "sampled_audio_library", "state": "blocked_source", "source_ids": [], "registry_path": "assets/data/presentation/audio_assets.json"},
                    {"id": "CAPCOM", "kind": "capcom_collection", "state": "blocked_source", "source_ids": [], "cue_index": "assets/data/missions/gemini_4/audio_cues.csv", "runtime_root": "assets/audio/comms/gemini_4"}
                ]
            }
            (root / "assets/data/art/m5a_asset_manifest.json").write_text(json.dumps(manifest), encoding="utf-8")
            registry = json.loads((ROOT / "assets/data/presentation/audio_assets.json").read_text(encoding="utf-8"))
            (root / "assets/data/presentation/audio_assets.json").write_text(json.dumps(registry), encoding="utf-8")
            (root / "assets/data/missions/gemini_4/audio_cues.csv").write_text("id,start_get_s,duration_s,source_ref,source_file,transcript_ref,transcript_page,alignment_confidence,event,asset_path\n", encoding="utf-8")
            errors, _ = validator.validate_manifest(root)
            self.assertTrue(any("measurement_record missing" in e for e in errors))
            self.assertTrue(any("master.base_color missing" in e for e in errors))

    def _capcom_fixture(self, root: Path):
        (root / "reference/CRO-GT04").mkdir(parents=True)
        (root / "assets/data/missions/gemini_4").mkdir(parents=True)
        source = root / "reference/CRO-GT04/pass.mp3"
        source.write_bytes(b"synthetic-test-audio-bytes")
        digest = hashlib.sha256(source.read_bytes()).hexdigest()
        (root / "reference/CRO-GT04/SOURCE.txt").write_text(
            "# Reference source manifest\nFormat: gemini-capsule-reference-source-v1\nSource ID: CRO-GT04\n\n"
            "[asset PASS]\nAsset ID: PASS\nStored filename: pass.mp3\n"
            f"SHA-256: {digest}\n", encoding="utf-8")
        cues = root / "assets/data/missions/gemini_4/audio_cues.csv"
        cues.write_text(
            "id,start_get_s,duration_s,source_ref,source_file,transcript_ref,transcript_page,alignment_confidence,event,asset_path\n"
            "# comment survives promotion\n"
            "GT4_TEST,10,20,CRO-GT04,,GT04-TEC,1,pass_aligned,test,\n", encoding="utf-8")
        return source, cues, digest

    def test_capcom_promotion_requires_source_manifest_hash_and_updates_one_row(self):
        with tempfile.TemporaryDirectory() as td:
            root = Path(td)
            source, cues, digest = self._capcom_fixture(root)
            dest, actual = promoter.promote_capcom_audio(root, cue_id="GT4_TEST", source_path=source)
            self.assertEqual(actual, digest)
            self.assertTrue(dest.is_file())
            self.assertEqual(dest.read_bytes(), source.read_bytes())
            text = cues.read_text(encoding="utf-8")
            self.assertIn("# comment survives promotion", text)
            self.assertIn("pass.mp3", text)
            self.assertIn("res://assets/audio/comms/gemini_4/GT4_TEST.mp3", text)

    def test_capcom_promotion_rejects_tampered_source(self):
        with tempfile.TemporaryDirectory() as td:
            root = Path(td)
            source, _, _ = self._capcom_fixture(root)
            source.write_bytes(b"changed-after-ingestion")
            with self.assertRaises(promoter.PromoteError):
                promoter.promote_capcom_audio(root, cue_id="GT4_TEST", source_path=source)

if __name__ == "__main__":
    unittest.main()
