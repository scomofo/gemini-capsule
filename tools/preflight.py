#!/usr/bin/env python3
"""Run contributor prerequisites and the local automated test suite."""

from __future__ import annotations

import argparse
import os
import shutil
import subprocess
import sys
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
GODOT_VERSION = "4.4.1"
LFS_HEADER = b"version https://git-lfs.github.com/spec/v1\n"


class PrerequisiteError(RuntimeError):
    """A prerequisite could not be checked, so preflight cannot pass."""


def _run(command: list[str]) -> bool:
    print("+", " ".join(command), flush=True)
    return subprocess.run(command, cwd=ROOT, check=False).returncode == 0


def find_godot() -> str | None:
    configured = os.environ.get("GODOT", "")
    if configured:
        return configured
    return shutil.which("godot") or shutil.which("godot4")


def godot_version(binary: str) -> str | None:
    try:
        result = subprocess.run(
            [binary, "--version"], capture_output=True, text=True, check=False
        )
    except OSError:
        return None
    if result.returncode != 0:
        return None
    return result.stdout.strip()


def lfs_pointers() -> list[Path]:
    try:
        result = subprocess.run(
            ["git", "lfs", "ls-files", "-n"],
            cwd=ROOT,
            capture_output=True,
            text=True,
            check=False,
        )
    except OSError as exc:
        raise PrerequisiteError(f"cannot inventory Git LFS objects: {exc}") from exc
    if result.returncode != 0:
        detail = result.stderr.strip() or f"exit code {result.returncode}"
        raise PrerequisiteError(f"cannot inventory Git LFS objects: {detail}; install Git LFS and run git lfs pull")
    pointers: list[Path] = []
    for name in result.stdout.splitlines():
        path = ROOT / name
        try:
            with path.open("rb") as asset:
                header = asset.read(len(LFS_HEADER))
        except OSError as exc:
            raise PrerequisiteError(f"cannot read Git LFS object {name}: {exc}; run git lfs pull") from exc
        if header == LFS_HEADER:
            pointers.append(path.relative_to(ROOT))
    return pointers


def check_prerequisites() -> tuple[str | None, list[str]]:
    problems: list[str] = []
    binary = find_godot()
    version = godot_version(binary) if binary else None
    if not binary:
        problems.append(
            f"Godot {GODOT_VERSION} was not found; install it or set GODOT=/path/to/godot"
        )
    elif not version or not (version == GODOT_VERSION or version.startswith(GODOT_VERSION + ".")):
        problems.append(
            f"Godot {GODOT_VERSION} is required, but {binary} reports {version or 'no version'}"
        )
    try:
        pointers = lfs_pointers()
    except PrerequisiteError as exc:
        problems.append(str(exc))
        pointers = []
    if pointers:
        sample = ", ".join(map(str, pointers[:3]))
        suffix = f" (and {len(pointers) - 3} more)" if len(pointers) > 3 else ""
        problems.append(
            f"{len(pointers)} Git LFS objects are pointer files: {sample}{suffix}; run git lfs pull"
        )
    return binary, problems


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--check-only", action="store_true", help="only diagnose prerequisites"
    )
    parser.add_argument(
        "--skip-gut", action="store_true", help="run Python checks and Godot import only"
    )
    return parser


def main(argv: list[str] | None = None) -> int:
    args = build_parser().parse_args(argv)
    binary, problems = check_prerequisites()
    for problem in problems:
        print(f"[PREREQUISITE] {problem}", file=sys.stderr)
    if problems:
        return 2
    print(f"[PASS] Godot {godot_version(binary or '')}")
    print("[PASS] Git LFS objects are materialized")
    if args.check_only:
        return 0

    checks = [
        [sys.executable, "-m", "compileall", "-q", "tools", "tests/python"],
        [sys.executable, "tests/python/asset_tree_guard.py"],
        [sys.executable, "-m", "unittest", "discover", "-s", "tests/python", "-p", "test_*.py"],
        [binary or "godot", "--headless", "--path", ".", "--import"],
    ]
    if not args.skip_gut:
        checks.append(
            [binary or "godot", "--headless", "--path", ".", "-s", "addons/gut/gut_cmdln.gd", "-gexit"]
        )
    for command in checks:
        if not _run(command):
            print(f"[FAIL] {' '.join(command)}", file=sys.stderr)
            return 1
    print("[PASS] preflight complete")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
