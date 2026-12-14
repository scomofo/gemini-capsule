#!/usr/bin/env python3
"""Validate the M5A art/audio production contract without requiring final assets.

The manifest deliberately allows blocked/planned rows. File existence becomes a
hard gate only when a row is promoted to an authoring/runtime/release state.
This prevents placeholders from becoming "done" merely because a path exists.
"""
from __future__ import annotations

import argparse
import csv
import hashlib
import json
import math
import re
import struct
import sys
import wave
from collections import Counter
from pathlib import Path

DEFAULT_MANIFEST = Path("assets/data/art/m5a_asset_manifest.json")
VALID_STATES = {"blocked_source", "ready_for_authoring", "authoring", "runtime_ready", "release_ready"}
STATE_RANK = {"blocked_source": 0, "ready_for_authoring": 1, "authoring": 2, "runtime_ready": 3, "release_ready": 4}
AUDIO_STATES = VALID_STATES | {"synthetic_allowed"}
GEOMETRY_KINDS = {"blender_geometry", "godot_geometry"}
VALID_KINDS = {"pbr_set", "transmissive_material", "soft_goods", "sampled_audio_library",
               "capcom_collection"} | GEOMETRY_KINDS
PBR_MAPS = {"base_color", "roughness", "normal"}
CAPCOM_PROVENANCE_COLUMNS = {
    "source_ref",
    "source_file",
    "audio_source_ref",
    "audio_source_file",
    "derivation_manifest",
    "asset_path",
}


class AssetValidationError(ValueError):
    pass


def _lfs_oid(path: Path) -> str | None:
    """Read the payload SHA-256 from a standard Git LFS v1 pointer."""
    with path.open("rb") as stream:
        head = stream.read(1024)
    if not head.startswith(b"version https://git-lfs.github.com/spec/"):
        return None
    match = re.fullmatch(
        rb"version https://git-lfs\.github\.com/spec/v1\r?\n"
        rb"oid sha256:([0-9a-f]{64})\r?\nsize (?:0|[1-9][0-9]*)(?:\r?\n)?",
        head,
    )
    if not match or len(head) == 1024:
        raise AssetValidationError(f"invalid Git LFS pointer: {path}")
    return match[1].decode("ascii")


def _repo_path(root: Path, value: str) -> Path:
    if not value:
        return root
    raw = value[6:] if value.startswith("res://") else value
    path = Path(raw)
    if path.is_absolute() or ".." in path.parts:
        raise AssetValidationError(f"asset path must be repo-relative: {value!r}")
    return root / path


def _load_json(path: Path) -> dict:
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
    except FileNotFoundError as exc:
        raise AssetValidationError(f"missing JSON file: {path}") from exc
    except json.JSONDecodeError as exc:
        raise AssetValidationError(f"invalid JSON {path}: {exc}") from exc
    if not isinstance(data, dict):
        raise AssetValidationError(f"JSON root must be an object: {path}")
    return data


def _registered_source_ids(root: Path) -> set[str]:
    path = root / "docs/REFERENCE_SOURCES.md"
    if not path.is_file():
        raise AssetValidationError(f"missing source registry: {path}")
    ids: set[str] = set()
    for line in path.read_text(encoding="utf-8").splitlines():
        if not line.startswith("|"):
            continue
        cells = [cell.strip() for cell in line.strip().strip("|").split("|")]
        if cells and cells[0] not in {"ID", "---"} and cells[0]:
            ids.add(cells[0])
    return ids


def _check_sources(root: Path, asset: dict, registered: set[str], errors: list[str]) -> None:
    aid = asset["id"]
    source_ids = asset.get("source_ids", [])
    if not isinstance(source_ids, list):
        errors.append(f"{aid}: source_ids must be an array")
        return
    for source_id in source_ids:
        if source_id not in registered:
            errors.append(f"{aid}: source ID {source_id!r} is not in docs/REFERENCE_SOURCES.md")
    if STATE_RANK.get(asset["state"], 0) >= STATE_RANK["ready_for_authoring"]:
        for source_id in source_ids:
            if not (root / "reference" / source_id / "SOURCE.txt").is_file():
                errors.append(f"{aid}: state={asset['state']} requires materialized reference/{source_id}/SOURCE.txt")


