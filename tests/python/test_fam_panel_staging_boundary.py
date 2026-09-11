from __future__ import annotations

import importlib.util
import json
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SOURCE_MAP = ROOT / "reference/incoming/sc4/crew_station_panel_sources.json"
PANEL_DIR = ROOT / "reference/incoming/sc4/cabin/panels"
SOURCE_PACKAGE = ROOT / "reference/FAM-PANEL/SOURCE.txt"
M5A_MANIFEST = ROOT / "assets/data/art/m5a_asset_manifest.json"


def load_module(name: str, path: Path):
    spec = importlib.util.spec_from_file_location(name, path)
    module = importlib.util.module_from_spec(spec)
    assert spec.loader is not None
    spec.loader.exec_module(module)
    return module


validator = load_module("validate_asset_pipeline_fam_panel", ROOT / "tools/validate_asset_pipeline.py")


class FamPanelStagingBoundaryTests(unittest.TestCase):
    def test_fam_panel_metadata_matches_staging_or_ingested_state(self) -> None:
        data = json.loads(SOURCE_MAP.read_text(encoding="utf-8"))
        sedr = data["sedr300_volume1"]
        self.assertEqual(sedr["source_id"], "FAM-PANEL")

        if SOURCE_PACKAGE.exists():
            # After an explicit rights-reviewed ingest, FAM-PANEL is a real
            # validator source package for the evidence roles the manual can
            # actually support. That does not promote line art into metric or
            # material authority.
            self.assertEqual(sedr["status"], "source_package_ingested")
            self.assertEqual(sedr["rights_status"], "review_recorded_in_source_manifest")
            self.assertTrue(sedr["validator_source_package"])
            self.assertTrue(sedr["source_txt_present"])
            self.assertEqual(sedr["source_manifest"], "reference/FAM-PANEL/SOURCE.txt")
        else:
            self.assertEqual(sedr["status"], "staging_only_not_citable")
            self.assertEqual(sedr["rights_status"], "rights_review_required")
            self.assertFalse(sedr["validator_source_package"])
            self.assertFalse(sedr["source_txt_present"])

        self.assertFalse(sedr["source_txt_expected_while_staging"])
        self.assertFalse(sedr["metric_installation_authority"])
        self.assertFalse(sedr["material_authority"])
        self.assertFalse((PANEL_DIR / "SOURCE.txt").exists())
        self.assertTrue(
            all(
                row.get("staged_file", "").startswith("reference/incoming/")
                for row in sedr["figures"]
                if row.get("spacecraft") == "S/C 4"
            )
        )

    def test_staged_files_cannot_substitute_for_source_txt_gate(self) -> None:
        with tempfile.TemporaryDirectory() as td:
            root = Path(td)
            (root / "docs").mkdir()
            (root / "docs/REFERENCE_SOURCES.md").write_text(
                "| ID | Title | Use |\n|---|---|---|\n| FAM-PANEL | staged line art | layout |\n",
                encoding="utf-8",
            )
            staged = root / "reference/incoming/sc4/cabin/panels"
            staged.mkdir(parents=True)
            (staged / "sheet.png").write_bytes(b"staged-only")

            errors: list[str] = []
            asset = {
                "id": "GEO_TEST_PANELS",
                "state": "ready_for_authoring",
                "source_ids": ["FAM-PANEL"],
            }
            validator._check_sources(root, asset, {"FAM-PANEL"}, errors)
            self.assertTrue(
                any(
                    "requires materialized reference/FAM-PANEL/SOURCE.txt" in error
                    for error in errors
                ),
                errors,
            )

    def test_line_art_is_geometry_layout_evidence_not_pbr_evidence(self) -> None:
        data = json.loads(SOURCE_MAP.read_text(encoding="utf-8"))
        sedr = data["sedr300_volume1"]
        self.assertEqual(sedr["evidence_role"], "configuration_layout_control_topology")
        self.assertEqual(
            set(sedr["material_claims_disallowed"]),
            {
                "paint/base_color",
                "metallic_response",
                "roughness",
                "wear",
                "gloss",
                "normal_detail",
            },
        )

        manifest = json.loads(M5A_MANIFEST.read_text(encoding="utf-8"))
        assets = {row["id"]: row for row in manifest["assets"]}
        panel_pbr = assets["PBR_PANEL_FACE"]
        panel_geo = assets["GEO_PANELS"]

        # Paint/reflectance comes from material/photo evidence and later
        # measurements, never from the monochrome FAM-PANEL line art.
        self.assertNotIn("FAM-PANEL", panel_pbr["source_ids"])
        self.assertTrue(panel_pbr["measurement_required"])
        self.assertIn("NASA-IMG", panel_pbr["source_ids"])
        self.assertIn("NASM", panel_pbr["source_ids"])

        # FAM-PANEL remains relevant to geometry/configuration. Even after a
        # citable package is ingested, the SC-4 line art is not dimensioned
        # installation geometry, so GEO_PANELS remains blocked on that metric
        # source boundary until a suitable drawing/specification is acquired.
        self.assertIn("FAM-PANEL", panel_geo["source_ids"])
        self.assertEqual(panel_geo["state"], "blocked_source")
        self.assertIn("dimensioned installation geometry", panel_geo["notes"])


if __name__ == "__main__":
    unittest.main()
