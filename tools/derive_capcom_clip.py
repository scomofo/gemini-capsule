#!/usr/bin/env python3
"""Derive one runtime CAPCOM clip from a provenance-checked archival master.

This is intentionally separate from promote_capcom_audio.py. A curated pass may
be promoted byte-for-byte when its rights are reviewed; a NASA/JSC vault reel
must instead be clipped only after an operator supplies an explicit, reviewed
source offset and transcript/listening anchor.
"""
from __future__ import annotations

import argparse
import csv
import hashlib
import io
import json
import os
import subprocess
import sys
from datetime import datetime, timezone
from pathlib import Path

DEFAULT_CUES = Path("assets/data/missions/gemini_4/audio_cues.csv")
DEFAULT_ACQUISITION_MAP = Path("reference/gemini4_audio_acquisition.csv")
DEFAULT_RUNTIME_ROOT = Path("assets/audio/comms/gemini_4")
DEFAULT_PROVENANCE_ROOT = Path("art/audio/provenance")
ALIGNMENTS = {"pass_aligned", "line_aligned", "sample_aligned"}


class DeriveError(ValueError):
    pass


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()


def _manifest_block(source_manifest: Path, filename: str) -> dict[str, str]:
    if not source_manifest.is_file():
        raise DeriveError(f"missing provenance manifest: {source_manifest}")
    blocks: list[dict[str, str]] = []
    current: dict[str, str] = {}
    for line in source_manifest.read_text(encoding="utf-8").splitlines():
        if line.startswith("[asset ") and line.endswith("]"):
            if current:
                blocks.append(current)
            current = {"block": line}
        elif ": " in line and current:
            key, value = line.split(": ", 1)
            current[key] = value
    if current:
        blocks.append(current)
    matches = [block for block in blocks if block.get("Stored filename") == filename]
    if len(matches) != 1:
        raise DeriveError(
            f"{source_manifest} must contain exactly one asset block for Stored filename: {filename}"
        )
    return matches[0]


def _repo_relative_source(root: Path, source_path: Path) -> tuple[Path, str, str]:
    root = root.resolve()
    source_path = Path(source_path)
    if source_path.is_absolute():
        try:
            rel = source_path.resolve().relative_to(root)
        except ValueError as exc:
            raise DeriveError("source_path must be inside the repository") from exc
    else:
        rel = source_path
    if ".." in rel.parts or len(rel.parts) != 3 or rel.parts[0] != "reference":
        raise DeriveError("source_path must be reference/<source_ref>/<stored filename>")
    return rel, rel.parts[1], rel.parts[2]


def _safe_output(root: Path, relative: Path, required_root: Path, label: str) -> Path:
    relative = Path(relative)
    if relative.is_absolute() or ".." in relative.parts:
        raise DeriveError(f"{label} must be repo-relative: {relative}")
    absolute = (root / relative).resolve()
    allowed = (root / required_root).resolve()
    if allowed not in absolute.parents:
        raise DeriveError(f"{label} must be below {required_root}: {relative}")
    return absolute


def _read_table(path: Path, key: str) -> tuple[list[str], list[dict[str, str]]]:
    with path.open(newline="", encoding="utf-8") as stream:
        filtered = (line for line in stream if not line.lstrip().startswith("#"))
        reader = csv.DictReader(filtered)
        if reader.fieldnames is None or key not in reader.fieldnames:
            raise DeriveError(f"bad CSV header in {path}: missing {key}")
        rows = [{k: (v or "").strip() for k, v in raw.items()} for raw in reader]
        return list(reader.fieldnames), rows


def _cue_record(lines: list[str], cue_id: str) -> tuple[list[str], int, list[str]]:
    if not lines:
        raise DeriveError("cue index is empty")
    header = next(csv.reader([lines[0]]))
    required = {
        "id", "duration_s", "source_ref", "source_file", "alignment_confidence",
        "audio_source_ref", "audio_source_file", "derivation_manifest", "asset_path",
    }
    missing = required - set(header)
    if missing:
        raise DeriveError(f"cue index is missing columns: {sorted(missing)}")
    found: tuple[int, list[str]] | None = None
    for index, line in enumerate(lines[1:], start=1):
        row = next(csv.reader([line]))
        if not row or row[0].strip().startswith("#"):
            continue
        if len(row) < len(header):
            row.extend([""] * (len(header) - len(row)))
        if row[header.index("id")].strip() == cue_id:
            if found is not None:
                raise DeriveError(f"duplicate cue id: {cue_id}")
            found = (index, row)
    if found is None:
        raise DeriveError(f"unknown cue id: {cue_id}")
    return header, found[0], found[1]