def _require_file(root: Path, aid: str, label: str, value: str, errors: list[str]) -> Path | None:
    try:
        path = _repo_path(root, value)
    except AssetValidationError as exc:
        errors.append(f"{aid}: {exc}")
        return None
    if not value or not path.is_file():
        errors.append(f"{aid}: {label} missing: {value!r}")
        return None
    return path


def _png_size(path: Path) -> tuple[int, int] | None:
    if _lfs_oid(path) is not None:
        return None  # An LFS pointer records byte length, never image dimensions.
    with path.open("rb") as stream:
        header = stream.read(24)
    if len(header) < 24 or header[:8] != b"\x89PNG\r\n\x1a\n" or header[12:16] != b"IHDR":
        raise AssetValidationError(f"not a PNG: {path}")
    width, height = struct.unpack(">II", header[16:24])
    if width <= 0 or height <= 0:
        raise AssetValidationError(f"invalid PNG dimensions: {path}")
    return width, height


def _validate_pbr(root: Path, asset: dict, errors: list[str], deferred: list[str] | None = None) -> None:
    aid, state = asset["id"], asset["state"]
    master, runtime = asset.get("master_maps", {}), asset.get("runtime_maps", {})
    if set(master) != PBR_MAPS:
        errors.append(f"{aid}: master_maps must be exactly {sorted(PBR_MAPS)}")
    if set(runtime) != PBR_MAPS:
        errors.append(f"{aid}: runtime_maps must be exactly {sorted(PBR_MAPS)}")
    for mapping_name, mapping in (("master_maps", master), ("runtime_maps", runtime)):
        if isinstance(mapping, dict):
            for key, value in mapping.items():
                try:
                    _repo_path(root, str(value))
                except AssetValidationError as exc:
                    errors.append(f"{aid}: {mapping_name}.{key}: {exc}")
    if STATE_RANK[state] < STATE_RANK["runtime_ready"]:
        return
    measurement = _require_file(root, aid, "measurement_record", asset.get("measurement_record", ""), errors)
    _require_file(root, aid, "provenance_path", asset.get("provenance_path", ""), errors)
    if measurement:
        try:
            record = _load_json(measurement)
            if record.get("asset_id") != aid:
                errors.append(f"{aid}: measurement_record asset_id must match")
            if not record.get("method"):
                errors.append(f"{aid}: measurement_record requires method")
            if not record.get("samples"):
                errors.append(f"{aid}: measurement_record requires non-empty samples")
        except AssetValidationError as exc:
            errors.append(f"{aid}: {exc}")
    sizes: set[tuple[int, int]] = set()
    for group_name, mapping in (("master", master), ("runtime", runtime)):
        for key in PBR_MAPS:
            path = _require_file(root, aid, f"{group_name}.{key}", str(mapping.get(key, "")), errors)
            if path and path.suffix.lower() == ".png":
                try:
                    size = _png_size(path)
                    if size is not None:
                        sizes.add(size)
                    elif deferred is not None:
                        deferred.append(f"PNG dimensions: {path.relative_to(root)}")
                except AssetValidationError as exc:
                    errors.append(f"{aid}: {exc}")
    if len(sizes) > 1:
        errors.append(f"{aid}: all delivered PBR maps must share one pixel size, got {sorted(sizes)}")


TRANSMISSIVE_FIELDS = ("ior", "transmission", "roughness", "metallic", "base_color_linear")


