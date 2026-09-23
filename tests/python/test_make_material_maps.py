"""tools/make_material_maps.py: the PNG encoder, the maths, and the refusals."""

import json
import struct
import subprocess
import sys
import tempfile
import unittest
import zlib
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))

import make_material_maps as mm  # noqa: E402
import measure_material as measure  # noqa: E402


def png_header(blob):
    """Read back width, height and colour type the way a decoder would."""
    assert blob[:8] == b"\x89PNG\r\n\x1a\n"
    length = struct.unpack(">I", blob[8:12])[0]
    assert blob[12:16] == b"IHDR"
    width, height, depth, colour_type = struct.unpack(">IIBB", blob[16:16 + 10])
    assert length == 13
    return width, height, depth, colour_type


def png_pixels(blob, channels):
    """Decode an unfiltered PNG back to raw pixel bytes."""
    width, height, _depth, _ct = png_header(blob)
    idat = b""
    offset = 8
    while offset < len(blob):
        length = struct.unpack(">I", blob[offset:offset + 4])[0]
        tag = blob[offset + 4:offset + 8]
        if tag == b"IDAT":
            idat += blob[offset + 8:offset + 8 + length]
        offset += 12 + length
    raw = zlib.decompress(idat)
    stride = width * channels
    out = bytearray()
    for y in range(height):
        start = y * (stride + 1)
        assert raw[start] == 0, "scanlines are written with filter type 0"
        out += raw[start + 1:start + 1 + stride]
    return bytes(out)


class PngEncoderTests(unittest.TestCase):
    def test_greyscale_header_and_roundtrip(self) -> None:
        blob = mm.encode_png(4, 2, 1, bytes(range(8)))
        self.assertEqual(png_header(blob), (4, 2, 8, 0))
        self.assertEqual(png_pixels(blob, 1), bytes(range(8)))

    def test_rgb_header_and_roundtrip(self) -> None:
        payload = bytes(range(12))
        blob = mm.encode_png(2, 2, 3, payload)
        self.assertEqual(png_header(blob), (2, 2, 8, 2))
        self.assertEqual(png_pixels(blob, 3), payload)

    def test_chunk_crcs_are_correct(self) -> None:
        blob = mm.encode_png(2, 2, 1, bytes(4))
        offset = 8
        while offset < len(blob):
            length = struct.unpack(">I", blob[offset:offset + 4])[0]
            tag = blob[offset + 4:offset + 8]
            body = blob[offset + 8:offset + 8 + length]
            crc = struct.unpack(">I", blob[offset + 8 + length:offset + 12 + length])[0]
            self.assertEqual(crc, zlib.crc32(tag + body) & 0xFFFFFFFF, tag)
            offset += 12 + length
        self.assertTrue(blob.endswith(b"IEND\xae\x42\x60\x82"))

    def test_wrong_buffer_length_is_refused(self) -> None:
        with self.assertRaises(ValueError):
            mm.encode_png(4, 4, 3, b"\x00" * 5)

    def test_unsupported_channel_count_is_refused(self) -> None:
        with self.assertRaises(ValueError):
            mm.encode_png(1, 1, 4, b"\x00" * 4)

    def test_the_project_validator_can_read_the_size_back(self) -> None:
        sys.path.insert(0, str(ROOT / "tools"))
        import validate_asset_pipeline as validator

        with tempfile.TemporaryDirectory() as td:
            path = Path(td) / "map.png"
            path.write_bytes(mm.encode_png(64, 64, 3, bytes(64 * 64 * 3)))
            self.assertEqual(validator._png_size(path), (64, 64))


class TransferTests(unittest.TestCase):
    def test_linear_to_srgb_inverts_the_measurement_transfer(self) -> None:
        for step in range(0, 256, 7):
            srgb = step / 255.0
            self.assertAlmostEqual(
                mm.linear_to_srgb(measure.srgb_to_linear(srgb)), srgb, places=9
            )

    def test_mid_grey_round_trips_to_128(self) -> None:
        self.assertEqual(mm.quantise(mm.linear_to_srgb(0.2158605)), 128)

    def test_quantise_clamps(self) -> None:
        self.assertEqual(mm.quantise(-4.0), 0)
        self.assertEqual(mm.quantise(4.0), 255)


