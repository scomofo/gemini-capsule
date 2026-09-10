"""The outer-mould-line profiles must reproduce the drawing they came from.

These are not shape-preference tests. Each one re-derives a number printed on
McDonnell 52-00103 Rev B from the profile points, so a typo in a station or a
diameter fails here rather than reaching Blender.
"""

import json
import math
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "blender"))

import oml_profile as oml  # noqa: E402

TOL_DEG = 0.05
TOL_IN = 0.02


def station(asset_id, value):
    for row in oml.profile(asset_id):
        if abs(row[0] - value) < 1.0e-9:
            return row
    raise AssertionError("%s: no profile point at station Z%s" % (asset_id, value))


class ProfileShapeTests(unittest.TestCase):
    def test_profiles_run_nose_to_tail(self) -> None:
        for asset_id in oml.asset_ids():
            with self.subTest(asset_id):
                self.assertTrue(oml.is_monotonic_aft(asset_id))

    def test_every_point_is_drawing_or_derived(self) -> None:
        for asset_id in oml.asset_ids():
            for row in oml.profile(asset_id):
                with self.subTest(asset=asset_id, station=row[0]):
                    self.assertIn(row[2], {"drawing", "derived"})
                    self.assertTrue(row[3].strip())


class ReentryModuleTests(unittest.TestCase):
    def test_rr_taper_matches_the_printed_seven_degrees(self) -> None:
        fwd = station("GEO_REENTRY_MODULE", 233.97)
        aft = station("GEO_REENTRY_MODULE", 201.47)
        self.assertAlmostEqual(oml.half_angle_deg(fwd, aft), 7.0, delta=TOL_DEG)

    def test_rcs_section_is_cylindrical_and_matches_the_museum_object(self) -> None:
        fwd = station("GEO_REENTRY_MODULE", 201.47)
        aft = station("GEO_REENTRY_MODULE", 173.97)
        self.assertAlmostEqual(oml.half_angle_deg(fwd, aft), 0.0, places=9)
        # NASM A19670209000 records the cylindrical section as roughly
        # 25.5 in long and 39.5 in across; the drawing gives 27.50 and 38.66.
        self.assertAlmostEqual(abs(fwd[0] - aft[0]), 27.50, delta=TOL_IN)
        self.assertAlmostEqual(fwd[1], 39.5, delta=1.0)

    def test_conical_section_closes_on_the_heat_shield_base(self) -> None:
        fwd = station("GEO_REENTRY_MODULE", 173.97)
        aft = station("GEO_REENTRY_MODULE", 103.44)
        self.assertAlmostEqual(abs(fwd[0] - aft[0]), 70.53, delta=TOL_IN)
        self.assertAlmostEqual(aft[1], 90.00, places=9)
        self.assertAlmostEqual(oml.half_angle_deg(fwd, aft), 20.0, delta=0.1)

    def test_heat_shield_apex_follows_the_printed_two_degree_cone(self) -> None:
        edge = station("GEO_REENTRY_MODULE", 102.147)
        apex = station("GEO_REENTRY_MODULE", 100.577)
        self.assertAlmostEqual(edge[1], 89.898, places=9)
        self.assertAlmostEqual(apex[1], 0.0, places=9)
        # Measured from the base plane, not the axis: depth = r * tan(2 deg).
        depth = abs(edge[0] - apex[0])
        self.assertAlmostEqual(depth, (89.898 / 2.0) * math.tan(math.radians(2.0)), delta=TOL_IN)

    def test_envelope_is_the_recorded_13553_inches(self) -> None:
        nose = max(row[0] for row in oml.profile("GEO_REENTRY_MODULE"))
        self.assertAlmostEqual(nose - oml.STATION_HEATSHIELD_BASE, 135.53, delta=TOL_IN)


class AdapterTests(unittest.TestCase):
    def test_adapter_is_a_single_ten_degree_cone(self) -> None:
        fwd = station("GEO_ADAPTER", 103.44)
        mid = station("GEO_ADAPTER", 68.44)
        aft = station("GEO_ADAPTER", 13.44)
        self.assertAlmostEqual(oml.half_angle_deg(fwd, aft), 10.0, delta=TOL_DEG)
        # The section boundary sits on that cone rather than beside it.
        self.assertAlmostEqual(
            oml.half_angle_deg(fwd, mid), oml.half_angle_deg(fwd, aft), places=3
        )
        self.assertAlmostEqual(oml.length_in("GEO_ADAPTER"), 90.00, delta=TOL_IN)
        self.assertAlmostEqual(aft[1], 120.00, places=9)

    def test_heat_shield_base_steps_out_one_point_seven_inches(self) -> None:
        shield = station("GEO_REENTRY_MODULE", oml.STATION_HEATSHIELD_BASE)
        adapter = station("GEO_ADAPTER", oml.STATION_HEATSHIELD_BASE)
        self.assertAlmostEqual(shield[1] - adapter[1], 1.70, places=9)