def _validate_transmissive(root: Path, asset: dict, errors: list[str]) -> None:
    aid, state = asset["id"], asset["state"]
    for banned in ("master_maps", "runtime_maps"):
        if banned in asset:
            errors.append(f"{aid}: transmissive_material must not carry {banned}; it is not a map set")
    shader = str(asset.get("shader_path", ""))
    if not shader:
        errors.append(f"{aid}: transmissive_material requires shader_path")
    else:
        try:
            _repo_path(root, shader)
        except AssetValidationError as exc:
            errors.append(f"{aid}: shader_path: {exc}")
    if STATE_RANK[state] < STATE_RANK["runtime_ready"]:
        return
    _require_file(root, aid, "shader_path", shader, errors)
    _require_file(root, aid, "provenance_path", asset.get("provenance_path", ""), errors)
    measurement = _require_file(root, aid, "measurement_record", asset.get("measurement_record", ""), errors)
    if not measurement:
        return
    try:
        record = _load_json(measurement)
    except AssetValidationError as exc:
        errors.append(f"{aid}: {exc}")
        return
    if record.get("asset_id") != aid:
        errors.append(f"{aid}: measurement_record asset_id must match")
    if not record.get("method"):
        errors.append(f"{aid}: measurement_record requires method")
    if not record.get("samples"):
        errors.append(f"{aid}: measurement_record requires non-empty samples")
    for field in TRANSMISSIVE_FIELDS:
        if field not in record:
            errors.append(
                f"{aid}: measurement_record must declare {field!r}; runtime_ready for a "
                f"transmissive material means the optical values are recorded, not that "
                f"maps exist"
            )
            continue
        value = record[field]
        if isinstance(value, dict):
            value = value.get("value")
        if field == "base_color_linear":
            if not (isinstance(value, list) and len(value) == 3 and all(isinstance(c, (int, float)) for c in value)):
                errors.append(f"{aid}: base_color_linear must be three linear channels")
            continue
        if not isinstance(value, (int, float)):
            errors.append(f"{aid}: {field} must be numeric, got {value!r}")
            continue
        if field == "ior" and not 1.0 < float(value) <= 3.0:
            errors.append(f"{aid}: ior {value} is outside the dielectric range 1.0 < n <= 3.0")
        if field in ("transmission", "roughness", "metallic") and not 0.0 <= float(value) <= 1.0:
            errors.append(f"{aid}: {field} {value} is outside 0..1")


def _validate_glb(path: Path) -> None:
    with path.open("rb") as stream:
        head = stream.read(12)
    if len(head) != 12:
        raise AssetValidationError(f"GLB too short: {path}")
    magic, version, length = struct.unpack("<4sII", head)
    if magic != b"glTF" or version != 2:
        raise AssetValidationError(f"not glTF 2.0 GLB: {path}")
    if length != path.stat().st_size:
        raise AssetValidationError(f"GLB length header disagrees with file size: {path}")


def _validate_geometry(root: Path, asset: dict, errors: list[str], deferred: list[str] | None = None) -> None:
    aid, state = asset["id"], asset["state"]
    authoring_path = "generator_path" if asset["kind"] == "godot_geometry" else "blend_path"
    if float(asset.get("expected_scale_m", 0.0)) != 1.0:
        errors.append(f"{aid}: expected_scale_m must be 1.0")
    markers = asset.get("required_datum_markers", [])
    if not isinstance(markers, list) or not markers or any(not str(m).startswith("DATUM_") for m in markers):
        errors.append(f"{aid}: required_datum_markers must contain DATUM_* names")
    for label in (authoring_path, "glb_path", "provenance_path"):
        try:
            _repo_path(root, str(asset.get(label, "")))
        except AssetValidationError as exc:
            errors.append(f"{aid}: {label}: {exc}")
    if STATE_RANK[state] >= STATE_RANK["authoring"]:
        _require_file(root, aid, authoring_path, asset.get(authoring_path, ""), errors)
        _require_file(root, aid, "provenance_path", asset.get("provenance_path", ""), errors)
    if STATE_RANK[state] >= STATE_RANK["runtime_ready"]:
        glb = _require_file(root, aid, "glb_path", asset.get("glb_path", ""), errors)
        if glb:
            try:
                if _lfs_oid(glb) is None:
                    _validate_glb(glb)
                elif deferred is not None:
                    deferred.append(f"GLB header: {glb.relative_to(root)}")
            except AssetValidationError as exc:
                errors.append(f"{aid}: {exc}")


