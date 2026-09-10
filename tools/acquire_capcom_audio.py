#!/usr/bin/env python3
"""Acquire Gemini IV historical audio into staging, then optionally ingest it.

The acquisition map separates two evidence roles:
- curated: small Carnarvon/Honeysuckle pass files with exact published GET;
- nasa-master: lossless NASA/JSC vault reels from Internet Archive where a
  containing MET window is explicitly mapped.

Downloads land in reference/incoming/audio first. Curated files may be
inspected there without asserting redistribution rights. Promotion into the
citable reference library requires an explicit licence string. NASA/JSC master
rows use the Public Domain Mark recorded by the Internet Archive Gemini4 item.
"""
from __future__ import annotations

import argparse
import csv
import shutil
import sys
import urllib.error
import urllib.parse
import urllib.request
from dataclasses import dataclass
from pathlib import Path

from ingest_reference import IngestError, ingest_reference

DEFAULT_MAP = Path("reference/gemini4_audio_acquisition.csv")
DEFAULT_INCOMING = Path("reference/incoming/audio")
DEFAULT_REFERENCE_ROOT = Path("reference")
DEFAULT_SOURCES_DOC = Path("docs/REFERENCE_SOURCES.md")
NASA_MASTER_LICENCE = (
    "Public Domain Mark 1.0; Internet Archive item Gemini4 attributed to NASA"
)
USER_AGENT = "gemini-capsule-reference-acquisition/1.0"


class AcquireError(ValueError):
    pass


@dataclass(frozen=True)
class SourceSpec:
    cue_id: str
    role: str
    source_ref: str
    filename: str
    url: str
    licence: str | None
    time_window: str = ""


@dataclass(frozen=True)
class AcquireResult:
    staged_path: Path
    source: SourceSpec
    ingested_path: Path | None = None


def load_acquisition_map(path: Path = DEFAULT_MAP) -> dict[str, dict[str, str]]:
    path = Path(path)
    if not path.is_file():
        raise AcquireError(f"acquisition map not found: {path}")
    rows: dict[str, dict[str, str]] = {}
    with path.open(newline="", encoding="utf-8") as stream:
        filtered = (line for line in stream if not line.lstrip().startswith("#"))
        reader = csv.DictReader(filtered)
        if reader.fieldnames is None or "cue_id" not in reader.fieldnames:
            raise AcquireError(f"bad acquisition-map header: {path}")
        for raw in reader:
            row = {key: (value or "").strip() for key, value in raw.items()}
            cue_id = row.get("cue_id", "")
            if not cue_id:
                continue
            if cue_id in rows:
                raise AcquireError(f"duplicate cue in acquisition map: {cue_id}")
            rows[cue_id] = row
    return rows


def _safe_filename(value: str) -> str:
    if not value or Path(value).name != value or value in {".", ".."}:
        raise AcquireError(f"unsafe source filename: {value!r}")
    return value


def _https_url(value: str) -> str:
    parsed = urllib.parse.urlparse(value)
    if parsed.scheme != "https" or not parsed.netloc:
        raise AcquireError(f"source URL must be https: {value!r}")
    return value


def source_spec(row: dict[str, str], role: str, *, curated_licence: str | None = None) -> SourceSpec:
    cue_id = row.get("cue_id", "")
    if role == "curated":
        source_ref = row.get("source_ref", "")
        filename = _safe_filename(row.get("source_file", ""))
        url = _https_url(row.get("source_url", ""))
        licence = curated_licence.strip() if curated_licence and curated_licence.strip() else None
        return SourceSpec(cue_id, role, source_ref, filename, url, licence)
    if role == "nasa-master":
        source_ref = row.get("master_ref", "")
        filename = row.get("master_file", "")
        url = row.get("master_url", "")
        if not source_ref or not filename or not url:
            raise AcquireError(f"{cue_id} has no mapped NASA/JSC archival master")
        return SourceSpec(
            cue_id,
            role,
            source_ref,
            _safe_filename(filename),
            _https_url(url),
            NASA_MASTER_LICENCE,
            row.get("master_met_window", ""),
        )
    raise AcquireError(f"unknown source role: {role!r}")


def _asset_id(spec: SourceSpec) -> str:
    if spec.role == "nasa-master":
        return "GT4-JSC-" + Path(spec.filename).stem.upper()
    return spec.cue_id


