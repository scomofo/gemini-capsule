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

#: Dimensioned Rene 41 bead profile supplied 2026-09-11. Secondary sources
#: (space1.com, astronautix.com), not a McDonnell drawing, so it is recorded as
#: a dimensioned lead rather than as drawing authority.
RENE41_BEAD = {
    "pitch_mm": 38.10,        # 1.50 in, peak to peak
    "flat_mm": 12.70,         # 0.50 in, crest and trough alike
    "flank_run_mm": 6.35,     # 0.25 in horizontal per flank
    "depth_mm": 6.35,         # 0.25 in rise
    "skin_mm": 0.41,          # 0.016 in
    "flank_angle_deg": 45.0,  # 0.25 in rise over 0.25 in run
    "note": (
        "Revised 2026-09-11. The first figures gave a 0.75 in bead and a 0.75 in "
        "trough inside a 1.50 in pitch, which leaves zero run for the flanks and "
        "describes an unformable square wave. These close exactly: "
        "12.70 + 12.70 + 2 x 6.35 = 38.10 mm, with a 45 degree flank. Still via "
        "secondary sources rather than a McDonnell drawing."
    ),
}

#: Beryllium shingles are flat cross-rolled sheet, unbeaded. Recorded here so a
#: corrugated normal is never applied to them by mistake.
BERYLLIUM_IS_FLAT = True


def ridges_for(pitch_mm: float, tile_m: float) -> float:
    """How many corrugation periods span a tile of a given physical width."""
    if pitch_mm <= 0.0:
        raise ValueError("pitch must be positive")
    if tile_m <= 0.0:
        raise ValueError("tile width must be positive")
    return tile_m * 1000.0 / pitch_mm


def relief_for(depth_mm: float, tile_m: float) -> float:
    """The ``relief`` that makes a normal map encode the true flank angle.

    ``make_material_maps.normal_png`` forms the tangent as
    ``relief * tile_width / flank_run``, and the true slope is
    ``depth / flank_run``, so the flank run cancels and relief is simply the
    bead depth expressed in tile widths. That makes relief a derived quantity
    rather than a number someone liked the look of.
    """
    if depth_mm <= 0.0:
        raise ValueError("depth must be positive")
    if tile_m <= 0.0:
        raise ValueError("tile width must be positive")
    return (depth_mm / 1000.0) / tile_m


def flat_fraction_of(pitch_mm: float, flat_mm: float) -> float:
    """Crest fraction of one period, from a directly stated flat width."""
    if pitch_mm <= 0.0:
        raise ValueError("pitch must be positive")
    fraction = flat_mm / pitch_mm
    if not 0.0 < fraction < 0.5:
        raise ValueError(
            f"flat {flat_mm} mm in a {pitch_mm} mm pitch gives fraction "
            f"{fraction:.3f}; a period needs a crest, a trough and two flanks"
        )
    return fraction


def flat_fraction(pitch_mm: float, bead_width_mm: float, flank_mm: float) -> float:
    """Crest fraction of one period for the trapezoid profile.

    ``bead_width_mm`` is the bead footprint; ``flank_mm`` is how much of each
    side of it is sloped rather than flat. The supplied Gemini figures leave no
    flank at all, so a flank allowance has to be stated rather than derived.
    """
    if flank_mm < 0.0:
        raise ValueError("flank allowance cannot be negative")
    crest = bead_width_mm - 2.0 * flank_mm
    if crest <= 0.0:
        raise ValueError(
            f"flank allowance {flank_mm} mm leaves no flat crest in a "
            f"{bead_width_mm} mm bead"
        )
    fraction = crest / pitch_mm
    if not 0.0 < fraction < 0.5:
        raise ValueError(
            f"crest fraction {fraction:.3f} is out of range; a period needs a "
            "crest, a trough and two flanks"
        )
    return fraction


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


def profile_value(phase: float, profile: str, flat: float = 0.35) -> float:
    if profile == "sine":
        return _sine(phase)
    if profile == "trapezoid":
        return _trapezoid(phase, flat)
    raise ValueError(f"unknown corrugation profile {profile!r}; expected one of {PROFILES}")


def height_field(
    size: int,
    ridges: int = 24,
    profile: str = "trapezoid",
    seams: int = 0,
    seam_width: float = 0.02,
    seam_depth: float = 0.6,
    flat: float = 0.35,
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
        profile_value(((x + 0.5) / size) * ridges % 1.0, profile, flat) for x in range(size)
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


def describe(ridges: int, profile: str, seams: int, seam_width: float,
             seam_depth: float, pitch_mm: float = 0.0, tile_m: float = 0.0,
             flat: float = 0.35) -> dict:
    """Provenance for the corrugation, recorded beside the delivered maps."""
    record = {
        "generator": "tools/corrugation.py",
        "profile": profile,
        "ridges_per_tile": ridges,
        "seams_per_tile": seams,
        "seam_width": seam_width,
        "seam_depth": seam_depth,
        "crest_fraction_of_period": flat,
        "tiling": "exact; ridge and seam counts are whole periods across the tile",
    }
    if pitch_mm and tile_m:
        record["physical"] = {
            "pitch_mm": pitch_mm,
            "tile_width_m": tile_m,
            "ridges_per_metre": round(1000.0 / pitch_mm, 4),
            "exact_ridges_for_tile": round(ridges_for(pitch_mm, tile_m), 4),
            "note": (
                "ridges_per_tile is the whole number actually used; "
                "exact_ridges_for_tile is what the pitch asks for. Any difference "
                "is the rounding needed to keep the tile seamless, and shows how "
                "far the delivered pitch sits from the specified one."
            ),
        }
    else:
        record["note"] = (
            "Pitch not supplied: ridges_per_tile is an authoring choice, not a "
            "measurement. Pass a physical pitch to derive it."
        )
    return record