def _validate_soft_goods(root: Path, asset: dict, by_id: dict[str, dict], errors: list[str]) -> None:
    aid, state = asset["id"], asset["state"]
    owner = asset.get("owner_geometry_id", "")
    if owner not in by_id or by_id[owner].get("kind") not in GEOMETRY_KINDS:
        errors.append(f"{aid}: owner_geometry_id must name a blender_geometry or godot_geometry asset")
    deps = asset.get("material_dependencies", [])
    if not deps:
        errors.append(f"{aid}: material_dependencies must not be empty")
    for dep in deps:
        if dep not in by_id or by_id[dep].get("kind") != "pbr_set":
            errors.append(f"{aid}: material dependency {dep!r} is not a pbr_set")
    if STATE_RANK[state] >= STATE_RANK["runtime_ready"]:
        if owner in by_id and STATE_RANK[by_id[owner]["state"]] < STATE_RANK["runtime_ready"]:
            errors.append(f"{aid}: runtime_ready requires owner geometry {owner} to be runtime_ready")
        for dep in deps:
            if dep in by_id and STATE_RANK[by_id[dep]["state"]] < STATE_RANK["runtime_ready"]:
                errors.append(f"{aid}: runtime_ready requires material {dep} to be runtime_ready")
        _require_file(root, aid, "provenance_path", asset.get("provenance_path", ""), errors)


def _validate_audio_recipe(root: Path, key: str, row: dict, errors: list[str]) -> None:
    aid = f"audio {key}: fallback_recipe"
    recipe = row.get("fallback_recipe")
    if not isinstance(recipe, dict):
        errors.append(f"{aid} must be an object")
        return
    for field, expected in (("origin", "procedural_estimate"), ("status", "user_authorized_estimate")):
        if recipe.get(field) != expected:
            errors.append(f"{aid}.{field} must be {expected!r}")
    _require_file(root, aid, "provenance_path", str(recipe.get("provenance_path", "")), errors)

    def number(values: dict, field: str, minimum: float, maximum: float, label: str = aid) -> None:
        value = values.get(field)
        if (type(value) not in (int, float) or not math.isfinite(value)
                or not minimum <= value <= maximum):
            errors.append(f"{label}.{field} must be a finite number in {minimum}..{maximum}")

    continuous = key in {"rumble", "fan", "breath"}
    expected_generator = "continuous_tone_noise" if continuous else "decaying_tone_noise"
    if recipe.get("generator") != expected_generator:
        errors.append(f"{aid}.generator must be {expected_generator!r}")
    if not continuous:
        for field, minimum, maximum in (("duration_s", 0.001, 10.0), ("frequency_hz", 0.0, 11025.0),
                                        ("noise_mix", 0.0, 1.0), ("decay_time_fraction", 0.001, 10.0)):
            number(recipe, field, minimum, maximum)
        return
    harmonics = recipe.get("harmonics")
    if not isinstance(harmonics, list) or len(harmonics) > 8:
        errors.append(f"{aid}.harmonics must be an array of at most 8 objects")
    else:
        for index, harmonic in enumerate(harmonics):
            label = f"{aid}.harmonics[{index}]"
            if not isinstance(harmonic, dict):
                errors.append(f"{label} must be an object")
                continue
            number(harmonic, "frequency_hz", 0.0, 11025.0, label)
            number(harmonic, "amplitude", 0.0, 1.0, label)
    for field, minimum, maximum in (("noise_amplitude", 0.0, 1.0),
                                    ("modulation_frequency_hz", 0.0, 20.0), ("modulation_depth", 0.0, 1.0)):
        number(recipe, field, minimum, maximum)


