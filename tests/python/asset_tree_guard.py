"""Keep tests from damaging real asset paths.

Several tests exercise the material tools through their command line, which
means they write to the paths the manifest names. That was harmless while
those directories were empty. It stopped being harmless the moment a real
measurement lived there: a cleanup step that deleted
``art/materials/window_glass/MEASUREMENT.json`` destroyed a committed
declaration, and a test asserting that same target had no measurement instead
found one, ran to completion, and left stray PNGs in the tree.

``preserved_tree`` snapshots the directories a test is about to touch and puts
them back exactly: files it changed are restored, files it created are
removed, files it deleted come back. A test may now write wherever it needs to
without the suite being destructive.
"""

from __future__ import annotations

import contextlib
import shutil
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def _snapshot(directory: Path) -> dict[Path, bytes]:
    if not directory.exists():
        return {}
    return {p: p.read_bytes() for p in directory.rglob("*") if p.is_file()}


@contextlib.contextmanager
def preserved_tree(*relative_dirs: str):
    """Restore the given repository directories to their prior state on exit."""
    dirs = [ROOT / rel for rel in relative_dirs]
    existed = [d.exists() for d in dirs]
    snapshots = [_snapshot(d) for d in dirs]
    try:
        yield
    finally:
        for directory, was_there, before in zip(dirs, existed, snapshots):
            if not was_there:
                if directory.exists():
                    shutil.rmtree(directory)
                continue
            for path in list(directory.rglob("*")):
                if path.is_file() and path not in before:
                    path.unlink()
            for path, data in before.items():
                path.parent.mkdir(parents=True, exist_ok=True)
                if not path.exists() or path.read_bytes() != data:
                    path.write_bytes(data)
