"""Canonical GEO_PANELS plate table.

Mirrors CabinDatum.panels + panel_transform in src/cabin/cabin_datum.gd.
Godot composition is Ry(toe) * Rx(tilt) * Rz(roll). Do not swap it.
The table includes provisional NASM/FAM photo-fit layout changes (2026-09-15)
and the 2026-09-24 centre panel extent (register D5, SEDR sheet 3 aspect).
The 2026-09-26 side-plate re-fit merged LeftSwitchPanel / RightSwitchPanel
into the side circuit-breaker plates (ten plates). The 2026-09-27 wing
correction raised both instrument wings 0.140 m along their face and moved
the side plates with them (datum_sheet.md, "Instrument wing height").
The 2026-09-28 roll change set both wings to +/-11.4 deg (was +/-15) about
their inboard-bottom corners (datum_sheet.md, "Instrument wing roll").
Runtime silhouettes are authored in CabinPanelStructure, not these scaffold boxes.

Frame map used by the Blender scaffold:

    Blender (x, y, z) = Godot (x, -z, y)
    Godot -Z (nose) -> Blender +Y
    Godot +Y (hatch) -> Blender +Z
"""
from __future__ import annotations

import math
from typing import TypedDict


class Panel(TypedDict):
    name: str
    centre_godot: tuple[float, float, float]
    size: tuple[float, float]
    tilt_deg: float
    toe_deg: float
    roll_deg: float
    reachable: bool
    thickness: float


THICKNESS = 0.02

PANELS: list[Panel] = [
    {
        "name": "LeftInstrumentPanel",
        "centre_godot": (-0.3626,  0.1820, -0.6436),
        "size": (0.60, 0.60),
        "tilt_deg": 16.0,
        "toe_deg": 0.0,
        "roll_deg": 11.4,
        "reachable": True,
        "thickness": THICKNESS,
    },
    {
        "name": "CentreInstrumentPanel",
        "centre_godot": ( 0.0000,  0.0254, -0.7176),
        "size": (0.295, 1.10),
        "tilt_deg": 16.0,
        "toe_deg": 0.0,
        "roll_deg": 0.0,
        "reachable": True,
        "thickness": THICKNESS,
    },
    {
        "name": "RightInstrumentPanel",
        "centre_godot": ( 0.3626,  0.1820, -0.6436),
        "size": (0.60, 0.60),
        "tilt_deg": 16.0,
        "toe_deg": 0.0,
        "roll_deg": -11.4,
        "reachable": False,
        "thickness": THICKNESS,
    },
    {
        "name": "OverheadPanel",
        # Estimated hatch-visibility fit; mirrors CabinDatum, not a survey.
        "centre_godot": ( 0.0000,  0.5262, -0.2400),
        "size": (0.261, 0.404),
        "tilt_deg": 68.5,
        "toe_deg": 0.0,
        "roll_deg": 0.0,
        "reachable": True,
        "thickness": THICKNESS,
    },
    {
        "name": "Pedestal",
        "centre_godot": ( 0.0000, -0.0197, -0.6254),
        "size": (0.294, 0.218),
        "tilt_deg": -52.0,
        "toe_deg": 0.0,
        "roll_deg": 0.0,
        "reachable": True,
        "thickness": THICKNESS,
    },
    {
        "name": "LeftConsole",
        "centre_godot": (-0.56, -0.30, -0.05),
        "size": (0.36, 0.18),
        "tilt_deg": -30.0,
        "toe_deg": 55.0,
        "roll_deg": 0.0,
        "reachable": True,
        "thickness": THICKNESS,
    },
    {
        "name": "RightConsole",
        "centre_godot": (0.56, -0.30, -0.05),
        "size": (0.36, 0.18),
        "tilt_deg": -30.0,
        "toe_deg": -55.0,
        "roll_deg": 0.0,
        "reachable": False,
        "thickness": THICKNESS,
    },
    {
        "name": "LeftCircuitBreakerPanel",
        # One plate with the arming/battery row: sheet 4's drawn frame
        # (plate re-fit, 2026-09-26). The side switch plates are merged in.
        "centre_godot": (-0.6300, 0.0600, -0.4564),
        "size": (0.331, 0.221),
        "tilt_deg": 0.0,
        "toe_deg": 69.5,
        "roll_deg": 0.0,
        "reachable": True,
        "thickness": THICKNESS,
    },
    {
        "name": "RightCircuitBreakerPanel",
        # One plate with the arming/battery row: sheet 4's drawn frame
        # (plate re-fit, 2026-09-26). The side switch plates are merged in.
        "centre_godot": (0.6300, 0.0600, -0.4564),
        "size": (0.331, 0.221),
        "tilt_deg": 0.0,
        "toe_deg": -69.5,
        "roll_deg": 0.0,
        "reachable": False,
        "thickness": THICKNESS,
    },
    {
        "name": "WaterManagementPanel",
        "centre_godot": (0.70, -0.05, 0.43),
        "size": (0.116, 0.116),
        "tilt_deg": 0.0,
        "toe_deg": -90.0,
        "roll_deg": 0.0,
        "reachable": False,
        "thickness": THICKNESS,
    },
]


def _rot_x(deg: float) -> list[list[float]]:
    a = math.radians(deg)
    c, s = math.cos(a), math.sin(a)
    return [[1.0, 0.0, 0.0], [0.0, c, -s], [0.0, s, c]]


def _rot_y(deg: float) -> list[list[float]]:
    a = math.radians(deg)
    c, s = math.cos(a), math.sin(a)
    return [[c, 0.0, s], [0.0, 1.0, 0.0], [-s, 0.0, c]]


def _mul(a: list[list[float]], b: list[list[float]]) -> list[list[float]]:
    return [
        [sum(a[i][k] * b[k][j] for k in range(3)) for j in range(3)]
        for i in range(3)
    ]


def godot_basis(tilt_deg: float, toe_deg: float, roll_deg: float = 0.0) -> list[list[float]]:
    """Columns are Godot basis axes. Matches CabinDatum.panel_transform."""
    a = math.radians(roll_deg)
    c, s = math.cos(a), math.sin(a)
    rz = [[c, -s, 0.0], [s, c, 0.0], [0.0, 0.0, 1.0]]
    return _mul(_mul(_rot_y(toe_deg), _rot_x(tilt_deg)), rz)


def godot_to_blender(v: tuple[float, float, float]) -> tuple[float, float, float]:
    gx, gy, gz = v
    return (gx, -gz, gy)


def blender_location(panel: Panel) -> tuple[float, float, float]:
    """Plate origin: centre pushed back half-thickness along Godot -face."""
    basis = godot_basis(panel["tilt_deg"], panel["toe_deg"], panel["roll_deg"])
    face = (basis[0][2], basis[1][2], basis[2][2])
    half = panel["thickness"] / 2.0
    cx, cy, cz = panel["centre_godot"]
    origin = (cx - face[0] * half, cy - face[1] * half, cz - face[2] * half)
    return godot_to_blender(origin)


def blender_basis_columns(panel: Panel) -> tuple[tuple[float, float, float], ...]:
    """World axes for a Blender cube whose local X=width, Y=height, Z=thickness."""
    basis = godot_basis(panel["tilt_deg"], panel["toe_deg"], panel["roll_deg"])
    cols = []
    for j in range(3):
        cols.append(godot_to_blender((basis[0][j], basis[1][j], basis[2][j])))
    return tuple(cols)