def _validate_audio_registry(root: Path, manifest: dict, errors: list[str], deferred: list[str] | None = None) -> dict:
    rel = str(manifest.get("required_audio_registry", ""))
    try:
        registry = _load_json(_repo_path(root, rel))
    except AssetValidationError as exc:
        errors.append(str(exc))
        return {}
    if registry.get("schema") not in (1, 2):
        errors.append(f"{rel}: schema must be 1 or 2")
    rows = registry.get("assets")
    if not isinstance(rows, dict) or not rows:
        errors.append(f"{rel}: assets must be a non-empty object")
        return registry
    required = {"click", "breaker", "rotary", "button", "thump", "retro", "shock", "splash", "quindar", "squelch", "rumble", "fan", "breath"}
    if required - set(rows):
        errors.append(f"{rel}: missing runtime audio keys {sorted(required - set(rows))}")
    if set(rows) - required:
        errors.append(f"{rel}: unknown runtime audio keys {sorted(set(rows) - required)}")
    for key, row in rows.items():
        if not isinstance(row, dict):
            errors.append(f"audio {key}: row must be an object")
            continue
        state = row.get("state")
        if state not in AUDIO_STATES:
            errors.append(f"audio {key}: invalid state {state!r}")
            continue
        if registry.get("schema") == 2:
            _validate_audio_recipe(root, key, row, errors)
        for label in ("master_path", "asset_path", "provenance_path"):
            value = str(row.get(label, ""))
            if value:
                try:
                    _repo_path(root, value)
                except AssetValidationError as exc:
                    errors.append(f"audio {key}: {label}: {exc}")
        if state not in {"runtime_ready", "release_ready"}:
            continue
        master = _require_file(root, f"audio {key}", "master_path", str(row.get("master_path", "")), errors)
        runtime = _require_file(root, f"audio {key}", "asset_path", str(row.get("asset_path", "")), errors)
        _require_file(root, f"audio {key}", "provenance_path", str(row.get("provenance_path", "")), errors)
        req = row.get("master_requirements", {})
        if runtime and not str(row.get("asset_path", "")).startswith("res://assets/audio/"):
            errors.append(f"audio {key}: runtime asset_path must live under res://assets/audio/")
        if master and master.suffix.lower() == ".wav":
            try:
                if _lfs_oid(master) is not None:
                    if deferred is not None:
                        deferred.append(f"WAV format: {master.relative_to(root)}")
                    continue
                with wave.open(str(master), "rb") as wav:
                    wanted_rate = int(req.get("sample_rate_hz", 0))
                    allowed_channels = [int(v) for v in req.get("channels", [])]
                    if wanted_rate and wav.getframerate() != wanted_rate:
                        errors.append(f"audio {key}: WAV sample rate {wav.getframerate()} != {wanted_rate}")
                    if allowed_channels and wav.getnchannels() not in allowed_channels:
                        errors.append(f"audio {key}: WAV channels {wav.getnchannels()} not in {allowed_channels}")
            except (wave.Error, EOFError, AssetValidationError) as exc:
                errors.append(f"audio {key}: invalid WAV master: {exc}")
    return registry


def _payload_sha256(path: Path) -> str:
    oid = _lfs_oid(path)
    if oid is not None:
        return oid
    h = hashlib.sha256()
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()


def _source_manifest_block(root: Path, source_ref: str, stored_filename: str) -> dict[str, str] | None:
    manifest = root / "reference" / source_ref / "SOURCE.txt"
    if not manifest.is_file():
        return None
    blocks: list[dict[str, str]] = []
    current: dict[str, str] = {}
    for line in manifest.read_text(encoding="utf-8").splitlines():
        if line.startswith("[asset ") and line.endswith("]"):
            if current:
                blocks.append(current)
            current = {"block": line}
        elif ": " in line and current:
            key, value = line.split(": ", 1)
            current[key] = value
    if current:
        blocks.append(current)
    matches = [block for block in blocks if block.get("Stored filename") == stored_filename]
    return matches[0] if len(matches) == 1 else None


def _read_cue_rows(path: Path) -> tuple[list[str], list[dict[str, str]]]:
    rows: list[dict[str, str]] = []
    with path.open(newline="", encoding="utf-8") as stream:
        reader = csv.reader(stream)
        try:
            header = [cell.strip() for cell in next(reader)]
        except StopIteration:
            return [], rows
        for raw in reader:
            if not raw or raw[0].strip().startswith("#"):
                continue
            if len(raw) < len(header):
                raw.extend([""] * (len(header) - len(raw)))
            rows.append({header[i]: raw[i].strip() for i in range(len(header))})
    return header, rows