def _mapped_master(acquisition_map: Path, cue_id: str) -> dict[str, str]:
    _, rows = _read_table(acquisition_map, "cue_id")
    matches = [row for row in rows if row.get("cue_id") == cue_id]
    if len(matches) != 1:
        raise DeriveError(f"acquisition map must contain exactly one row for {cue_id}")
    row = matches[0]
    if not row.get("master_ref") or not row.get("master_file") or not row.get("master_url"):
        raise DeriveError(f"{cue_id} has no explicit archival-master mapping")
    return row


def _ffmpeg_command(
    ffmpeg: str,
    source: Path,
    destination: Path,
    start_offset_s: float,
    duration_s: float,
) -> list[str]:
    return [
        ffmpeg, "-nostdin", "-hide_banner", "-loglevel", "error", "-n",
        "-i", str(source), "-ss", f"{start_offset_s:.6f}", "-t", f"{duration_s:.6f}",
        "-map", "0:a:0", "-vn", "-c:a", "libvorbis", "-q:a", "6",
        "-f", "ogg", str(destination),
    ]


def _run_ffmpeg(command: list[str]) -> None:
    try:
        completed = subprocess.run(command, capture_output=True, text=True, check=False)
    except OSError as exc:
        raise DeriveError(f"cannot run ffmpeg: {exc}") from exc
    if completed.returncode != 0:
        detail = completed.stderr.strip() or completed.stdout.strip() or f"exit {completed.returncode}"
        raise DeriveError(f"ffmpeg failed: {detail}")


def derive_capcom_clip(
    root: Path,
    *,
    cue_id: str,
    source_path: Path,
    start_offset_s: float,
    anchor_note: str,
    alignment: str,
    destination: Path | None = None,
    provenance_path: Path | None = None,
    cues_path: Path = DEFAULT_CUES,
    acquisition_map: Path = DEFAULT_ACQUISITION_MAP,
    ffmpeg: str = "ffmpeg",
) -> tuple[Path, Path]:
    root = Path(root)
    if start_offset_s < 0.0:
        raise DeriveError("start_offset_s must be non-negative")
    if not anchor_note.strip():
        raise DeriveError("anchor_note is required; do not derive from a rounded reel window alone")
    if alignment not in ALIGNMENTS:
        raise DeriveError(f"alignment must be one of {sorted(ALIGNMENTS)}")

    source_rel, source_ref, source_file = _repo_relative_source(root, source_path)
    source_abs = root / source_rel
    if not source_abs.is_file():
        raise DeriveError(f"source master not found: {source_rel}")
    mapped = _mapped_master(root / acquisition_map, cue_id)
    if mapped["master_ref"] != source_ref or mapped["master_file"] != source_file:
        raise DeriveError(
            f"{cue_id} maps to {mapped['master_ref']}/{mapped['master_file']}, "
            f"not {source_ref}/{source_file}"
        )

    cue_abs = root / cues_path
    lines = cue_abs.read_text(encoding="utf-8").splitlines(keepends=True)
    header, line_index, row = _cue_record(lines, cue_id)
    idx = {name: header.index(name) for name in header}
    if row[idx["asset_path"]].strip() or row[idx["audio_source_ref"]].strip() or row[idx["audio_source_file"]].strip():
        raise DeriveError(f"cue {cue_id} already records runtime audio")
    if row[idx["derivation_manifest"]].strip():
        raise DeriveError(f"cue {cue_id} already records a derivation manifest")
    duration_s = float(row[idx["duration_s"]])
    if duration_s <= 0.0:
        raise DeriveError(f"cue {cue_id} has non-positive duration")

    source_manifest = root / "reference" / source_ref / "SOURCE.txt"
    block = _manifest_block(source_manifest, source_file)
    source_hash = sha256_file(source_abs)
    if block.get("SHA-256", "").lower() != source_hash.lower():
        raise DeriveError(f"source bytes do not match SOURCE.txt SHA-256 for {source_file}")

    destination = destination or (DEFAULT_RUNTIME_ROOT / f"{cue_id}.ogg")
    if destination.suffix.lower() != ".ogg":
        raise DeriveError("derived runtime CAPCOM clips must be .ogg")
    output_abs = _safe_output(root, destination, DEFAULT_RUNTIME_ROOT, "runtime destination")
    provenance_path = provenance_path or (DEFAULT_PROVENANCE_ROOT / f"{cue_id}.json")
    provenance_abs = _safe_output(root, provenance_path, DEFAULT_PROVENANCE_ROOT, "derivation manifest")
    if output_abs.exists() or provenance_abs.exists():
        raise DeriveError("runtime output or derivation manifest already exists")
    output_abs.parent.mkdir(parents=True, exist_ok=True)
    provenance_abs.parent.mkdir(parents=True, exist_ok=True)

    temp_output = output_abs.with_name(f".{output_abs.name}.derive-{os.getpid()}")
    temp_manifest = provenance_abs.with_name(f".{provenance_abs.name}.derive-{os.getpid()}")
    temp_csv = cue_abs.with_name(f".{cue_abs.name}.derive-{os.getpid()}")
    command = _ffmpeg_command(ffmpeg, source_abs, temp_output, start_offset_s, duration_s)
    try:
        _run_ffmpeg(command)
        if not temp_output.is_file() or temp_output.stat().st_size == 0:
            raise DeriveError("ffmpeg did not produce a non-empty runtime clip")
        output_hash = sha256_file(temp_output)
        manifest = {
            "schema": 1,
            "cue_id": cue_id,
            "alignment_locator": {
                "source_ref": row[idx["source_ref"]],
                "source_file": row[idx["source_file"]],
                "cue_alignment": row[idx["alignment_confidence"]],
            },
            "runtime_audio_source": {
                "source_ref": source_ref,
                "source_file": source_file,
                "sha256": source_hash,
                "source_url": mapped["master_url"],
                "published_met_window": mapped.get("master_met_window", ""),
            },
            "derivation": {
                "start_offset_s": start_offset_s,
                "duration_s": duration_s,
                "alignment": alignment,
                "anchor_note": anchor_note.strip(),
                "time_stretch": False,
                "ffmpeg": command[:-1] + [str(destination)],
            },
            "output": {
                "asset_path": "res://" + destination.as_posix(),
                "sha256": output_hash,
            },
            "created_utc": datetime.now(timezone.utc).replace(microsecond=0).isoformat().replace("+00:00", "Z"),
        }
        temp_manifest.write_text(json.dumps(manifest, indent=2, sort_keys=True) + "\n", encoding="utf-8")

        row[idx["audio_source_ref"]] = source_ref
        row[idx["audio_source_file"]] = source_file
        row[idx["derivation_manifest"]] = provenance_path.as_posix()
        row[idx["asset_path"]] = "res://" + destination.as_posix()
        out = io.StringIO()
        csv.writer(out, lineterminator="\n").writerow(row)
        new_lines = list(lines)
        new_lines[line_index] = out.getvalue()
        temp_csv.write_text("".join(new_lines), encoding="utf-8", newline="\n")

        temp_output.replace(output_abs)
        temp_manifest.replace(provenance_abs)
        temp_csv.replace(cue_abs)
    finally:
        temp_output.unlink(missing_ok=True)
        temp_manifest.unlink(missing_ok=True)
        temp_csv.unlink(missing_ok=True)
    return output_abs, provenance_abs


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("cue_id")
    parser.add_argument("source_path", type=Path)
    parser.add_argument("--start-offset-s", type=float, required=True)
    parser.add_argument("--anchor-note", required=True)
    parser.add_argument("--alignment", choices=sorted(ALIGNMENTS), required=True)
    parser.add_argument("--root", type=Path, default=Path("."))
    parser.add_argument("--destination", type=Path)
    parser.add_argument("--provenance", type=Path)
    parser.add_argument("--cues", type=Path, default=DEFAULT_CUES)
    parser.add_argument("--acquisition-map", type=Path, default=DEFAULT_ACQUISITION_MAP)
    parser.add_argument("--ffmpeg", default="ffmpeg")
    parser.add_argument("--dry-run", action="store_true")
    return parser


