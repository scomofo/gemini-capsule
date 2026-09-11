from __future__ import annotations

import json
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SOURCE_MAP = ROOT / "reference/incoming/sc4/crew_station_panel_sources.json"
SOURCE_PACKAGE = ROOT / "reference/FAM-PANEL/SOURCE.txt"


class CrewStationPanelSourceTests(unittest.TestCase):
    def _json(self, path: Path) -> dict:
        return json.loads(path.read_text(encoding="utf-8"))

    def test_report_8635_remains_bibliographic_until_fulltext_is_acquired(self) -> None:
        data = self._json(SOURCE_MAP)
        report = data["report_8635"]
        self.assertEqual(report["report"], "8635")
        self.assertEqual(report["contract"], "NASA NAS 9-170")
        self.assertFalse(report["fulltext_acquired"])
        self.assertIn("fulltext_not_located", report["status"])
        dates = {row["date"] for row in report["known_editions_or_revisions"]}
        self.assertEqual(dates, {"1962-02-20", "1962-07-13", "1963-01-15", "1964-04"})

    def test_sedr300_sc4_panel_figures_have_exact_verified_locators(self) -> None:
        data = self._json(SOURCE_MAP)
        sedr = data["sedr300_volume1"]
        self.assertEqual(sedr["source_id"], "FAM-PANEL")
        if SOURCE_PACKAGE.exists():
            self.assertEqual(sedr["status"], "source_package_ingested")
            self.assertEqual(sedr["rights_status"], "review_recorded_in_source_manifest")
            self.assertTrue(sedr["validator_source_package"])
            self.assertTrue(sedr["source_txt_present"])
        else:
            self.assertEqual(sedr["status"], "staging_only_not_citable")
            self.assertEqual(sedr["rights_status"], "rights_review_required")
            self.assertFalse(sedr["validator_source_package"])
            self.assertFalse(sedr["source_txt_present"])
        self.assertEqual(
            sedr["source_sha256"],
            "4206e4684fd24d35ade8242e9dceebc6466c6648cd7dc9b040f2101313c16907",
        )
        self.assertEqual(sedr["source_bytes"], 20_871_337)
        self.assertEqual(sedr["source_pdf_pages"], 485)

        sc4 = [row for row in sedr["figures"] if row.get("spacecraft") == "S/C 4"]
        self.assertEqual(len(sc4), 2)
        by_sheet = {row["sheet"]: row for row in sc4}
        self.assertEqual(by_sheet["3 of 5"]["printed_page"], "3-23")
        self.assertEqual(by_sheet["3 of 5"]["pdf_page"], 65)
        self.assertEqual(by_sheet["4 of 5"]["printed_page"], "3-24")
        self.assertEqual(by_sheet["4 of 5"]["pdf_page"], 66)
        for row in sc4:
            self.assertTrue(row["staged_file"].startswith("reference/incoming/sc4/cabin/panels/"))
            self.assertTrue(row["visual_verification"])

    def test_every_current_crew_station_row_has_an_explicit_support_boundary(self) -> None:
        data = self._json(SOURCE_MAP)
        rows = {row["row"]: row for row in data["datum_row_support"]}
        expected = {
            "Design eye point, command pilot, relative to seat reference",
            "Seat back angle",
            "Seat installation cant, whole seat",
            "Distance eye point to centre panel plane",
            "Centre panel tilt from vertical",
            "Left/right panel tilt and toe-in",
            "Hatch window, clear opening",
        }
        self.assertEqual(set(rows), expected)
        self.assertEqual(rows["Seat installation cant, whole seat"]["promotion"], "already sourced; unchanged by this pass")
        for name, row in rows.items():
            if name != "Seat installation cant, whole seat":
                self.assertEqual(row["promotion"], "blocked")

    def test_panel_figures_do_not_open_metric_geometry_or_material_gates(self) -> None:
        source_map = self._json(SOURCE_MAP)
        sedr = source_map["sedr300_volume1"]
        self.assertFalse(sedr["metric_installation_authority"])
        self.assertFalse(sedr["material_authority"])
        gate = source_map["gate"]
        for field in (
            "command_pilot_design_eye_point_eligible",
            "primary_panel_planes_eligible",
            "hatch_window_envelope_eligible",
            "quantitative_overlay_eligible",
        ):
            self.assertFalse(gate[field])


if __name__ == "__main__":
    unittest.main()
