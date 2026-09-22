from __future__ import annotations

import csv
import hashlib
import importlib.util
import json
import struct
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

CUE_HEADER = (
    "id,start_get_s,duration_s,source_ref,source_file,transcript_ref,transcript_page,"
    "alignment_confidence,event,audio_source_ref,audio_source_file,derivation_manifest,asset_path\n"
)


class M5AAssetPipelineTests(unittest.TestCase):
    def test_repository_manifest_is_structurally_valid_after_first_capcom_promotion(self):
        errors, report = validator.validate_manifest(ROOT)
        self.assertEqual(errors, [], "\n".join(errors))
        self.assertEqual(report["capcom_total"], 26)
        self.assertEqual(report["capcom_ready"], 1)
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
            (root / "docs/REFERENCE_SOURCES.md").write_text(
                "| ID | Title | Use |\n|---|---|---|\n", encoding="utf-8"
            )
            manifest = {
                "schema": 1,
                "required_audio_registry": "assets/data/presentation/audio_assets.json",
                "assets": [
                    {
                        "id": "PBR_TEST",
                        "kind": "pbr_set",
                        "state": "runtime_ready",
                        "source_ids": [],
                        "measurement_record": "art/materials/test/MEASUREMENT.json",
                        "provenance_path": "art/materials/test/PROVENANCE.json",
                        "master_maps": {
                            "base_color": "art/materials/test/base_color.png",
                            "roughness": "art/materials/test/roughness.png",
                            "normal": "art/materials/test/normal.png",
                        },
                        "runtime_maps": {
                            "base_color": "assets/textures/materials/test/base_color.png",
                            "roughness": "assets/textures/materials/test/roughness.png",
                            "normal": "assets/textures/materials/test/normal.png",
                        },
                    },
                    {
                        "id": "AUDIO",
                        "kind": "sampled_audio_library",
                        "state": "blocked_source",
                        "source_ids": [],
                        "registry_path": "assets/data/presentation/audio_assets.json",
                    },
                    {
                        "id": "CAPCOM",
                        "kind": "capcom_collection",
                        "state": "blocked_source",
                        "source_ids": [],
                        "cue_index": "assets/data/missions/gemini_4/audio_cues.csv",
                        "runtime_root": "assets/audio/comms/gemini_4",
                    },
                ],
            }
            (root / "assets/data/art/m5a_asset_manifest.json").write_text(
                json.dumps(manifest), encoding="utf-8"
            )
            registry = json.loads(
                (ROOT / "assets/data/presentation/audio_assets.json").read_text(encoding="utf-8")
            )
            (root / "assets/data/presentation/audio_assets.json").write_text(
                json.dumps(registry), encoding="utf-8"
            )
            (root / "assets/data/missions/gemini_4/audio_cues.csv").write_text(
                CUE_HEADER, encoding="utf-8"
            )
            errors, _ = validator.validate_manifest(root)
            self.assertTrue(any("measurement_record missing" in e for e in errors))
            self.assertTrue(any("master.base_color missing" in e for e in errors))

    def _geometry_fixture(self, root: Path, state="runtime_ready", kind="godot_geometry"):
        (root / "docs").mkdir()
        (root / "docs/REFERENCE_SOURCES.md").write_text(
            "| ID | Title | Use |\n|---|---|---|\n", encoding="utf-8"
        )
        asset = {
            "id": "GEO_TEST",
            "kind": kind,
            "state": state,
            "source_ids": [],
            "generator_path": "tools/export_test.gd",
            "glb_path": "assets/models/test.glb",
            "provenance_path": "art/provenance/test.json",
            "expected_scale_m": 1.0,
            "required_datum_markers": ["DATUM_ROOT"],
        }
        for rel, contents in (
            (asset["generator_path"], "extends SceneTree\n"),
            (asset["provenance_path"], '{"asset_id": "GEO_TEST"}\n'),
        ):
            path = root / rel
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(contents, encoding="utf-8")
        glb = root / asset["glb_path"]
        glb.parent.mkdir(parents=True)
        # A minimal glTF document keeps this fixture independent of Godot.
        document = json.dumps({"asset": {"version": "2.0"}, "nodes": [{"name": "DATUM_ROOT"}]}).encode()
        document += b" " * (-len(document) % 4)
        glb.write_bytes(
            struct.pack("<4sII", b"glTF", 2, 20 + len(document))
            + struct.pack("<I4s", len(document), b"JSON") + document
        )
        # These rows do not require audio files; geometry tests exercise the full
        # manifest dispatch without depending on the production audio backlog.
        audio_keys = "click breaker rotary button thump retro shock splash quindar squelch rumble fan breath".split()
        (root / "audio.json").write_text(json.dumps({
            "schema": 1,
            "assets": {key: {"state": "synthetic_allowed"} for key in audio_keys},
        }), encoding="utf-8")
        return asset

    def _validate_geometry_fixture(self, root: Path, asset: dict):
        (root / "manifest.json").write_text(json.dumps({
            "schema": 1, "required_audio_registry": "audio.json", "assets": [asset],
        }), encoding="utf-8")
        return validator.validate_manifest(root, Path("manifest.json"))

    def test_godot_geometry_passes_runtime_gate_without_blend_file(self):
        with tempfile.TemporaryDirectory() as td:
            root = Path(td)
            asset = self._geometry_fixture(root)
            errors, report = self._validate_geometry_fixture(root, asset)
            self.assertEqual(errors, [])
            self.assertEqual(report["kinds"], {"godot_geometry": 1})

    def test_godot_geometry_requires_generator_and_provenance_from_authoring(self):
        for state in ("authoring", "runtime_ready", "release_ready"):
            for field in ("generator_path", "provenance_path"):
                with self.subTest(state=state, field=field), tempfile.TemporaryDirectory() as td:
                    root = Path(td)
                    asset = self._geometry_fixture(root, state)
                    (root / asset[field]).unlink()
                    errors, _ = self._validate_geometry_fixture(root, asset)
                    self.assertTrue(any(f"{field} missing" in e for e in errors), errors)

    def test_godot_geometry_rejects_missing_generator_declaration(self):
        with tempfile.TemporaryDirectory() as td:
            root = Path(td)
            asset = self._geometry_fixture(root)
            del asset["generator_path"]
            errors, _ = self._validate_geometry_fixture(root, asset)
            self.assertTrue(any("generator_path missing" in e for e in errors), errors)

    def test_godot_geometry_rejects_generator_path_outside_repository(self):
        with tempfile.TemporaryDirectory() as td:
            root = Path(td)
            asset = self._geometry_fixture(root, "ready_for_authoring")
            asset["generator_path"] = "../export_test.gd"
            errors, _ = self._validate_geometry_fixture(root, asset)
            self.assertTrue(any("asset path must be repo-relative" in e for e in errors), errors)

    def test_godot_geometry_rejects_missing_and_invalid_runtime_glb(self):
        for contents, message in ((None, "glb_path missing"), (b"not a GLB", "GLB too short"),
                                  (struct.pack("<4sII", b"glTF", 2, 16), "GLB length header")):
            with self.subTest(contents=contents), tempfile.TemporaryDirectory() as td:
                root = Path(td)
                asset = self._geometry_fixture(root)
                glb = root / asset["glb_path"]
                if contents is None:
                    glb.unlink()
                else:
                    glb.write_bytes(contents)
                errors, _ = self._validate_geometry_fixture(root, asset)
                self.assertTrue(any(message in e for e in errors), errors)

    def test_godot_geometry_preserves_scale_and_marker_requirements(self):
        for field, value, message in (("expected_scale_m", 0.01, "expected_scale_m must be 1.0"),
                                      ("required_datum_markers", [], "required_datum_markers"),
                                      ("required_datum_markers", ["ROOT"], "required_datum_markers")):
            with self.subTest(field=field, value=value), tempfile.TemporaryDirectory() as td:
                root = Path(td)
                asset = self._geometry_fixture(root)
                asset[field] = value
                errors, _ = self._validate_geometry_fixture(root, asset)
                self.assertTrue(any(message in e for e in errors), errors)

    def test_blender_geometry_still_requires_blend_despite_generator(self):
        with tempfile.TemporaryDirectory() as td:
            root = Path(td)
            asset = self._geometry_fixture(root, kind="blender_geometry")
            errors, _ = self._validate_geometry_fixture(root, asset)
            self.assertTrue(any("blend_path missing" in e for e in errors), errors)

    def test_soft_goods_accept_godot_owner_but_still_require_runtime_dependencies(self):
        with tempfile.TemporaryDirectory() as td:
            root = Path(td)
            owner = self._geometry_fixture(root)
            goods = {
                "id": "GOODS_TEST", "kind": "soft_goods", "state": "runtime_ready",
                "owner_geometry_id": owner["id"], "material_dependencies": ["PBR_TEST"],
                "provenance_path": owner["provenance_path"],
            }
            material = {"id": "PBR_TEST", "kind": "pbr_set", "state": "runtime_ready"}
            by_id = {row["id"]: row for row in (owner, goods, material)}
            errors = []
            validator._validate_soft_goods(root, goods, by_id, errors)
            self.assertEqual(errors, [])
            owner["state"] = "authoring"
            material["state"] = "authoring"
            validator._validate_soft_goods(root, goods, by_id, errors)
            self.assertTrue(any("requires owner geometry" in e for e in errors), errors)
            self.assertTrue(any("requires material" in e for e in errors), errors)

    def _audio_recipe_fixture(self, root: Path):
        keys = "click breaker rotary button thump retro shock splash quindar squelch rumble fan breath".split()
        (root / "audio-provenance.json").write_text('{"origin":"procedural_estimate"}', encoding="utf-8")
        rows = {}
        for key in keys:
            recipe = {
                "origin": "procedural_estimate", "status": "user_authorized_estimate",
                "provenance_path": "audio-provenance.json",
            }
            if key in {"rumble", "fan", "breath"}:
                recipe.update({
                    "generator": "continuous_tone_noise",
                    "harmonics": [{"frequency_hz": 118.0, "amplitude": 0.5}],
                    "noise_amplitude": 0.15, "modulation_frequency_hz": 0.4, "modulation_depth": 1.0,
                })
            else:
                recipe.update({
                    "generator": "decaying_tone_noise", "duration_s": 0.03,
                    "frequency_hz": 3200.0, "noise_mix": 0.7, "decay_time_fraction": 0.35,
                })
            rows[key] = {"state": "blocked_source", "fallback_recipe": recipe}
        return {"schema": 2, "assets": rows}

    def _validate_audio_fixture(self, root: Path, registry: dict):
        (root / "audio.json").write_text(json.dumps(registry), encoding="utf-8")
        errors = []
        validator._validate_audio_registry(root, {"required_audio_registry": "audio.json"}, errors)
        return errors

    def test_schema2_audio_registry_accepts_complete_estimates_without_promoting_samples(self):
        with tempfile.TemporaryDirectory() as td:
            root = Path(td)
            registry = self._audio_recipe_fixture(root)
            self.assertEqual(self._validate_audio_fixture(root, registry), [])
            # Estimate readiness cannot satisfy recorded-master requirements.
            registry["assets"]["click"]["state"] = "runtime_ready"
            errors = self._validate_audio_fixture(root, registry)
            self.assertTrue(any("master_path missing" in e for e in errors), errors)
            self.assertTrue(any("asset_path missing" in e for e in errors), errors)

    def test_schema1_audio_registry_keeps_legacy_compatibility_without_recipes(self):
        with tempfile.TemporaryDirectory() as td:
            root = Path(td)
            registry = self._audio_recipe_fixture(root)
            registry["schema"] = 1
            for row in registry["assets"].values():
                del row["fallback_recipe"]
            self.assertEqual(self._validate_audio_fixture(root, registry), [])

    def test_schema2_audio_registry_rejects_missing_or_malformed_recipe_and_provenance(self):
        for value in (None, "invalid", []):
            with self.subTest(recipe=value), tempfile.TemporaryDirectory() as td:
                root = Path(td)
                registry = self._audio_recipe_fixture(root)
                registry["assets"]["click"]["fallback_recipe"] = value
                errors = self._validate_audio_fixture(root, registry)
                self.assertTrue(any("fallback_recipe must be an object" in e for e in errors), errors)
        with tempfile.TemporaryDirectory() as td:
            root = Path(td)
            registry = self._audio_recipe_fixture(root)
            (root / "audio-provenance.json").unlink()
            errors = self._validate_audio_fixture(root, registry)
            self.assertTrue(any("provenance_path missing" in e for e in errors), errors)

    def test_schema2_audio_registry_rejects_invalid_one_shot_parameters_and_origin(self):
        for field, value in (
            ("origin", "historical_recording"), ("status", "measured"), ("generator", "unknown"),
            ("duration_s", 0.0), ("duration_s", 11.0), ("duration_s", None),
            ("frequency_hz", 12000.0), ("frequency_hz", float("nan")),
            ("noise_mix", -1.0), ("noise_mix", True), ("decay_time_fraction", float("inf")),
        ):
            with self.subTest(field=field, value=value), tempfile.TemporaryDirectory() as td:
                root = Path(td)
                registry = self._audio_recipe_fixture(root)
                registry["assets"]["click"]["fallback_recipe"][field] = value
                errors = self._validate_audio_fixture(root, registry)
                self.assertTrue(any(f"fallback_recipe.{field}" in e for e in errors), errors)

    def test_schema2_audio_registry_rejects_invalid_continuous_parameters(self):
        for field, value in (
            ("generator", "decaying_tone_noise"), ("harmonics", {}), ("harmonics", [None]),
            ("harmonics", [{"frequency_hz": 100.0, "amplitude": 0.5}] * 9),
            ("harmonics", [{"frequency_hz": -1.0, "amplitude": 0.5}]),
            ("harmonics", [{"frequency_hz": 100.0, "amplitude": 2.0}]),
            ("noise_amplitude", float("nan")), ("modulation_frequency_hz", 21.0),
            ("modulation_depth", "0.5"),
        ):
            with self.subTest(field=field, value=value), tempfile.TemporaryDirectory() as td:
                root = Path(td)
                registry = self._audio_recipe_fixture(root)
                registry["assets"]["fan"]["fallback_recipe"][field] = value
                errors = self._validate_audio_fixture(root, registry)
                self.assertTrue(any(f"fallback_recipe.{field}" in e for e in errors), errors)

    def _capcom_fixture(self, root: Path):
        (root / "reference/CRO-GT04").mkdir(parents=True)
        (root / "assets/data/missions/gemini_4").mkdir(parents=True)
        source = root / "reference/CRO-GT04/pass.mp3"
        source.write_bytes(b"synthetic-test-audio-bytes")
        digest = hashlib.sha256(source.read_bytes()).hexdigest()
        (root / "reference/CRO-GT04/SOURCE.txt").write_text(
            "# Reference source manifest\nFormat: gemini-capsule-reference-source-v1\n"
            "Source ID: CRO-GT04\n\n[asset PASS]\nAsset ID: PASS\n"
            "Stored filename: pass.mp3\n"
            f"SHA-256: {digest}\n",
            encoding="utf-8",
        )
        cues = root / "assets/data/missions/gemini_4/audio_cues.csv"
        cues.write_text(
            CUE_HEADER
            + "# comment survives promotion\n"
            + "GT4_TEST,10,20,CRO-GT04,pass.mp3,GT04-TEC,1,pass_aligned,test,,,,\n",
            encoding="utf-8",
        )
        return source, cues, digest

    def test_direct_capcom_promotion_preserves_timing_locator_and_records_byte_source(self):
        with tempfile.TemporaryDirectory() as td:
            root = Path(td)
            source, cues, digest = self._capcom_fixture(root)
            dest, actual = promoter.promote_capcom_audio(
                root, cue_id="GT4_TEST", source_path=source
            )
            self.assertEqual(actual, digest)
            self.assertTrue(dest.is_file())
            self.assertEqual(dest.read_bytes(), source.read_bytes())
            text = cues.read_text(encoding="utf-8")
            self.assertIn("# comment survives promotion", text)
            with cues.open(newline="", encoding="utf-8") as stream:
                row = next(csv.DictReader(line for line in stream if not line.startswith("#")))
            self.assertEqual(row["source_ref"], "CRO-GT04")
            self.assertEqual(row["source_file"], "pass.mp3")
            self.assertEqual(row["audio_source_ref"], "CRO-GT04")
            self.assertEqual(row["audio_source_file"], "pass.mp3")
            self.assertEqual(row["derivation_manifest"], "")
            self.assertEqual(
                row["asset_path"], "res://assets/audio/comms/gemini_4/GT4_TEST.mp3"
            )

    def test_direct_promotion_rejects_different_byte_source_from_timing_source(self):
        with tempfile.TemporaryDirectory() as td:
            root = Path(td)
            _, cues, _ = self._capcom_fixture(root)
            jsc = root / "reference/JSC-AUDIO-GT04/1330.mp3"
            jsc.parent.mkdir(parents=True)
            jsc.write_bytes(b"jsc-test")
            digest = hashlib.sha256(jsc.read_bytes()).hexdigest()
            (jsc.parent / "SOURCE.txt").write_text(
                "[asset JSC]\nStored filename: 1330.mp3\n"
                f"SHA-256: {digest}\n",
                encoding="utf-8",
            )
            with self.assertRaisesRegex(promoter.PromoteError, "use derive_capcom_clip.py"):
                promoter.promote_capcom_audio(root, cue_id="GT4_TEST", source_path=jsc)
            self.assertNotIn("JSC-AUDIO-GT04", cues.read_text(encoding="utf-8"))

    def test_capcom_promotion_rejects_tampered_source(self):
        with tempfile.TemporaryDirectory() as td:
            root = Path(td)
            source, _, _ = self._capcom_fixture(root)
            source.write_bytes(b"changed-after-ingestion")
            with self.assertRaises(promoter.PromoteError):
                promoter.promote_capcom_audio(root, cue_id="GT4_TEST", source_path=source)


if __name__ == "__main__":
    unittest.main()