def main(argv: list[str] | None = None) -> int:
    args = build_parser().parse_args(argv)
    if args.dry_run:
        try:
            mapped = _mapped_master(args.root / args.acquisition_map, args.cue_id)
            _, source_ref, source_file = _repo_relative_source(args.root, args.source_path)
            if mapped["master_ref"] != source_ref or mapped["master_file"] != source_file:
                raise DeriveError("source master does not match the acquisition map")
            print(f"cue: {args.cue_id}")
            print(f"master: {source_ref}/{source_file}")
            print(f"published master MET window: {mapped.get('master_met_window', '')}")
            print(f"explicit start offset: {args.start_offset_s:.6f} s")
            print(f"alignment: {args.alignment}")
            print(f"anchor: {args.anchor_note.strip()}")
            return 0
        except DeriveError as exc:
            print(f"derive_capcom_clip: {exc}", file=sys.stderr)
            return 2
    try:
        output, provenance = derive_capcom_clip(
            args.root,
            cue_id=args.cue_id,
            source_path=args.source_path,
            start_offset_s=args.start_offset_s,
            anchor_note=args.anchor_note,
            alignment=args.alignment,
            destination=args.destination,
            provenance_path=args.provenance,
            cues_path=args.cues,
            acquisition_map=args.acquisition_map,
            ffmpeg=args.ffmpeg,
        )
    except (DeriveError, OSError, ValueError) as exc:
        print(f"derive_capcom_clip: {exc}", file=sys.stderr)
        return 2
    print(f"derived {args.cue_id} -> {output}")
    print(f"provenance -> {provenance}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
