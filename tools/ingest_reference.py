#!/usr/bin/env python3
"""Ingest a downloaded reference asset into the citable reference library.

The tool never downloads a source itself. It takes the exact file a reviewer
has already retrieved, verifies that its source ID is listed in
``docs/REFERENCE_SOURCES.md``, copies it into ``reference/<ID>/``, computes
content hashes, and records retrieval/provenance metadata in ``SOURCE.txt``.

Example (NASA Gemini IV image):

    python3 tools/ingest_reference.py ~/Downloads/S65-29642.jpg \
      --source-id NASA-IMG --asset-id S65-29642 \
      --url https://images-assets.nasa.gov/... \
      --licence "NASA public domain"
"""

from __future__ import annotations

import argparse
import hashlib
import mimetypes
import os
import re
import shutil
import sys
from dataclasses import dataclass
from datetime import datetime, timezone
from pathlib import Path
from urllib.parse import urlparse


SOURCE_ID_RE = re.compile(r"^[A-Za-z0-9][A-Za-z0-9._-]*$")
ASSET_ID_RE = re.compile(r"^[A-Za-z0-9][A-Za-z0-9._-]*$")
SOURCE_FORMAT = "gemini-capsule-reference-source-v1"
DEFAULT_REFERENCE_ROOT = Path("reference")
DEFAULT_SOURCES_DOC = Path("docs/REFERENCE_SOURCES.md")
STAGING_DIRNAME = "incoming"


class IngestError(ValueError):
    """A provenance or destination invariant was not satisfied."""


@dataclass(frozen=True)
class IngestResult:
    destination: Path
    manifest: Path
    sha256: str
    sha512: str
    byte_count: int


def utc_now_text() -> str:
    return datetime.now(timezone.utc).isoformat(timespec="seconds").replace("+00:00", "Z")


def _validate_token(value: str, pattern: re.Pattern[str], label: str) -> str:
    if not pattern.fullmatch(value):
        raise IngestError(
            f"{label} must contain only letters, numbers, '.', '_' or '-' and may not contain a path: {value!r}"
        )
    return value


def validate_source_url(url: str) -> str:
    parsed = urlparse(url)
    if parsed.scheme not in {"http", "https"} or not parsed.netloc:
        raise IngestError(f"source URL must be an http(s) URL: {url!r}")
    return url


def listed_source_ids(sources_doc: Path) -> set[str]:
    if not sources_doc.is_file():
        raise IngestError(f"reference source registry not found: {sources_doc}")
    ids: set[str] = set()
    row_re = re.compile(r"^\|\s*([A-Za-z0-9][A-Za-z0-9._-]*)\s*\|")
    for line in sources_doc.read_text(encoding="utf-8").splitlines():
        match = row_re.match(line)
        if match:
            ids.add(match.group(1))
    return ids


def hash_file(path: Path) -> tuple[str, str, int]:
    sha256 = hashlib.sha256()
    sha512 = hashlib.sha512()
    size = 0
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            size += len(chunk)
            sha256.update(chunk)
            sha512.update(chunk)
    return sha256.hexdigest(), sha512.hexdigest(), size


def _manifest_header(source_id: str) -> str:
    return (
        "# Reference source manifest\n"
        f"Format: {SOURCE_FORMAT}\n"
        f"Source ID: {source_id}\n"
        "\n"
        "# Each [asset ...] block records the exact bytes that were reviewed.\n"
        "# Do not edit checksum values by hand; re-ingest the downloaded asset.\n"
        "\n"
    )


def _asset_block(
    *,
    asset_id: str,
    source_url: str,
    retrieved_utc: str,
    licence: str,
    original_filename: str,
    stored_filename: str,
    content_type: str,
    byte_count: int,
    sha256: str,
    sha512: str,
    notes: str,
) -> str:
    fields = [
        f"[asset {asset_id}]",
        f"Asset ID: {asset_id}",
        f"Source URL: {source_url}",
        f"Retrieved UTC: {retrieved_utc}",
        f"Licence: {licence}",
        f"Original filename: {original_filename}",
        f"Stored filename: {stored_filename}",
        f"Content type: {content_type}",
        f"Bytes: {byte_count}",
        f"SHA-256: {sha256}",
        f"SHA-512: {sha512}",
    ]
    if notes:
        # Keep SOURCE.txt line-oriented and reviewable. Newlines in notes would
        # make subsequent machine checks ambiguous.
        fields.append(f"Notes: {' '.join(notes.splitlines())}")
    return "\n".join(fields) + "\n\n"


def _manifest_for_append(manifest: Path, source_id: str, asset_id: str) -> str:
    if not manifest.exists():
        return _manifest_header(source_id)
    current = manifest.read_text(encoding="utf-8")
    expected = f"Source ID: {source_id}"
    if expected not in current:
        raise IngestError(f"{manifest} does not belong to source ID {source_id}")
    if f"[asset {asset_id}]" in current:
        raise IngestError(
            f"asset {asset_id!r} is already recorded in {manifest}; do not silently replace reviewed bytes"
        )
    if not current.endswith("\n"):
        current += "\n"
    return current