class BodyFrameTests(unittest.TestCase):
    def test_conversion_matches_the_simulator_frame(self) -> None:
        self.assertAlmostEqual(
            oml.station_to_body_x_m(oml.STATION_ADAPTER_AFT), 13.44 * 0.0254, places=9
        )

    def test_profile_body_m_returns_radii_in_metres(self) -> None:
        points = oml.profile_body_m("GEO_REENTRY_MODULE")
        self.assertAlmostEqual(points[0][0], 238.97 * 0.0254, places=9)
        self.assertAlmostEqual(points[0][1], 0.0, places=9)
        self.assertAlmostEqual(points[4][1], 45.0 * 0.0254, places=9)


class ProvenanceTests(unittest.TestCase):
    def test_provenance_is_serialisable_and_names_its_source(self) -> None:
        for asset_id in oml.asset_ids():
            with self.subTest(asset_id):
                record = oml.provenance(asset_id)
                json.dumps(record)
                self.assertEqual(record["asset_id"], asset_id)
                self.assertEqual(record["source_id"], "SEDR-DWG")
                self.assertTrue(record["points"])
                self.assertNotIn("estimated", record["confidence"])

    def test_source_id_is_declared_by_the_manifest(self) -> None:
        manifest = json.loads(
            (ROOT / "assets/data/art/m5a_asset_manifest.json").read_text(encoding="utf-8")
        )
        for asset_id in oml.asset_ids():
            row = next(a for a in manifest["assets"] if a["id"] == asset_id)
            with self.subTest(asset_id):
                self.assertIn(oml.SOURCE_ID, row["source_ids"])
                self.assertIn("DATUM_ROOT", row["required_datum_markers"])

    def test_extra_datum_stations_lie_within_the_profile(self) -> None:
        for asset_id in oml.asset_ids():
            rows = oml.profile(asset_id)
            lo, hi = min(r[0] for r in rows), max(r[0] for r in rows)
            for name, value in oml.DATUM_STATIONS[asset_id].items():
                with self.subTest(marker=name):
                    self.assertTrue(lo <= value <= hi)

    def test_unknown_asset_is_refused(self) -> None:
        with self.assertRaises(KeyError):
            oml.profile("GEO_NOT_A_THING")



class RevolveTests(unittest.TestCase):
    SEGMENTS = 24

    def _mesh(self, asset_id):
        return oml.revolve(asset_id, self.SEGMENTS)

    def test_vertex_count_collapses_the_axis_points(self) -> None:
        for asset_id in oml.asset_ids():
            verts, _faces = self._mesh(asset_id)
            with self.subTest(asset_id):
                self.assertEqual(len(verts), oml.expected_vertex_count(asset_id, self.SEGMENTS))

    def test_uncapped_adapter_is_open_at_both_ends(self) -> None:
        verts, _faces = oml.revolve("GEO_ADAPTER", self.SEGMENTS, cap_ends=False)
        self.assertEqual(len(verts), 3 * self.SEGMENTS)

    def test_surface_is_closed(self) -> None:
        """Every directed edge appears once, and its reverse appears once."""
        for asset_id in oml.asset_ids():
            _verts, faces = self._mesh(asset_id)
            directed = {}
            for face in faces:
                for a, b in zip(face, face[1:] + face[:1]):
                    directed[(a, b)] = directed.get((a, b), 0) + 1
            with self.subTest(asset_id):
                self.assertTrue(all(count == 1 for count in directed.values()))
                for a, b in directed:
                    self.assertIn((b, a), directed, "open edge %s-%s in %s" % (a, b, asset_id))

    def test_faces_wind_outward(self) -> None:
        """A closed surface with outward normals encloses a positive volume."""
        for asset_id in oml.asset_ids():
            verts, faces = self._mesh(asset_id)
            volume = 0.0
            for face in faces:
                for i in range(1, len(face) - 1):
                    a, b, c = verts[face[0]], verts[face[i]], verts[face[i + 1]]
                    volume += (
                        a[0] * (b[1] * c[2] - b[2] * c[1])
                        - a[1] * (b[0] * c[2] - b[2] * c[0])
                        + a[2] * (b[0] * c[1] - b[1] * c[0])
                    ) / 6.0
            with self.subTest(asset_id):
                self.assertGreater(volume, 0.0)

    def test_vertices_sit_on_the_profile_radius(self) -> None:
        for asset_id in oml.asset_ids():
            verts, _faces = self._mesh(asset_id)
            radii = {round(x, 6): r for x, r in oml.profile_body_m(asset_id)}
            for vx, vy, vz in verts:
                with self.subTest(asset=asset_id, x=vx):
                    # Either on the profile, or the centre of an end cap.
                    self.assertIn(
                        round(math.hypot(vy, vz), 9),
                        {round(radii[round(vx, 6)], 9), 0.0},
                    )

    def test_too_few_segments_is_refused(self) -> None:
        with self.assertRaises(ValueError):
            oml.revolve("GEO_ADAPTER", 2)


if __name__ == "__main__":
    unittest.main()
