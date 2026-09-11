"""tools/corrugation.py: regular ridges that tile, and a normal map to match."""

import math
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
sys.path.insert(0, str(Path(__file__).resolve().parent))

import corrugation as co  # noqa: E402
import make_material_maps as mm  # noqa: E402
from test_make_material_maps import png_pixels  # noqa: E402

SIZE = 64


class ProfileTests(unittest.TestCase):
    def test_profiles_stay_in_range(self) -> None:
        for profile in co.PROFILES:
            for i in range(200):
                v = co.profile_value(i / 200.0, profile)
                with self.subTest(profile=profile, i=i):
                    self.assertGreaterEqual(v, 0.0)
                    self.assertLessEqual(v, 1.0)

    def test_profiles_are_periodic(self) -> None:
        for profile in co.PROFILES:
            for phase in (0.0, 0.17, 0.5, 0.83):
                with self.subTest(profile=profile, phase=phase):
                    self.assertAlmostEqual(
                        co.profile_value(phase, profile),
                        co.profile_value(phase + 1.0, profile), places=9)

    def test_trapezoid_has_flat_crests_where_sine_does_not(self) -> None:
        """The point of the trapezoid: rolled sheet, not a round wave."""
        n = 400
        flat_trap = sum(1 for i in range(n)
                        if co.profile_value(i / n, "trapezoid") in (0.0, 1.0))
        flat_sine = sum(1 for i in range(n)
                        if co.profile_value(i / n, "sine") in (0.0, 1.0))
        self.assertGreater(flat_trap, 100)
        self.assertLessEqual(flat_sine, 2)

    def test_unknown_profile_is_refused(self) -> None:
        with self.assertRaises(ValueError):
            co.profile_value(0.0, "cellular")


class FieldTests(unittest.TestCase):
    def test_ridge_count_matches_the_request(self) -> None:
        for ridges in (4, 8, 16):
            row = co.height_field(256, ridges=ridges, profile="sine")[0]
            peaks = sum(1 for x in range(len(row))
                        if row[x] >= row[x - 1] and row[x] > row[(x + 1) % len(row)])
            with self.subTest(ridges=ridges):
                self.assertEqual(peaks, ridges)

    def test_field_tiles_in_u(self) -> None:
        """Wrapping past the last column must continue the same waveform."""
        size, ridges = 128, 8
        row = co.height_field(size, ridges=ridges, profile="trapezoid")[0]
        period = size // ridges
        for x in range(size):
            with self.subTest(x=x):
                self.assertAlmostEqual(row[x], row[(x + period) % size], places=9)

    def test_ridges_are_constant_along_v_without_seams(self) -> None:
        field = co.height_field(SIZE, ridges=8, seams=0)
        for row in field[1:]:
            self.assertEqual(row, field[0])

    def test_seams_cut_across_the_ridges(self) -> None:
        plain = co.height_field(SIZE, ridges=8, seams=0)
        seamed = co.height_field(SIZE, ridges=8, seams=2, seam_width=0.05, seam_depth=0.8)
        differing = [y for y in range(SIZE) if seamed[y] != plain[y]]
        self.assertTrue(differing, "seams changed nothing")
        self.assertLess(len(differing), SIZE, "seams must be local, not global")
        # A seam lowers the surface rather than raising it.
        y = differing[0]
        self.assertLessEqual(max(seamed[y]), max(plain[y]))

    def test_invalid_parameters_are_refused(self) -> None:
        for kwargs in ({"size": 1}, {"ridges": 0}, {"seams": -1}, {"seam_depth": 1.5}):
            args = {"size": SIZE, "ridges": 8}
            args.update(kwargs)
            with self.subTest(kwargs), self.assertRaises(ValueError):
                co.height_field(**args)


