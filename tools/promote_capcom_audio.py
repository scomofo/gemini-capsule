#!/usr/bin/env python3
"""Promote provenance-checked direct-pass audio into the Gemini IV cue index.

Raw archive bytes must already have been ingested with ingest_reference.py.
This direct promoter is for a source file whose provenance is also the cue's
published timing/alignment source (for example a reviewed Carnarvon pass). It
copies the exact bytes into assets/audio/comms/gemini_4 and records separate
audio-byte provenance without overwriting the cue's alignment locator.

Derived clips from a different archival master use derive_capcom_clip.py.
"""
from __future__ import annotations

import argparse
import csv
import hashlib
import io
import os
import shutil
import sys
from pathlib import Path

DEFAULT_CUES = Path("assets/data/missions/gemini_4/audio_cues.csv")
DEFAULT_RUNTIME_ROOT = Path("assets/audio/comms/gemini_4")


class PromoteError(ValueError):
    pass


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()


def _asset_block_for_filename(source_manifest: Path, filename: str) -> dict[str, str]:
    if not source_manifest.is_file():
        raise PromoteError(f"missing provenance manifest: {source_manifest}")
    blocks: list[dict[str, str]] = []
    current: dict[str, str] = {}
    for line in source_manifest.read_text(encoding="utf-8").splitlines():
        if line.startswith("[asset ") and line.endswith("]"):
            if current:
                blocks.append(current)
            current = {"block": line}
            continue
        if ": " in line and current:
            key, value = line.split(": ", 1)
            current[key] = value
    if current:
        blocks.append(current)
    matches = [b for b in blocks if b.get("Stored filename") == filename]
    if len(matches) != 1:
        raise PromoteError(
            f"{source_manifest} must contain exactly one asset block for Stored filename: {filename}"
        )
    return matches[0]


def _safe_runtime_path(root: Path, destination: Path) -> Path:
    destination = Path(destination)
    if destination.is_absolute() or ".." in destination.parts:
        raise PromoteError(f"runtime destination must be repo-relative: {destination}")
    resolved_root = (root / DEFAULT_RUNTIME_ROOT).resolve()
    resolved = (root / destination).resolve()
    if resolved_root not in resolved.parents:
        raise PromoteError(f"runtime destination must be below {DEFAULT_RUNTIME_ROOT}: {destination}")
    return resolved