def _validate_derived_capcom(
    root: Path,
    aid: str,
    row: dict[str, str],
    source_hash: str,
    runtime_hash: str,
    errors: list[str],
) -> None:
    cue = row.get("id", "")
    manifest_path = row.get("derivation_manifest", "")
    try:
        manifest_abs = _repo_path(root, manifest_path)
    except AssetValidationError as exc:
        errors.append(f"{aid}/{cue}: derivation_manifest: {exc}")
        return
    if not manifest_path or not manifest_abs.is_file():
        errors.append(f"{aid}/{cue}: derivation manifest missing: {manifest_path!r}")
        return
    try:
        manifest = _load_json(manifest_abs)
    except AssetValidationError as exc:
        errors.append(f"{aid}/{cue}: {exc}")
        return
    if manifest.get("schema") != 1:
        errors.append(f"{aid}/{cue}: derivation manifest schema must be 1")
    if manifest.get("cue_id") != cue:
        errors.append(f"{aid}/{cue}: derivation manifest cue_id must match")

    locator = manifest.get("alignment_locator", {})
    if not isinstance(locator, dict):
        errors.append(f"{aid}/{cue}: derivation alignment_locator must be an object")
    else:
        if locator.get("source_ref") != row.get("source_ref"):
            errors.append(f"{aid}/{cue}: derivation timing source_ref disagrees with cue")
        if locator.get("source_file") != row.get("source_file"):
            errors.append(f"{aid}/{cue}: derivation timing source_file disagrees with cue")
        if locator.get("cue_alignment") != row.get("alignment_confidence"):
            errors.append(f"{aid}/{cue}: derivation cue alignment disagrees with cue")

    source = manifest.get("runtime_audio_source", {})
    if not isinstance(source, dict):
        errors.append(f"{aid}/{cue}: derivation runtime_audio_source must be an object")
    else:
        if source.get("source_ref") != row.get("audio_source_ref"):
            errors.append(f"{aid}/{cue}: derivation audio source_ref disagrees with cue")
        if source.get("source_file") != row.get("audio_source_file"):
            errors.append(f"{aid}/{cue}: derivation audio source_file disagrees with cue")
        if str(source.get("sha256", "")).lower() != source_hash:
            errors.append(f"{aid}/{cue}: derivation source SHA-256 disagrees with reference bytes")

    derivation = manifest.get("derivation", {})
    if not isinstance(derivation, dict):
        errors.append(f"{aid}/{cue}: derivation block must be an object")
    else:
        try:
            start_offset = float(derivation.get("start_offset_s", -1.0))
            duration = float(derivation.get("duration_s", -1.0))
            cue_duration = float(row.get("duration_s", -1.0))
        except (TypeError, ValueError):
            start_offset, duration, cue_duration = -1.0, -1.0, -1.0
        if start_offset < 0.0:
            errors.append(f"{aid}/{cue}: derivation requires non-negative start_offset_s")
        if duration <= 0.0 or abs(duration - cue_duration) > 1e-6:
            errors.append(f"{aid}/{cue}: derivation duration must match cue duration")
        if not str(derivation.get("anchor_note", "")).strip():
            errors.append(f"{aid}/{cue}: derivation requires a non-empty anchor_note")
        if derivation.get("alignment") not in {"pass_aligned", "line_aligned", "sample_aligned"}:
            errors.append(f"{aid}/{cue}: derivation alignment is invalid")
        if derivation.get("time_stretch") is not False:
            errors.append(f"{aid}/{cue}: CAPCOM derivation must explicitly record time_stretch=false")
        command = derivation.get("ffmpeg", [])
        if not isinstance(command, list) or not command or any("atempo" in str(arg) for arg in command):
            errors.append(f"{aid}/{cue}: derivation must record a no-time-stretch ffmpeg transform")

    output = manifest.get("output", {})
    if not isinstance(output, dict):
        errors.append(f"{aid}/{cue}: derivation output must be an object")
    else:
        if output.get("asset_path") != row.get("asset_path"):
            errors.append(f"{aid}/{cue}: derivation output asset_path disagrees with cue")
        if str(output.get("sha256", "")).lower() != runtime_hash:
            errors.append(f"{aid}/{cue}: derivation output SHA-256 disagrees with runtime bytes")


