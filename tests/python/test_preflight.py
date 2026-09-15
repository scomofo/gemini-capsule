"""Preflight must distinguish unavailable checks from successful checks."""

import contextlib
import io
import subprocess
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

from tools import preflight


class PreflightTests(unittest.TestCase):
    def _result(self, stdout="", returncode=0, stderr=""):
        return subprocess.CompletedProcess([], returncode, stdout, stderr)

    def test_failed_lfs_inventory_blocks_preflight(self):
        failures = [self._result(returncode=1, stderr="git-lfs unavailable"),
                    FileNotFoundError("git unavailable")]
        for failure in failures:
            with self.subTest(failure=str(failure)):
                options = ({"side_effect": failure} if isinstance(failure, Exception)
                           else {"return_value": failure})
                output = io.StringIO()
                with patch.object(preflight, "find_godot", return_value="godot"), \
                     patch.object(preflight, "godot_version", return_value="4.4.1.stable"), \
                     patch.object(preflight.subprocess, "run", **options), \
                     patch.object(preflight, "_run") as run, \
                     contextlib.redirect_stdout(output), contextlib.redirect_stderr(output):
                    self.assertEqual(preflight.main([]), 2)
                run.assert_not_called()
                self.assertIn("Git LFS", output.getvalue())
                self.assertNotIn("[PASS]", output.getvalue())

    def test_successful_empty_inventory_is_valid(self):
        with patch.object(preflight.subprocess, "run", return_value=self._result()):
            self.assertEqual(preflight.lfs_pointers(), [])

    def test_inventory_checks_pointer_and_materialized_files(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            (root / "pointer.bin").write_bytes(preflight.LFS_HEADER + b"oid sha256:abc\n")
            (root / "actual.bin").write_bytes(b"actual asset payload")
            with patch.object(preflight, "ROOT", root), \
                 patch.object(preflight.subprocess, "run",
                              return_value=self._result("pointer.bin\nactual.bin\n")):
                self.assertEqual(preflight.lfs_pointers(), [Path("pointer.bin")])

    def test_missing_tracked_file_blocks_preflight(self):
        with tempfile.TemporaryDirectory() as directory:
            with patch.object(preflight, "ROOT", Path(directory)), \
                 patch.object(preflight, "find_godot", return_value="godot"), \
                 patch.object(preflight, "godot_version", return_value="4.4.1.stable"), \
                 patch.object(preflight.subprocess, "run",
                              return_value=self._result("missing.bin\n")):
                _, problems = preflight.check_prerequisites()
            self.assertTrue(problems)
            self.assertIn("missing.bin", " ".join(problems))

    def test_unreadable_tracked_file_blocks_preflight(self):
        with patch.object(preflight, "find_godot", return_value="godot"), \
             patch.object(preflight, "godot_version", return_value="4.4.1.stable"), \
             patch.object(preflight.subprocess, "run", return_value=self._result("asset.bin\n")), \
             patch.object(Path, "open", side_effect=PermissionError("access denied")):
            _, problems = preflight.check_prerequisites()
        self.assertTrue(problems)
        self.assertIn("asset.bin", " ".join(problems))

    def test_version_requires_exact_patch_number(self):
        for version, valid in [("4.4.1.stable.official.49a5bc7b6", True),
                               ("4.4.1", True), ("4.4.10.stable", False)]:
            with self.subTest(version=version), \
                 patch.object(preflight, "find_godot", return_value="godot"), \
                 patch.object(preflight, "godot_version", return_value=version), \
                 patch.object(preflight, "lfs_pointers", return_value=[]):
                _, problems = preflight.check_prerequisites()
                self.assertEqual(not problems, valid)


if __name__ == "__main__":
    unittest.main()
