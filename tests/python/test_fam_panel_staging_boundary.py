from __future__ import annotations

import json
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SOURCE_MAP = ROOT / "reference/incoming/sc4/crew_station_panel_sources.json"
PANEL_DIR = ROOT / "reference/incoming/sc4/cabin/panels"
M5A_MANIFEST = ROOT / "assets/data/art/m5a_asset_manifest.json"


class FamPanelStagingBoundaryTests(unittest.TestCase):
    def test_fam_panel_pages_are_staging_not_validator_sources(self) -> None:
        data = json.loads(SOURCE_MAP.read_text(encoding="utf-8"))
        sedr = data["sedr300_volume1"]
        self.assertEqual(sedr["source_id"], "FAM-PANEL")
        self.assertEqual(sedr["status"], "staging_only_not_citable")
        self.assertEqual(sedr["rights_status"], "rights_review_required")
        self.assertFalse(sedr["validator_source_package"])
        self.assertFalse(sedr["source_txt_present"])
        self.assertFalse(sedr["source_txt_expected_while_staging"])
        self.assertFalse(sedr["metric_installation_authority"])
        self.assertFalse(sedr["material_authority"])

        # FAM-PANEL is deliberately staged under reference/incoming. It is not
        # an ingested reference/FAM-PANEL/SOURCE.txt package and therefore
        # cannot satisfy validate_asset_pipeline.py's authoring source gate.
        self.assertFalse((ROOT / "reference/FAM-PANEL/SOURCE.txt").exists())
        self.assertFalse((PANEL_DIR / "SOURCE.txt").exists())
        self.assertTrue(
            all(
                row.get("staged_file", "").startswith("reference/incoming/")
                for row in sedr["figures"]
                if row.get("spacecraft") == "S/C 4"
            )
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

        # FAM-PANEL remains relevant to geometry/configuration, but stays
        # blocked until a citable SOURCE.txt package exists and metric panel
        # installation geometry is independently sourced.
        self.assertIn("FAM-PANEL", panel_geo["source_ids"])
        self.assertEqual(panel_geo["state"], "blocked_source")
        self.assertIn("SOURCE.txt", panel_geo["notes"])


if __name__ == "__main__":
    unittest.main()
