from __future__ import annotations

import py_compile
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


class M5ABlenderGateTests(unittest.TestCase):
    def test_blender_export_gate_is_valid_python_without_importing_bpy(self):
        script = ROOT / "tools/blender/export_m5a_glb.py"
        self.assertTrue(script.is_file())
        with tempfile.TemporaryDirectory() as td:
            target = Path(td) / "export_m5a_glb.pyc"
            py_compile.compile(str(script), cfile=str(target), doraise=True)
            self.assertTrue(target.is_file())


if __name__ == "__main__":
    unittest.main()
