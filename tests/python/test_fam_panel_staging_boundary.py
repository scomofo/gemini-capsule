from __future__ import annotations

import json
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SOURCE_MAP = ROOT / "reference/incoming/sc4/crew_station_panel_sources.json"
PANEL_DIR = ROOT / "reference/incoming/sc4/cabin/panels"


class FamPanelStagingBoundaryTests(unittest.TestCase):
    def test_fam_panel_pages_are_staging_not_validator_sources(self) -> None:
        data = json.loads(SOURCE_MAP.read_text(encoding="utf-8"))
        sedr = data["sedr300_volume1"]
        self.assertEqual(sedr["status"], "panel_figures_located_and_staged_non_citable")
        self.assertEqual(sedr["rights_status"], "review_required_before_reference_ingestion")
        self.assertFalse((PANEL_DIR / "SOURCE.txt").exists())
        self.assertTrue(all(row.get("staged_file", "").startswith("reference/incoming/")
                            for row in sedr["figures"] if row.get("spacecraft") == "S/C 4"))

    def test_line_art_is_layout_only_not_material_authority(self) -> None:
        data = json.loads(SOURCE_MAP.read_text(encoding="utf-8"))
        sedr = data["sedr300_volume1"]
        rule = sedr["promotion_rule"].lower()
        self.assertIn("configuration", rule)
        self.assertIn("not a dimensioned", rule)
        # Monochrome/manual line art can constrain identity/topology/layout,
        # never paint colour, metallic response, roughness, wear or other PBR values.
        forbidden_material_claims = ("roughness=", "metallic=", "base_color=", "paint_color=")
        serialized = json.dumps(sedr).lower()
        for claim in forbidden_material_claims:
            self.assertNotIn(claim, serialized)


if __name__ == "__main__":
    unittest.main()