def _validate_capcom(root: Path, asset: dict, errors: list[str]) -> dict[str, int]:
    aid = asset["id"]
    cue_path = _repo_path(root, str(asset.get("cue_index", "")))
    if not cue_path.is_file():
        errors.append(f"{aid}: cue_index missing: {cue_path}")
        return {"total": 0, "ready": 0}
    header, rows = _read_cue_rows(cue_path)
    missing_columns = CAPCOM_PROVENANCE_COLUMNS - set(header)
    if missing_columns:
        errors.append(f"{aid}: cue index missing provenance columns {sorted(missing_columns)}")
    ids = [row.get("id", "") for row in rows]
    if len(ids) != len(set(ids)):
        errors.append(f"{aid}: cue ids must be unique")
    runtime_root = str(asset.get("runtime_root", "")).rstrip("/") + "/"
    ready = 0
    for row in rows:
        previous_errors = len(errors)
        cue = row.get("id", "")
        timing_ref = row.get("source_ref", "")
        timing_file = row.get("source_file", "")
        audio_ref = row.get("audio_source_ref", "")
        audio_file = row.get("audio_source_file", "")
        derivation_manifest = row.get("derivation_manifest", "")
        asset_path = row.get("asset_path", "")
        if not timing_ref or not timing_file:
            errors.append(f"{aid}/{cue}: scheduled cue requires timing source_ref and source_file")
        if not asset_path:
            if audio_ref or audio_file or derivation_manifest:
                errors.append(f"{aid}/{cue}: audio provenance may not be populated before asset_path")
            continue

        normalized = asset_path[6:] if asset_path.startswith("res://") else asset_path
        if not normalized.startswith(runtime_root):
            errors.append(f"{aid}/{cue}: asset_path must live under {runtime_root}")
        runtime_abs = _repo_path(root, asset_path)
        if not runtime_abs.is_file():
            errors.append(f"{aid}/{cue}: runtime asset missing: {asset_path}")
            continue

        if not audio_ref or not audio_file:
            errors.append(f"{aid}/{cue}: promoted cue requires audio_source_ref and audio_source_file")
            continue
        try:
            source_abs = _repo_path(root, f"reference/{audio_ref}/{audio_file}")
        except AssetValidationError as exc:
            errors.append(f"{aid}/{cue}: {exc}")
            continue
        if not source_abs.is_file():
            errors.append(f"{aid}/{cue}: source bytes missing: reference/{audio_ref}/{audio_file}")
            continue
        block = _source_manifest_block(root, audio_ref, audio_file)
        if block is None:
            errors.append(f"{aid}/{cue}: SOURCE.txt must record exactly one {audio_file} asset block")
            continue
        recorded_hash = block.get("SHA-256", "")
        try:
            source_hash = _payload_sha256(source_abs)
            runtime_hash = _payload_sha256(runtime_abs)
        except AssetValidationError as exc:
            errors.append(f"{aid}/{cue}: {exc}")
            continue
        if recorded_hash.lower() != source_hash:
            errors.append(f"{aid}/{cue}: source bytes do not match SOURCE.txt SHA-256")
            continue

        if derivation_manifest:
            _validate_derived_capcom(root, aid, row, source_hash, runtime_hash, errors)
        else:
            if audio_ref != timing_ref or audio_file != timing_file:
                errors.append(
                    f"{aid}/{cue}: direct promotion must use the timing locator bytes; "
                    "different archival masters require a derivation manifest"
                )
            if runtime_hash != source_hash:
                errors.append(f"{aid}/{cue}: direct runtime copy SHA-256 must equal source SHA-256")
        if len(errors) == previous_errors:
            ready += 1

    if asset["state"] in {"runtime_ready", "release_ready"} and ready != len(rows):
        errors.append(f"{aid}: state={asset['state']} requires all {len(rows)} cues, only {ready} ready")
    return {"total": len(rows), "ready": ready}