class NormalMapTests(unittest.TestCase):
    def _normals(self, field, relief=0.02):
        blob = mm.normal_png(SIZE, field, relief)
        px = png_pixels(blob, 3)
        return [(px[i] / 255 * 2 - 1, px[i + 1] / 255 * 2 - 1, px[i + 2] / 255 * 2 - 1)
                for i in range(0, len(px), 3)]

    def test_corrugation_tilts_across_the_ridges_only(self) -> None:
        """Parallel ridges vary the U component and leave V alone.

        Checked on the encoded bytes rather than the decoded floats: a signed
        zero stores as byte 128, which decodes to +1/255, so "no tilt" is the
        exact byte 128 and not a float near zero.
        """
        field = co.height_field(SIZE, ridges=8, seams=0)
        px = png_pixels(mm.normal_png(SIZE, field, 0.02), 3)
        self.assertEqual(set(px[1::3]), {128}, "ridges are not parallel")
        self.assertGreater(max(abs(n[0]) for n in self._normals(field)), 0.05,
                           "no ridge tilt at all")

    def test_normals_are_unit_length_and_outward(self) -> None:
        field = co.height_field(SIZE, ridges=8, seams=2)
        for nx, ny, nz in self._normals(field):
            self.assertGreater(nz, 0.0)
            self.assertAlmostEqual(math.sqrt(nx * nx + ny * ny + nz * nz), 1.0, delta=0.02)

    def test_seams_introduce_tilt_along_v(self) -> None:
        seamed = co.height_field(SIZE, ridges=8, seams=2, seam_width=0.05, seam_depth=0.8)
        self.assertGreater(max(abs(n[1]) for n in self._normals(seamed)), 1e-3)

    def test_generation_is_deterministic(self) -> None:
        a = co.height_field(SIZE, ridges=8, seams=2)
        b = co.height_field(SIZE, ridges=8, seams=2)
        self.assertEqual(mm.normal_png(SIZE, a, 0.02), mm.normal_png(SIZE, b, 0.02))


if __name__ == "__main__":
    unittest.main()


class PhysicalDimensionTests(unittest.TestCase):
    """The supplied Rene 41 bead dimensions, and what they do and do not settle."""

    def test_pitch_gives_ridges_per_metre(self) -> None:
        self.assertAlmostEqual(co.ridges_for(38.10, 1.0), 26.2467, places=4)
        self.assertAlmostEqual(co.ridges_for(38.10, 2.0), 52.4934, places=4)

    def test_nonsense_dimensions_are_refused(self) -> None:
        for pitch, tile in ((0.0, 1.0), (-1.0, 1.0), (38.1, 0.0)):
            with self.subTest(pitch=pitch, tile=tile), self.assertRaises(ValueError):
                co.ridges_for(pitch, tile)

    def test_supplied_widths_leave_no_flank(self) -> None:
        """bead + trough == pitch exactly, so a literal read is a square wave.

        The profile drawing shows sloped flanks, so the two cannot both be
        right. The tool refuses rather than silently producing vertical walls.
        """
        spec = co.RENE41_BEAD
        self.assertAlmostEqual(
            spec["bead_width_mm"] + spec["trough_width_mm"], spec["pitch_mm"], places=6)
        with self.assertRaises(ValueError):
            co.flat_fraction(spec["pitch_mm"], spec["bead_width_mm"], 0.0)

    def test_flank_allowance_yields_a_usable_crest(self) -> None:
        fraction = co.flat_fraction(38.10, 19.05, 2.0)
        self.assertAlmostEqual(fraction, (19.05 - 4.0) / 38.10, places=9)
        self.assertTrue(0.0 < fraction < 0.5)

    def test_an_over_wide_flank_is_refused(self) -> None:
        with self.assertRaises(ValueError):
            co.flat_fraction(38.10, 19.05, 12.0)

    def test_crest_fraction_reaches_the_profile(self) -> None:
        narrow = co.height_field(128, ridges=4, profile="trapezoid", flat=0.10)
        wide = co.height_field(128, ridges=4, profile="trapezoid", flat=0.45)
        flat_narrow = sum(1 for v in narrow[0] if v in (0.0, 1.0))
        flat_wide = sum(1 for v in wide[0] if v in (0.0, 1.0))
        self.assertGreater(flat_wide, flat_narrow)

    def test_describe_shows_the_rounding_against_the_specified_pitch(self) -> None:
        d = co.describe(26, "trapezoid", 3, 0.02, 0.6, 38.10, 1.0, 0.395)
        self.assertEqual(d["ridges_per_tile"], 26)
        self.assertAlmostEqual(d["physical"]["exact_ridges_for_tile"], 26.2467, places=4)
        self.assertNotEqual(d["ridges_per_tile"], d["physical"]["exact_ridges_for_tile"])

    def test_describe_without_a_pitch_says_the_count_is_a_choice(self) -> None:
        d = co.describe(24, "trapezoid", 0, 0.02, 0.6)
        self.assertNotIn("physical", d)
        self.assertIn("authoring choice", d["note"])

    def test_beryllium_is_recorded_as_flat(self) -> None:
        self.assertTrue(co.BERYLLIUM_IS_FLAT)