def download_file(url: str, destination: Path) -> Path:
    destination = Path(destination)
    if destination.exists():
        raise AcquireError(f"staged download already exists: {destination}")
    destination.parent.mkdir(parents=True, exist_ok=True)
    temp = destination.with_name(f".{destination.name}.download")
    request = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
    try:
        with urllib.request.urlopen(request, timeout=120) as response, temp.open("wb") as out:
            content_type = response.headers.get_content_type()
            if content_type not in {"audio/mpeg", "audio/flac", "audio/x-flac", "application/octet-stream"}:
                raise AcquireError(f"unexpected Content-Type {content_type!r} for {url}")
            shutil.copyfileobj(response, out, length=1024 * 1024)
        if temp.stat().st_size == 0:
            raise AcquireError(f"downloaded zero bytes from {url}")
        temp.replace(destination)
    except (urllib.error.URLError, OSError) as exc:
        temp.unlink(missing_ok=True)
        raise AcquireError(f"download failed for {url}: {exc}") from exc
    except Exception:
        temp.unlink(missing_ok=True)
        raise
    return destination


def plan_acquisition(
    cue_id: str,
    *,
    role: str = "curated",
    acquisition_map: Path = DEFAULT_MAP,
    incoming_root: Path = DEFAULT_INCOMING,
    curated_licence: str | None = None,
) -> tuple[SourceSpec, Path]:
    rows = load_acquisition_map(acquisition_map)
    if cue_id not in rows:
        raise AcquireError(f"unknown scheduled cue: {cue_id}")
    spec = source_spec(rows[cue_id], role, curated_licence=curated_licence)
    staged = Path(incoming_root) / spec.source_ref / spec.filename
    return spec, staged


def acquire(
    cue_id: str,
    *,
    role: str = "curated",
    acquisition_map: Path = DEFAULT_MAP,
    incoming_root: Path = DEFAULT_INCOMING,
    reference_root: Path = DEFAULT_REFERENCE_ROOT,
    sources_doc: Path = DEFAULT_SOURCES_DOC,
    curated_licence: str | None = None,
    ingest: bool = False,
) -> AcquireResult:
    spec, staged = plan_acquisition(
        cue_id,
        role=role,
        acquisition_map=acquisition_map,
        incoming_root=incoming_root,
        curated_licence=curated_licence,
    )
    if ingest and not spec.licence:
        raise AcquireError(
            f"{cue_id}: curated source rights are not declared; provide --licence before ingestion"
        )
    download_file(spec.url, staged)
    if not ingest:
        return AcquireResult(staged, spec)
    notes = f"Gemini IV audio acquisition role={spec.role}; cue={cue_id}"
    if spec.time_window:
        notes += f"; published master MET window={spec.time_window}"
    try:
        result = ingest_reference(
            staged,
            source_id=spec.source_ref,
            asset_id=_asset_id(spec),
            source_url=spec.url,
            licence=spec.licence or "",
            notes=notes,
            reference_root=Path(reference_root),
            sources_doc=Path(sources_doc),
            stored_name=spec.filename,
        )
    except IngestError as exc:
        raise AcquireError(str(exc)) from exc
    return AcquireResult(staged, spec, result.destination)


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--cue", required=True, help="scheduled cue id, e.g. GT4_CRO_28")
    parser.add_argument("--source", choices=["curated", "nasa-master"], default="curated")
    parser.add_argument("--licence", help="required to ingest a curated pass; never guessed")
    parser.add_argument("--ingest", action="store_true", help="promote the downloaded bytes into reference/<ID>/")
    parser.add_argument("--dry-run", action="store_true", help="print the exact acquisition plan without downloading")
    parser.add_argument("--map", dest="acquisition_map", type=Path, default=DEFAULT_MAP)
    parser.add_argument("--incoming-root", type=Path, default=DEFAULT_INCOMING)
    parser.add_argument("--reference-root", type=Path, default=DEFAULT_REFERENCE_ROOT)
    parser.add_argument("--sources-doc", type=Path, default=DEFAULT_SOURCES_DOC)
    return parser


def main(argv: list[str] | None = None) -> int:
    args = build_parser().parse_args(argv)
    try:
        spec, staged = plan_acquisition(
            args.cue,
            role=args.source,
            acquisition_map=args.acquisition_map,
            incoming_root=args.incoming_root,
            curated_licence=args.licence,
        )
        print(f"cue: {spec.cue_id}")
        print(f"role: {spec.role}")
        print(f"source: {spec.source_ref}")
        print(f"url: {spec.url}")
        print(f"staging: {staged}")
        if spec.time_window:
            print(f"master MET window: {spec.time_window}")
        if args.dry_run:
            return 0
        result = acquire(
            args.cue,
            role=args.source,
            acquisition_map=args.acquisition_map,
            incoming_root=args.incoming_root,
            reference_root=args.reference_root,
            sources_doc=args.sources_doc,
            curated_licence=args.licence,
            ingest=args.ingest,
        )
    except AcquireError as exc:
        print(f"acquire_capcom_audio: {exc}", file=sys.stderr)
        return 2
    print(f"downloaded: {result.staged_path}")
    if result.ingested_path:
        print(f"ingested: {result.ingested_path}")
    else:
        print("status: STAGING_ONLY (not citable/runtime-ready)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