def validate_manifest(root: Path, manifest_path: Path = DEFAULT_MANIFEST) -> tuple[list[str], dict]:
    root = Path(root)
    errors: list[str] = []
    deferred: list[str] = []
    try:
        manifest = _load_json(root / manifest_path)
    except AssetValidationError as exc:
        return [str(exc)], {}
    if manifest.get("schema") != 1:
        errors.append("M5A manifest schema must be 1")
    assets = manifest.get("assets")
    if not isinstance(assets, list) or not assets:
        return errors + ["M5A manifest assets must be a non-empty array"], manifest
    ids = [a.get("id", "") for a in assets if isinstance(a, dict)]
    if len(ids) != len(assets) or any(not value for value in ids):
        errors.append("every M5A asset row requires an id")
    if len(ids) != len(set(ids)):
        errors.append("M5A asset ids must be unique")
    by_id = {a["id"]: a for a in assets if isinstance(a, dict) and a.get("id")}
    registered = _registered_source_ids(root)
    capcom = {"total": 0, "ready": 0}
    for asset in assets:
        if not isinstance(asset, dict) or not asset.get("id"):
            continue
        aid, kind, state = asset["id"], asset.get("kind"), asset.get("state")
        if kind not in VALID_KINDS:
            errors.append(f"{aid}: invalid kind {kind!r}")
            continue
        if state not in VALID_STATES:
            errors.append(f"{aid}: invalid state {state!r}")
            continue
        _check_sources(root, asset, registered, errors)
        if kind == "pbr_set":
            _validate_pbr(root, asset, errors, deferred)
        elif kind == "transmissive_material":
            _validate_transmissive(root, asset, errors)
        elif kind in GEOMETRY_KINDS:
            _validate_geometry(root, asset, errors, deferred)
        elif kind == "soft_goods":
            _validate_soft_goods(root, asset, by_id, errors)
        elif kind == "capcom_collection":
            capcom = _validate_capcom(root, asset, errors)
        elif kind == "sampled_audio_library" and asset.get("registry_path") != manifest.get("required_audio_registry"):
            errors.append(f"{aid}: registry_path must equal required_audio_registry")
    audio = _validate_audio_registry(root, manifest, errors, deferred)
    state_counts = Counter(a.get("state", "?") for a in assets if isinstance(a, dict))
    kind_counts = Counter(a.get("kind", "?") for a in assets if isinstance(a, dict))
    audio_rows = audio.get("assets", {}) if isinstance(audio, dict) else {}
    audio_ready = sum(
        1
        for row in audio_rows.values()
        if isinstance(row, dict) and row.get("state") in {"runtime_ready", "release_ready", "synthetic_allowed"}
    )
    report = {
        "schema": 1,
        "manifest": str(manifest_path),
        "assets": len(assets),
        "states": dict(sorted(state_counts.items())),
        "kinds": dict(sorted(kind_counts.items())),
        "audio_registry_total": len(audio_rows),
        "audio_runtime_or_intentional_ready": audio_ready,
        "capcom_total": capcom["total"],
        "capcom_ready": capcom["ready"],
        "deferred_checks": sorted(deferred),
        "errors": len(errors),
    }
    return errors, report


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--root", type=Path, default=Path("."))
    parser.add_argument("--manifest", type=Path, default=DEFAULT_MANIFEST)
    parser.add_argument("--json", action="store_true")
    args = parser.parse_args(argv)
    try:
        errors, report = validate_manifest(args.root, args.manifest)
    except AssetValidationError as exc:
        errors, report = [str(exc)], {}
    if args.json:
        print(json.dumps(report, indent=2, sort_keys=True))
    else:
        if report:
            print(
                f"M5A asset pipeline: {report['assets']} targets; "
                f"audio {report['audio_runtime_or_intentional_ready']}/{report['audio_registry_total']} "
                f"ready/intentional; CAPCOM {report['capcom_ready']}/{report['capcom_total']} ingested"
            )
            if report["deferred_checks"]:
                print(f"{len(report['deferred_checks'])} file checks deferred for Git LFS pointers. "
                      "Run git lfs pull and validate again.")
        for error in errors:
            print(f"ERROR: {error}", file=sys.stderr)
    return 1 if errors else 0


if __name__ == "__main__":
    raise SystemExit(main())