def ingest_reference(
    input_path: Path,
    *,
    source_id: str,
    asset_id: str,
    source_url: str,
    licence: str,
    retrieved_utc: str | None = None,
    notes: str = "",
    reference_root: Path = DEFAULT_REFERENCE_ROOT,
    sources_doc: Path = DEFAULT_SOURCES_DOC,
    stored_name: str | None = None,
) -> IngestResult:
    """Copy *input_path* into a source directory and append provenance.

    Existing asset records/files are never overwritten. A changed upstream
    image is evidence that deserves an explicit new asset ID, not an in-place
    mutation of the old checksum record.
    """

    input_path = Path(input_path)
    reference_root = Path(reference_root)
    sources_doc = Path(sources_doc)
    if not input_path.is_file():
        raise IngestError(f"downloaded reference file not found: {input_path}")

    source_id = _validate_token(source_id, SOURCE_ID_RE, "source ID")
    asset_id = _validate_token(asset_id, ASSET_ID_RE, "asset ID")
    source_url = validate_source_url(source_url)
    if source_id not in listed_source_ids(sources_doc):
        raise IngestError(
            f"source ID {source_id!r} is not listed in {sources_doc}; add the source registry row before ingestion"
        )
    if not licence.strip():
        raise IngestError("licence must be recorded explicitly")

    suffix = input_path.suffix.lower()
    if stored_name is None:
        stored_name = asset_id + suffix
    if Path(stored_name).name != stored_name or stored_name in {"", ".", ".."}:
        raise IngestError(f"stored name must be one filename, not a path: {stored_name!r}")
    if stored_name == "SOURCE.txt":
        raise IngestError("stored asset may not be named SOURCE.txt")

    source_dir = reference_root / source_id
    # A source ID can never alias the staging workspace, even if the registry
    # is accidentally edited to add such a row.
    if source_dir.name == STAGING_DIRNAME:
        raise IngestError("reference/incoming is staging, not a materialized source ID")

    destination = source_dir / stored_name
    manifest = source_dir / "SOURCE.txt"
    if destination.exists():
        raise IngestError(f"destination already exists: {destination}")

    sha256, sha512, byte_count = hash_file(input_path)
    retrieved_utc = retrieved_utc or utc_now_text()
    content_type = mimetypes.guess_type(stored_name)[0] or "application/octet-stream"
    manifest_text = _manifest_for_append(manifest, source_id, asset_id)
    manifest_text += _asset_block(
        asset_id=asset_id,
        source_url=source_url,
        retrieved_utc=retrieved_utc,
        licence=licence.strip(),
        original_filename=input_path.name,
        stored_filename=stored_name,
        content_type=content_type,
        byte_count=byte_count,
        sha256=sha256,
        sha512=sha512,
        notes=notes.strip(),
    )

    source_dir.mkdir(parents=True, exist_ok=True)
    temp_asset = source_dir / f".{stored_name}.ingest-{os.getpid()}"
    temp_manifest = source_dir / f".SOURCE.txt.ingest-{os.getpid()}"
    try:
        shutil.copyfile(input_path, temp_asset)
        temp_manifest.write_text(manifest_text, encoding="utf-8", newline="\n")
        # Confirm the copied bytes are the bytes we just recorded before
        # making either file visible under its final name.
        copied256, copied512, copied_size = hash_file(temp_asset)
        if (copied256, copied512, copied_size) != (sha256, sha512, byte_count):
            raise IngestError("copied bytes failed checksum verification")
        temp_asset.replace(destination)
        temp_manifest.replace(manifest)
    finally:
        temp_asset.unlink(missing_ok=True)
        temp_manifest.unlink(missing_ok=True)

    return IngestResult(destination, manifest, sha256, sha512, byte_count)


def directories_missing_source_txt(reference_root: Path) -> list[Path]:
    """Return materialized reference directories missing ``SOURCE.txt``.

    ``reference/incoming`` is explicitly a staging workspace: files there are
    acquisition leads/transcriptions and are not promoted as acquired source
    evidence. Everything else below ``reference/`` that is a directory must
    carry provenance locally.
    """

    reference_root = Path(reference_root)
    if not reference_root.is_dir():
        raise IngestError(f"reference root not found: {reference_root}")
    missing: list[Path] = []
    staging = reference_root / STAGING_DIRNAME
    for directory in sorted(p for p in reference_root.rglob("*") if p.is_dir()):
        try:
            directory.relative_to(staging)
        except ValueError:
            pass
        else:
            continue
        if directory == staging:
            continue
        if not (directory / "SOURCE.txt").is_file():
            missing.append(directory)
    return missing


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("input", type=Path, help="already-downloaded source file")
    parser.add_argument("--source-id", required=True, help="ID listed in docs/REFERENCE_SOURCES.md")
    parser.add_argument("--asset-id", required=True, help="stable per-file identifier, e.g. S65-29642")
    parser.add_argument("--url", required=True, help="exact retrieval/source URL")
    parser.add_argument("--licence", required=True, help="licence/public-domain status reviewed for this asset")
    parser.add_argument("--retrieved", dest="retrieved_utc", help="retrieval timestamp; defaults to current UTC")
    parser.add_argument("--notes", default="", help="optional provenance/review note")
    parser.add_argument("--stored-name", help="override destination filename (no directories)")
    parser.add_argument("--reference-root", type=Path, default=DEFAULT_REFERENCE_ROOT)
    parser.add_argument("--sources-doc", type=Path, default=DEFAULT_SOURCES_DOC)
    return parser


def main(argv: list[str] | None = None) -> int:
    args = build_parser().parse_args(argv)
    try:
        result = ingest_reference(
            args.input,
            source_id=args.source_id,
            asset_id=args.asset_id,
            source_url=args.url,
            licence=args.licence,
            retrieved_utc=args.retrieved_utc,
            notes=args.notes,
            reference_root=args.reference_root,
            sources_doc=args.sources_doc,
            stored_name=args.stored_name,
        )
    except IngestError as exc:
        print(f"ingest_reference: {exc}", file=sys.stderr)
        return 2
    print(f"stored: {result.destination}")
    print(f"manifest: {result.manifest}")
    print(f"sha256: {result.sha256}")
    print(f"sha512: {result.sha512}")
    print(f"bytes: {result.byte_count}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
