"""The transmissive_material kind and its gate.

A pbr_set is described by a base_color, roughness and normal trio. A window is
not: what a photograph records at one is the reflection and whatever lies
behind it, so there is no diffuse albedo to sample and no roughness map to
author. PBR_WINDOW_GLASS sat unpromoted because the only way past the pbr_set
gate was to author three maps that describe nothing, and this kind exists so
that promotion can mean the optical values are recorded instead.
"""
from __future__ import annotations

import importlib.util
import json
import subprocess
import sys
import unittest

from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from asset_tree_guard import preserved_tree  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
MANIFEST = ROOT / "assets/data/art/m5a_asset_manifest.json"


def _load(name: str, path: Path):
    spec = importlib.util.spec_from_file_location(name, path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


validator = _load("validate_asset_pipeline_transmissive", ROOT / "tools/validate_asset_pipeline.py")


def _row(asset_id: str) -> dict:
    manifest = json.loads(MANIFEST.read_text(encoding="utf-8"))
    return next(a for a in manifest["assets"] if a["id"] == asset_id)


class TransmissiveKindTests(unittest.TestCase):
    def test_kind_is_registered(self) -> None:
        self.assertIn("transmissive_material", validator.VALID_KINDS)

    def test_window_glass_uses_it_and_carries_no_map_set(self) -> None:
        row = _row("PBR_WINDOW_GLASS")
        self.assertEqual(row["kind"], "transmissive_material")
        self.assertNotIn("master_maps", row)
        self.assertNotIn("runtime_maps", row)
        self.assertTrue(row["shader_path"].endswith("gemini_window_glass.gdshader"))
        self.assertTrue((ROOT / row["shader_path"]).is_file())

    def test_current_row_passes_its_gate(self) -> None:
        errors: list[str] = []
        validator._validate_transmissive(ROOT, _row("PBR_WINDOW_GLASS"), errors)
        self.assertEqual(errors, [], "\n".join(errors))

    def test_map_fields_are_refused(self) -> None:
        row = dict(_row("PBR_WINDOW_GLASS"))
        row["runtime_maps"] = {"base_color": "a.png", "roughness": "b.png", "normal": "c.png"}
        errors: list[str] = []
        validator._validate_transmissive(ROOT, row, errors)
        self.assertTrue(
            any("must not carry runtime_maps" in e for e in errors),
            "authoring three PNGs must not become a way past this gate: %s" % errors,
        )

    def test_runtime_ready_requires_a_declared_transmission(self) -> None:
        # Pins the gate, not the current contents of the record. Written first
        # against the live record while transmission was still missing, which
        # made it pass for a reason that evaporated the moment the value was
        # declared. A gate test has to supply its own input.
        record = json.loads((ROOT / "art/materials/window_glass/MEASUREMENT.json").read_text())
        record.pop("transmission", None)
        probe_path = ROOT / "art/materials/window_glass/MEASUREMENT.gate_probe.json"
        probe_path.write_text(json.dumps(record), encoding="utf-8")
        try:
            row = dict(_row("PBR_WINDOW_GLASS"))
            row["state"] = "runtime_ready"
            row["measurement_record"] = "art/materials/window_glass/MEASUREMENT.gate_probe.json"
            errors: list[str] = []
            validator._validate_transmissive(ROOT, row, errors)
            self.assertTrue(
                any("must declare 'transmission'" in e for e in errors),
                "a record without transmission must not reach runtime_ready: %s" % errors,
            )
        finally:
            probe_path.unlink(missing_ok=True)

    def test_out_of_range_optical_values_are_refused(self) -> None:
        record = json.loads((ROOT / "art/materials/window_glass/MEASUREMENT.json").read_text())
        record["ior"] = 0.8          # below 1.0 is not a dielectric
        record["transmission"] = 1.4  # outside 0..1
        probe_path = ROOT / "art/materials/window_glass/MEASUREMENT.range_probe.json"
        probe_path.write_text(json.dumps(record), encoding="utf-8")
        try:
            row = dict(_row("PBR_WINDOW_GLASS"))
            row["state"] = "runtime_ready"
            row["measurement_record"] = "art/materials/window_glass/MEASUREMENT.range_probe.json"
            errors: list[str] = []
            validator._validate_transmissive(ROOT, row, errors)
            self.assertTrue(any("dielectric range" in e for e in errors), errors)
            self.assertTrue(any("outside 0..1" in e for e in errors), errors)
        finally:
            probe_path.unlink(missing_ok=True)

    def test_declared_values_are_range_checked(self) -> None:
        record = json.loads((ROOT / "art/materials/window_glass/MEASUREMENT.json").read_text())
        self.assertGreater(record["ior"], 1.0)
        self.assertLessEqual(record["ior"], 3.0)
        self.assertEqual(record["metallic"]["value"], 0.0, "glass is a dielectric")

    def test_declare_material_accepts_a_transmissive_target(self) -> None:
        # The counterpart to the refusal below, and the reason the two tools
        # need different answers. Re-kinding the row without this made the one
        # tool that can record a window's values refuse to, which would have
        # left the kind unable to reach runtime_ready by any route.
        import importlib.util as _il
        spec = _il.spec_from_file_location("measure_material_kinds", ROOT / "tools/measure_material.py")
        mm = _il.module_from_spec(spec)
        spec.loader.exec_module(mm)
        target = mm.manifest_target("PBR_WINDOW_GLASS", kinds=("pbr_set", "transmissive_material"))
        self.assertEqual(target["kind"], "transmissive_material")
        with self.assertRaises(mm.MeasureError):
            mm.manifest_target("PBR_WINDOW_GLASS")  # default stays pbr_set-only

    def test_transmission_is_declared_with_its_tension_recorded(self) -> None:
        record = json.loads((ROOT / "art/materials/window_glass/MEASUREMENT.json").read_text())
        self.assertIn("transmission", record)
        self.assertTrue(record.get("citation_pending"), "the source is still owed")
        # 0.92 is a single-pane figure by Fresnel from the declared IOR, while
        # the basis calls the window multi-pane. The record must say so rather
        # than let the number pass as settled.
        self.assertIn("pane", str(record.get("notes", "")).lower())

    def test_provenance_is_emitted_for_the_kind_with_no_maps(self) -> None:
        # make_material_maps.py writes PROVENANCE.json as a by-product of
        # rendering three maps. A transmissive material has none, so without
        # this the row could never reach runtime_ready: not for want of
        # evidence, but because the only writer hung off a step it lacks.
        row = _row("PBR_WINDOW_GLASS")
        provenance = ROOT / row["provenance_path"]
        self.assertTrue(provenance.is_file(), "declare_material.py must emit provenance here")
        d = json.loads(provenance.read_text())
        self.assertEqual(d["asset_id"], "PBR_WINDOW_GLASS")
        self.assertEqual(d["authored_by"], "tools/declare_material.py")
        self.assertEqual(d["consumed_by"], row["shader_path"])
        self.assertIn("transmission", d["declared_values"])
        # A declaration has no source frame. Saying so beats empty source
        # fields, which read as a missing source rather than an absent one.
        self.assertNotIn("source_file", d)
        self.assertIn("no_source_image", d)

    def test_declaring_a_pbr_set_does_not_clobber_its_map_provenance(self) -> None:
        # A pbr_set's PROVENANCE.json belongs to make_material_maps.py and
        # carries the authoring parameters that produced its maps. Emitting
        # from here for every kind would silently drop them.
        target = ROOT / "art/materials/beryllium_shingle"
        before = (target / "PROVENANCE.json").read_bytes()
        with preserved_tree("art/materials/beryllium_shingle"):
            subprocess.run(
                [sys.executable, str(ROOT / "tools/declare_material.py"),
                 "--asset-id", "PBR_BERYLLIUM_SHINGLE", "--srgb", "182,182,182",
                 "--roughness", "0.30", "--metallic", "1.0",
                 "--basis", "guard test", "--pending-citation", "--force"],
                capture_output=True, text=True, cwd=ROOT,
            )
            after = (target / "PROVENANCE.json").read_bytes()
        self.assertEqual(before, after, "a pbr_set's map provenance must be left alone")

    def test_measure_material_refuses_a_transmissive_target(self) -> None:
        # The refusal this kind exists to make permanent: an eyedropper reading
        # of a window measures the reflection and the view through it.
        result = subprocess.run(
            [sys.executable, str(ROOT / "tools/measure_material.py"),
             "--asset-id", "PBR_WINDOW_GLASS", "--source-id", "NASA-IMG",
             "--source-file", "README.md",
             "--sample", "name=a;srgb=1,2,3", "--sample", "name=b;srgb=4,5,6"],
            capture_output=True, text=True, cwd=ROOT,
        )
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("not a pbr_set", result.stderr)


if __name__ == "__main__":
    unittest.main()