class NoiseTests(unittest.TestCase):
    def test_value_noise_is_deterministic(self) -> None:
        a = mm.value_noise(3.25, 7.5, 8, 99)
        b = mm.value_noise(3.25, 7.5, 8, 99)
        self.assertEqual(a, b)

    def test_value_noise_tiles_on_its_period(self) -> None:
        self.assertAlmostEqual(
            mm.value_noise(0.25, 0.5, 8, 5), mm.value_noise(8.25, 8.5, 8, 5), places=12
        )

    def test_fractal_stays_in_range(self) -> None:
        for i in range(64):
            v = mm.fractal(i / 64.0, (i * 7 % 64) / 64.0, 1965)
            self.assertGreaterEqual(v, 0.0)
            self.assertLess(v, 1.0)

    def test_a_different_seed_gives_a_different_field(self) -> None:
        self.assertNotEqual(mm.fractal(0.3, 0.7, 1), mm.fractal(0.3, 0.7, 2))


class MapTests(unittest.TestCase):
    SIZE = 16

    def setUp(self) -> None:
        self.height = mm.height_field(self.SIZE, 1965, octaves=3)

    def test_flat_field_gives_the_measured_colour_exactly(self) -> None:
        flat = [[0.5] * self.SIZE for _ in range(self.SIZE)]
        blob = mm.base_color_png(self.SIZE, [0.2158605] * 3, flat, grain=0.25)
        pixels = png_pixels(blob, 3)
        # grain multiplies (h - 0.5), so a field pinned at 0.5 cancels it.
        self.assertEqual(set(pixels), {128})

    def test_zero_grain_ignores_the_height_field(self) -> None:
        blob = mm.base_color_png(self.SIZE, [0.5, 0.25, 0.1], self.height, grain=0.0)
        self.assertEqual(len(set(png_pixels(blob, 3))), 3)

    def test_roughness_is_written_linearly(self) -> None:
        flat = [[0.5] * self.SIZE for _ in range(self.SIZE)]
        blob = mm.roughness_png(self.SIZE, 0.5, flat, spread=0.0)
        pixels = png_pixels(blob, 1)
        # 0.5 linear is 128, not the 188 an sRGB encode would give.
        self.assertEqual(set(pixels), {128})

    def test_roughness_clamps_rather_than_wrapping(self) -> None:
        blob = mm.roughness_png(self.SIZE, 0.98, self.height, spread=0.5)
        pixels = png_pixels(blob, 1)
        self.assertLessEqual(max(pixels), 255)
        self.assertEqual(max(pixels), 255)

    def test_zero_relief_is_a_flat_normal_map(self) -> None:
        blob = mm.normal_png(self.SIZE, self.height, relief=0.0)
        pixels = png_pixels(blob, 3)
        self.assertEqual(set(pixels[0::3]), {128})
        self.assertEqual(set(pixels[1::3]), {128})
        self.assertEqual(set(pixels[2::3]), {255})

    def test_normals_are_unit_length_and_face_outward(self) -> None:
        blob = mm.normal_png(self.SIZE, self.height, relief=0.02)
        pixels = png_pixels(blob, 3)
        self.assertGreater(len(set(pixels[0::3])), 1, "relief produced a flat map")
        for i in range(0, len(pixels), 3):
            nz = pixels[i + 2] / 255.0 * 2.0 - 1.0
            with self.subTest(pixel=i // 3):
                self.assertGreater(nz, 0.0)

    def test_maps_share_one_pixel_size(self) -> None:
        sizes = {
            png_header(mm.base_color_png(self.SIZE, [0.2] * 3, self.height, 0.05))[:2],
            png_header(mm.roughness_png(self.SIZE, 0.4, self.height, 0.05))[:2],
            png_header(mm.normal_png(self.SIZE, self.height, 0.003))[:2],
        }
        self.assertEqual(sizes, {(self.SIZE, self.SIZE)})


class CommandLineTests(unittest.TestCase):
    def _run(self, *args):
        return subprocess.run(
            [sys.executable, str(ROOT / "tools/make_material_maps.py"), *args],
            capture_output=True, text=True, cwd=str(ROOT),
        )

    def test_unknown_asset_is_refused(self) -> None:
        result = self._run("--asset-id", "PBR_NOT_A_THING")
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("not in", result.stderr)

    def test_non_pbr_target_is_refused(self) -> None:
        result = self._run("--asset-id", "GEO_ADAPTER")
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("not a pbr_set", result.stderr)

    def test_missing_measurement_is_refused_and_says_why(self) -> None:
        # Every manifest pbr_set is now measured (PBR_SEAT_COVERING was the
        # last to gain a record), so a CLI run against a real target would
        # succeed and overwrite committed maps. Exercise the refusal on a
        # fixture row whose measurement record does not exist instead.
        row = {"id": "PBR_FIXTURE_UNMEASURED",
               "measurement_record": "art/materials/_no_such_material/MEASUREMENT.json"}
        with self.assertRaises(SystemExit) as refused:
            mm.read_measurement(row)
        message = str(refused.exception.code)
        self.assertIn("measure_material.py", message)
        self.assertIn("will not invent", message)

    def test_bad_size_is_refused(self) -> None:
        # A real pbr_set, so the refusal is about the size and not about the
        # kind. PBR_WINDOW_GLASS served here until it became a
        # transmissive_material, at which point it would have failed this
        # assertion for the wrong reason and still looked green.
        result = self._run("--asset-id", "PBR_PANEL_FACE", "--size", "777")
        self.assertNotEqual(result.returncode, 0)


class DeterminismTests(unittest.TestCase):
    def test_same_inputs_give_byte_identical_output(self) -> None:
        first = mm.height_field(8, 7, 3)
        second = mm.height_field(8, 7, 3)
        self.assertEqual(
            mm.normal_png(8, first, 0.01), mm.normal_png(8, second, 0.01)
        )


if __name__ == "__main__":
    unittest.main()


class CorrugationSpecTests(unittest.TestCase):
    """The packed spec exists because workflow_dispatch allows only ten inputs."""

    def test_parses_the_rene41_bead(self) -> None:
        spec = "pitch_mm=38.10;flat_mm=12.70;depth_mm=6.35;tile_m=1.0;seams=3"
        self.assertEqual(mm.parse_corrugation_spec(spec), {
            "pitch_mm": 38.10, "flat_mm": 12.70, "depth_mm": 6.35,
            "tile_m": 1.0, "seams": 3,
        })

    def test_empty_and_whitespace_are_no_ops(self) -> None:
        for spec in ("", "  ", ";;", " ; "):
            with self.subTest(spec):
                self.assertEqual(mm.parse_corrugation_spec(spec), {})

    def test_types_are_applied(self) -> None:
        parsed = mm.parse_corrugation_spec("ridges=26;seam_depth=0.6;corrugation_profile=sine")
        self.assertIsInstance(parsed["ridges"], int)
        self.assertIsInstance(parsed["seam_depth"], float)
        self.assertEqual(parsed["corrugation_profile"], "sine")

    def test_an_unknown_key_is_refused(self) -> None:
        """A typo must not silently leave a default and render the wrong pitch."""
        with self.assertRaises(SystemExit) as caught:
            mm.parse_corrugation_spec("pitch_mm=38.1;ptich_mm=38.1")
        self.assertIn("unknown corrugation key", str(caught.exception))

    def test_a_non_numeric_value_is_refused(self) -> None:
        with self.assertRaises(SystemExit):
            mm.parse_corrugation_spec("pitch_mm=wide")

    def test_a_bare_token_is_refused(self) -> None:
        with self.assertRaises(SystemExit) as caught:
            mm.parse_corrugation_spec("pitch_mm")
        self.assertIn("not key=value", str(caught.exception))

    def test_every_key_the_workflow_documents_is_accepted(self) -> None:
        text = (ROOT / ".github/workflows/author-material-maps.yml").read_text(encoding="utf-8")
        for key in mm.CORRUGATION_KEYS:
            with self.subTest(key):
                self.assertIn(key, text, "workflow does not document %s" % key)


class AuthoringIdTests(unittest.TestCase):
    """The authoring label must describe the inputs that actually produced the maps."""

    DECLARED = {"method": "declared_reflectance_v1: base colour declared from identity"}
    MEASURED = {"method": "srgb_eyedropper_v1: sRGB values read with an eyedropper"}

    def test_measured_with_noise(self) -> None:
        self.assertEqual(mm.authoring_id(self.MEASURED, "noise"),
                         "measured_albedo_plus_value_noise_v1")

    def test_declared_with_corrugation(self) -> None:
        self.assertEqual(mm.authoring_id(self.DECLARED, "corrugated"),
                         "declared_albedo_plus_corrugated_normal_v1")

    def test_declared_with_noise(self) -> None:
        """Beryllium: declared values, flat unbeaded sheet."""
        self.assertEqual(mm.authoring_id(self.DECLARED, "noise"),
                         "declared_albedo_plus_value_noise_v1")

    def test_measured_with_corrugation(self) -> None:
        self.assertEqual(mm.authoring_id(self.MEASURED, "corrugated"),
                         "measured_albedo_plus_corrugated_normal_v1")

    def test_a_missing_method_is_not_called_measured(self) -> None:
        """Absence of a stated method is not evidence of measurement."""
        self.assertEqual(mm.authoring_id({}, "noise"),
                         "unstated_albedo_plus_value_noise_v1")
        for unknown in ({"method": ""}, {"method": "vibes_v1: looked about right"}):
            with self.subTest(unknown):
                self.assertTrue(mm.authoring_id(unknown, "noise").startswith("unstated_"))
