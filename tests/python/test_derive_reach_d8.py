import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "tools"))
import derive_reach_d8 as d8  # noqa: E402


class DeriveReachD8(unittest.TestCase):
    def test_shoulder_plane_reach_matches_hand_arithmetic(self):
        # 64.8 + 13 * 1.02 = 78.06 cm; 72.4 + 13.26 = 85.66; 80.5 + 13.26 = 93.76
        self.assertAlmostEqual(d8.shoulder_plane_reach_m("p5"), 0.7806, places=4)
        self.assertAlmostEqual(d8.shoulder_plane_reach_m("p50"), 0.8566, places=4)
        self.assertAlmostEqual(d8.shoulder_plane_reach_m("p95"), 0.9376, places=4)

    def test_bounds_are_ordered_by_percentile(self):
        lows = [d8.pivot_reach_bounds_m(p)[0] for p in ("p5", "p50", "p95")]
        self.assertEqual(lows, sorted(lows))
        for p in ("p5", "p50", "p95"):
            lo, hi = d8.pivot_reach_bounds_m(p)
            self.assertLess(lo, hi)

    def test_model_reach_exceeds_every_fixed_shoulder_bound(self):
        # The point of the derivation: 0.95 m needs shoulder travel at every percentile.
        for p in ("p5", "p50", "p95"):
            self.assertGreater(d8.MODEL_REACH_M, d8.pivot_reach_bounds_m(p)[1])


if __name__ == "__main__":
    unittest.main()
