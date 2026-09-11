"""Tiling corrugation height fields for shingled spacecraft skin.

The Gemini exterior shingles are corrugated for stiffness against thermal
load, and that corrugation is *regular*: parallel ridges at a fixed pitch,
with lap joints between courses. Noise cannot produce it. Cellular or value
noise gives randomly placed cells, and Godot's FastNoiseLite has no axis scale
with which to stretch them into ridges, so the usual "stretch some noise"
recipe does not apply here.

This module builds the height field directly. It tiles exactly: the ridge and
seam counts are whole numbers of periods across the tile, so the map repeats
without a visible join no matter how the UVs are scaled.

Heights are in [0, 1]. ``tools/make_material_maps.py`` turns one into a
tangent-space normal map with the same central-difference code it uses for the
noise profile, so corrugation and grain cannot disagree about conventions.
"""
from __future__ import annotations

import math

PROFILES = ("sine", "trapezoid")


def _sine(phase: float) -> float:
    """Smooth corrugation. phase is in [0, 1) across one ridge period."""
    return 0.5 - 0.5 * math.cos(2.0 * math.pi * phase)


def _trapezoid(phase: float, flat: float = 0.35) -> float:
    """Rolled corrugation: flat crests and troughs joined by straight flanks.

    ``flat`` is the fraction of each half period spent on the crest or trough.
    This is closer to rolled sheet than a sine, which is round everywhere.
    """
    flat = min(max(flat, 0.0), 0.9)
    x = phase % 1.0
    rise = (1.0 - 2.0 * flat) / 2.0
    if rise <= 0.0:
        return 1.0 if x < 0.5 else 0.0
    if x < flat:
        return 0.0
    if x < flat + rise:
        return (x - flat) / rise
    if x < flat + rise + flat:
        return 1.0
    return 1.0 - (x - flat - rise - flat) / rise


def profile_value(phase: float, profile: str) -> float:
    if profile == "sine":
        return _sine(phase)
    if profile == "trapezoid":
        return _trapezoid(phase)
    raise ValueError(f"unknown corrugation profile {profile!r}; expected one of {PROFILES}")


def height_field(
    size: int,
    ridges: int = 24,
    profile: str = "trapezoid",
    seams: int = 0,
    seam_width: float = 0.02,
    seam_depth: float = 0.6,
) -> list:
    """A tiling corrugation height field, ridges running along +V.

    ``ridges`` is the number of corrugation periods across the tile in U, and
    ``seams`` the number of lap joints across it in V. Both must be whole
    numbers for the tile to repeat cleanly, which is why they are integers
    rather than frequencies.
    """
    if size < 2:
        raise ValueError("size must be at least 2")
    if ridges < 1:
        raise ValueError("need at least one ridge")
    if seams < 0:
        raise ValueError("seams cannot be negative")
    if not 0.0 <= seam_depth <= 1.0:
        raise ValueError("seam_depth must be between 0 and 1")

    row_profile = [
        profile_value(((x + 0.5) / size) * ridges % 1.0, profile) for x in range(size)
    ]

    field = []
    for y in range(size):
        row = list(row_profile)
        if seams:
            v = (y + 0.5) / size
            # Distance to the nearest seam line, wrapped, in tile units.
            nearest = min(abs(v * seams % 1.0), 1.0 - (v * seams % 1.0)) / seams
            if nearest < seam_width:
                # Smooth step into the joint so the seam has flanks, not a cliff.
                t = nearest / seam_width
                cut = seam_depth * (1.0 - t * t * (3.0 - 2.0 * t))
                row = [h * (1.0 - cut) for h in row]
        field.append(row)
    return field


def describe(ridges: int, profile: str, seams: int, seam_width: float, seam_depth: float) -> dict:
    """Provenance for the corrugation, recorded beside the delivered maps."""
    return {
        "generator": "tools/corrugation.py",
        "profile": profile,
        "ridges_per_tile": ridges,
        "seams_per_tile": seams,
        "seam_width": seam_width,
        "seam_depth": seam_depth,
        "tiling": "exact; ridge and seam counts are whole periods across the tile",
        "note": (
            "Regular corrugation, not noise. Shingle pitch on the article is not "
            "measured here: ridges_per_tile is an authoring choice, and the real "
            "pitch should come from a dimensioned drawing before this is called "
            "source-modelled."
        ),
    }
