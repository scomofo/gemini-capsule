#!/usr/bin/env python3
"""Outer-mould-line profiles for the Gemini IV exterior assemblies.

This module is deliberately free of any Blender dependency so the geometry
it defines can be tested, diffed and cross-checked without Blender present.
``tools/blender/build_oml.py`` imports it to revolve the profiles into the
``.blend`` files the M5A export gate consumes.

Every station and diameter below is transcribed from McDonnell drawing
52-00103 Rev B (``reference/datum_sheet.md``, "52-00103 Rev B transcription").
Points carry their own confidence: ``drawing`` means the number is printed on
the sheet, ``derived`` means it follows from printed numbers by station
arithmetic or a printed angle. Nothing here is estimated.

Stations are the legacy McDonnell Z convention in inches, decreasing from
nose to tail, with Y0.00 the spacecraft centreline. The simulator body origin
is the legacy origin, so body X in metres is simply ``station_in * 0.0254``
(``src/core/gemini_frame.gd``).
"""
from __future__ import annotations

import math

INCH_IN_M = 0.0254

SOURCE_ID = "SEDR-DWG"
SOURCE_SHEET = "McDonnell 52-00103 Rev B"
TRANSCRIPTION = "reference/datum_sheet.md#52-00103-rev-b-transcription-gross-envelope"

#: Station (in) of the heat-shield base, the re-entry module / adapter boundary.
STATION_HEATSHIELD_BASE = 103.44
#: Station (in) of the booster-separation plane at the aft end of the adapter.
STATION_ADAPTER_AFT = 13.44

# (station_in, diameter_in, confidence, note)
_REENTRY_MODULE = (
    (238.97, 0.000, "derived", "nose tip on the centreline at the printed nose station"),
    (233.97, 30.685, "drawing", "R&R section forward diameter"),
    (201.47, 38.660, "drawing", "R&R section aft diameter; 7 deg printed taper checks over 32.50 in"),
    (173.97, 38.660, "drawing", "RCS section is cylindrical; NASM object record gives 39.5 in dia, 25.5 in long"),
    (103.44, 90.000, "drawing", "heat shield base diameter, 20 deg conical section derived over 70.53 in"),
    (102.147, 89.898, "drawing", "heat shield edge diameter at the printed detail station"),
    (100.577, 0.000, "derived", "heat shield apex from the printed 2 deg cone half-angle over the 44.949 in edge radius"),
)

# The adapter is one 10 deg cone; Z68.44 is the retrograde/equipment section
# boundary rather than a change of slope, and is carried so the joint can be
# marked without inventing a diameter for it.
_ADAPTER = (
    (103.44, 88.300, "drawing", "adapter forward diameter, 1.70 in inboard of the heat shield base"),
    (68.440, 100.628, "derived", "retrograde/equipment section boundary, interpolated on the printed cone"),
    (13.440, 120.000, "drawing", "adapter maximum diameter at the line of booster separation"),
)

PROFILES = {
    "GEO_REENTRY_MODULE": _REENTRY_MODULE,
    "GEO_ADAPTER": _ADAPTER,
}

#: Datum markers each assembly must carry, beyond DATUM_ROOT at the body origin.
DATUM_STATIONS = {
    "GEO_REENTRY_MODULE": {"DATUM_HEATSHIELD_BASE": STATION_HEATSHIELD_BASE},
    "GEO_ADAPTER": {
        "DATUM_ADAPTER_FWD": STATION_HEATSHIELD_BASE,
        "DATUM_ADAPTER_AFT": STATION_ADAPTER_AFT,
    },
}


def asset_ids() -> tuple[str, ...]:
    return tuple(PROFILES)


def profile(asset_id: str) -> tuple[tuple[float, float, str, str], ...]:
    """Return the (station_in, diameter_in, confidence, note) rows of an assembly."""
    try:
        return PROFILES[asset_id]
    except KeyError:
        raise KeyError(f"{asset_id}: no outer-mould-line profile is defined") from None


def station_to_body_x_m(station_in: float) -> float:
    """Body X (metres, +X toward the nose) of a legacy station."""
    return station_in * INCH_IN_M


def profile_body_m(asset_id: str) -> tuple[tuple[float, float], ...]:
    """The profile as (body_x_m, radius_m) pairs, nose first."""
    return tuple(
        (station_to_body_x_m(station), diameter * INCH_IN_M / 2.0)
        for station, diameter, _confidence, _note in profile(asset_id)
    )


def half_angle_deg(first: tuple, second: tuple) -> float:
    """Cone half-angle between two profile rows, measured from the axis.

    Zero for a cylinder, 90 for a flat face. Stations decrease aft, so the
    angle is taken on the absolute station difference and is always positive.
    """
    run = abs(float(first[0]) - float(second[0]))
    rise = abs(float(second[1]) - float(first[1])) / 2.0
    if run == 0.0:
        return 90.0
    return math.degrees(math.atan2(rise, run))