def promote_capcom_audio(
    root: Path,
    *,
    cue_id: str,
    source_path: Path,
    destination: Path | None = None,
    cues_path: Path = DEFAULT_CUES,
) -> tuple[Path, str]:
    root = Path(root)
    source_path = Path(source_path)
    if source_path.is_absolute():
        try:
            source_rel = source_path.resolve().relative_to(root.resolve())
        except ValueError as exc:
            raise PromoteError("source_path must be inside the repository") from exc
    else:
        source_rel = source_path
    if ".." in source_rel.parts or len(source_rel.parts) != 3 or source_rel.parts[0] != "reference":
        raise PromoteError("source_path must be reference/<source_ref>/<stored filename>")
    source_ref = source_rel.parts[1]
    source_abs = root / source_rel
    if not source_abs.is_file():
        raise PromoteError(f"source audio not found: {source_rel}")

    cues_abs = root / cues_path
    lines = cues_abs.read_text(encoding="utf-8").splitlines(keepends=True)
    if not lines:
        raise PromoteError("cue index is empty")
    header = next(csv.reader([lines[0]]))
    required = [
        "id",
        "source_ref",
        "source_file",
        "audio_source_ref",
        "audio_source_file",
        "derivation_manifest",
        "asset_path",
    ]
    try:
        indices = {name: header.index(name) for name in required}
    except ValueError as exc:
        raise PromoteError("cue index is missing direct-promotion provenance columns") from exc

    target_line: int | None = None
    target_row: list[str] | None = None
    for i, line in enumerate(lines[1:], start=1):
        row = next(csv.reader([line]))
        if not row or row[0].strip().startswith("#"):
            continue
        if len(row) < len(header):
            row.extend([""] * (len(header) - len(row)))
        if row[indices["id"]].strip() == cue_id:
            if target_line is not None:
                raise PromoteError(f"duplicate cue id: {cue_id}")
            target_line, target_row = i, row
    if target_row is None or target_line is None:
        raise PromoteError(f"unknown cue id: {cue_id}")
    if target_row[indices["asset_path"]].strip():
        raise PromoteError(
            f"cue {cue_id} already has asset_path={target_row[indices['asset_path']].strip()!r}"
        )
    if target_row[indices["audio_source_ref"]].strip() or target_row[indices["audio_source_file"]].strip():
        raise PromoteError(f"cue {cue_id} already records runtime audio provenance")
    if target_row[indices["derivation_manifest"]].strip():
        raise PromoteError(f"cue {cue_id} already records a derivation manifest")

    alignment_ref = target_row[indices["source_ref"]].strip()
    locator_file = target_row[indices["source_file"]].strip()
    if alignment_ref != source_ref:
        raise PromoteError(
            f"direct promotion requires the cue alignment source {alignment_ref!r}; "
            f"use derive_capcom_clip.py for audio from {source_ref!r}"
        )
    if locator_file and locator_file != source_abs.name:
        raise PromoteError(
            f"direct source filename {source_abs.name!r} disagrees with published cue locator {locator_file!r}"
        )

    provenance = root / "reference" / source_ref / "SOURCE.txt"
    block = _asset_block_for_filename(provenance, source_abs.name)
    recorded_hash = block.get("SHA-256", "")
    actual_hash = sha256_file(source_abs)
    if not recorded_hash or recorded_hash.lower() != actual_hash.lower():
        raise PromoteError(f"source bytes do not match SOURCE.txt SHA-256 for {source_abs.name}")

    suffix = source_abs.suffix.lower()
    if suffix not in {".wav", ".ogg", ".mp3"}:
        raise PromoteError(f"Godot runtime audio promotion supports .wav/.ogg/.mp3, got {suffix!r}")
    destination = destination or (DEFAULT_RUNTIME_ROOT / f"{cue_id}{suffix}")
    destination_abs = _safe_runtime_path(root, destination)
    if destination_abs.exists():
        raise PromoteError(f"runtime destination already exists: {destination}")
    destination_abs.parent.mkdir(parents=True, exist_ok=True)

    target_row[indices["audio_source_ref"]] = source_ref
    target_row[indices["audio_source_file"]] = source_abs.name
    target_row[indices["derivation_manifest"]] = ""
    target_row[indices["asset_path"]] = "res://" + destination.as_posix()
    out = io.StringIO()
    csv.writer(out, lineterminator="\n").writerow(target_row)
    replacement = out.getvalue()

    temp_audio = destination_abs.with_name(f".{destination_abs.name}.promote-{os.getpid()}")
    temp_csv = cues_abs.with_name(f".{cues_abs.name}.promote-{os.getpid()}")
    try:
        shutil.copyfile(source_abs, temp_audio)
        if sha256_file(temp_audio) != actual_hash:
            raise PromoteError("runtime copy failed checksum verification")
        new_lines = list(lines)
        new_lines[target_line] = replacement
        temp_csv.write_text("".join(new_lines), encoding="utf-8", newline="\n")
        temp_audio.replace(destination_abs)
        temp_csv.replace(cues_abs)
    finally:
        temp_audio.unlink(missing_ok=True)
        temp_csv.unlink(missing_ok=True)
    return destination_abs, actual_hash


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("cue_id")
    parser.add_argument("source_path", type=Path)
    parser.add_argument("--root", type=Path, default=Path("."))
    parser.add_argument("--destination", type=Path)
    parser.add_argument("--cues", type=Path, default=DEFAULT_CUES)
    args = parser.parse_args(argv)
    try:
        dest, digest = promote_capcom_audio(
            args.root,
            cue_id=args.cue_id,
            source_path=args.source_path,
            destination=args.destination,
            cues_path=args.cues,
        )
    except PromoteError as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        return 2
    print(f"promoted {args.cue_id} -> {dest} sha256={digest}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