def length_in(asset_id: str) -> float:
    rows = profile(asset_id)
    stations = [row[0] for row in rows]
    return max(stations) - min(stations)


def max_diameter_in(asset_id: str) -> float:
    return max(row[1] for row in profile(asset_id))


def is_monotonic_aft(asset_id: str) -> bool:
    """Profile rows must run nose to tail, i.e. strictly decreasing station."""
    stations = [row[0] for row in profile(asset_id)]
    return all(b < a for a, b in zip(stations, stations[1:]))


def provenance(asset_id: str) -> dict:
    """The record ``build_oml.py`` writes beside the .blend."""
    rows = profile(asset_id)
    return {
        "asset_id": asset_id,
        "source_id": SOURCE_ID,
        "source_sheet": SOURCE_SHEET,
        "transcription": TRANSCRIPTION,
        "units": "legacy McDonnell Z station, inches; diameters in inches",
        "body_frame": "body X (m) = station (in) * 0.0254; see src/core/gemini_frame.gd",
        "length_in": round(length_in(asset_id), 3),
        "max_diameter_in": max_diameter_in(asset_id),
        "confidence": sorted({row[2] for row in rows}),
        "points": [
            {
                "station_in": row[0],
                "diameter_in": row[1],
                "confidence": row[2],
                "note": row[3],
            }
            for row in rows
        ],
    }


def revolve(asset_id: str, segments: int = 64, cap_ends: bool = True) -> tuple[list, list]:
    """Revolve a profile about the body X axis into (vertices, faces).

    Vertices are metres in the simulator body frame: +X nose, +Y starboard,
    +Z crew-down. Profile points on the axis (radius 0) collapse to a single
    vertex, so the nose tip and the heat-shield apex close with triangles
    rather than degenerate quads. Faces are wound so their normals point
    outward, which is what the export gate's determinant check expects of the
    transform and what Godot expects of the surface.

    A profile whose first or last point is off the axis leaves that end open;
    the adapter is a truncated cone and both of its ends are. ``cap_ends``
    closes such an end with a flat fan about a centre vertex so the result is
    a watertight solid. The cap is a modelling convenience, not a claim about
    the article: the drawing dimensions the open end, and the cap adds no
    station or diameter of its own.
    """
    if segments < 3:
        raise ValueError("a revolve needs at least 3 segments")
    rings: list[list[int]] = []
    verts: list[tuple[float, float, float]] = []
    for body_x, radius in profile_body_m(asset_id):
        if radius <= 0.0:
            verts.append((body_x, 0.0, 0.0))
            rings.append([len(verts) - 1])
            continue
        ring: list[int] = []
        for step in range(segments):
            theta = 2.0 * math.pi * step / segments
            verts.append((body_x, radius * math.cos(theta), radius * math.sin(theta)))
            ring.append(len(verts) - 1)
        rings.append(ring)

    faces: list[tuple[int, ...]] = []
    for fwd, aft in zip(rings, rings[1:]):
        if len(fwd) == 1 and len(aft) == 1:
            continue
        if len(fwd) == 1:
            apex = fwd[0]
            for step in range(segments):
                faces.append((apex, aft[step], aft[(step + 1) % segments]))
            continue
        if len(aft) == 1:
            apex = aft[0]
            for step in range(segments):
                faces.append((apex, fwd[(step + 1) % segments], fwd[step]))
            continue
        for step in range(segments):
            nxt = (step + 1) % segments
            faces.append((fwd[step], aft[step], aft[nxt], fwd[nxt]))

    if cap_ends:
        for ring, forward_facing in ((rings[0], True), (rings[-1], False)):
            if len(ring) == 1:
                continue
            centre_x = verts[ring[0]][0]
            verts.append((centre_x, 0.0, 0.0))
            centre = len(verts) - 1
            for step in range(segments):
                nxt = (step + 1) % segments
                if forward_facing:
                    faces.append((centre, ring[step], ring[nxt]))
                else:
                    faces.append((centre, ring[nxt], ring[step]))
    return verts, faces


def expected_vertex_count(asset_id: str, segments: int = 64, cap_ends: bool = True) -> int:
    points = profile_body_m(asset_id)
    total = sum(1 if radius <= 0.0 else segments for _x, radius in points)
    if cap_ends:
        total += sum(1 for end in (points[0], points[-1]) if end[1] > 0.0)
    return total


if __name__ == "__main__":  # pragma: no cover - manual inspection aid
    import json

    for asset in asset_ids():
        print(json.dumps(provenance(asset), indent=2))
