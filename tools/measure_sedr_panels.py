#!/usr/bin/env python3
"""Panel extents on SEDR 300 Vol. I Fig. 3-5 sheets 3 and 4 (S/C 4).

Scale: the centre panel's outer border is 904 px wide at 300 dpi on sheet 3
(tools/measure_sedr_centre_panel.py) and the register's two-method width for
it is 0.295 m, giving 0.3263 mm/px. Two checks back that up:
  * toggle hex nuts read ~45 px across flats on both sheets (table NUT_AF_PX),
    so sheets 3 and 4 share one scale to within ~3%;
  * 45 px x 0.3263 mm = 14.7 mm, between the 9/16 in (14.29 mm) commercial
    and 0.593-0.607 in (15.1-15.4 mm) MIL panel nuts.

Corners below were read at 4x zoom and are recorded so the numbers can be
re-derived (--overlay draws them on the sheets). Sheets 3 and 4 are flat
front views except the two side switch/circuit-breaker panels, which sheet 4
draws rotated on the page; their four edge lengths are reported (the frame is
a tapered outline, so there is no single height).

Usage: python3 tools/measure_sedr_panels.py [--overlay OUT_DIR]
"""
import argparse
import json
import math
import pathlib
import sys

SHEETS = {
    3: pathlib.Path("reference/incoming/sc4/cabin/panels/SEDR300_VOL1_FIG3-5_SHEET3_SC4_P3-23.png"),
    4: pathlib.Path("reference/incoming/sc4/cabin/panels/SEDR300_VOL1_FIG3-5_SHEET4_SC4_P3-24.png"),
}
CENTRE_WIDTH_M = 0.295
CENTRE_WIDTH_PX = 904
MM_PER_PX = CENTRE_WIDTH_M * 1000.0 / CENTRE_WIDTH_PX

# Hand readings, across flats (vertical) and across corners (horizontal).
NUT_AF_PX = {
    3: {"(1992,1330)": [45.8, 49.5], "(2085,1320)": [45.5, 48.8],
        "(2296,2262)": [45.0, 50.8], "(2192,2263)": [44.2, 50.5]},
    4: {"(2650,605)": [46.3, 49.3], "(2605,605)": [46.3, 51.8]},
}

# Quadrilaterals as [top-left, top-right, bottom-right, bottom-left] in page px.
PANELS = {
    "pedestal_upper": {"sheet": 3, "corners": [(1688, 1933), (2591, 1933), (2442, 2598), (1865, 2604)],
                       "note": "RADAR/PLATFORM down to the DROGUE/PARA/LDG ATT/PARA JETT row"},
    "pedestal_lower": {"sheet": 3, "corners": [(1870, 2626), (2436, 2617), (2349, 2955), (1964, 2960)],
                       "note": "SUIT FLOW levers and REPRESS valve"},
    "overhead_switch_cb": {"sheet": 4, "corners": [(2064, 482), (2862, 512), (2765, 1400), (2100, 1400)],
                           "note": "seven switch/breaker rows; drawn upside down; the pull-handle strip below is excluded"},
    "water_management": {"sheet": 4, "corners": [(3446, 637), (3803, 637), (3803, 990), (3446, 990)],
                         "note": "bounding box including the EMER/LEAK tabs"},
    # Outer frame corners (the rounded corners' tangent intersections), re-read
    # at 600 dpi on 2026-09-26; the earlier reading, (849, 1800), (1950, 1620),
    # (1980, 2340), (990, 2400), missed them by 20-150 px. The panels are drawn
    # rotated (rows at -14.2 deg left, +17.0 deg right), not in perspective:
    # the rows stay parallel at an even pitch, the bottom edge runs along them
    # and the ends are square to them. The top edge slopes, so the frame is a
    # tapered (taller aft) outline; CabinPanelStructure.side_outline().
    "left_switch_cb": {"sheet": 4, "corners": [(838.5, 1782), (1845, 1623), (2000, 2193.5), (1012.5, 2437.5)],
                       "rotated": True, "note": "outer frame incl. the arming row; drawn rotated, top edge tapers"},
    "right_switch_cb": {"sheet": 4, "corners": [(2961, 1665.5), (3945, 1887.5), (3740, 2529), (2772.5, 2230.5)],
                        "rotated": True, "note": "outer frame incl. the battery row; drawn rotated, top edge tapers"},
}

# The command pilot's wing is drawn rotated ~15 deg on the page; it is read
# in a frame rotated back by that angle (crop (300, 800, 1750, 2450), PIL
# rotate(-15, expand=True)). Lengths are frame-independent.
WING_ROTATED_READING = {
    "sheet": 3, "rotation_deg": 15,
    "bottom_width_px": 1490 - 345, "top_width_px": 1690 - 345,
    "inboard_height_px": 1475 - 430, "outboard_height_px": 1475 - 850,
    "note": "outboard edge curves in above ~850; inboard edge follows the hatch-actuator rod",
}
# The second astronaut's wing, drawn at ~11.4 deg: crop (2550, 800, 4000, 2450),
# PIL rotate(11.4, expand=True). Its full border is in CabinPanelStructure.
PILOT_WING_ROTATED_READING = {
    "sheet": 3, "rotation_deg": 11.4,
    "bottom_width_px": 1395 - 270, "inboard_height_px": 1405 - 355,
    "outboard_height_px": 1405 - 845,
}


def _m(px):
    return round(px * MM_PER_PX / 1000.0, 3)


def _dist(a, b):
    return math.hypot(b[0] - a[0], b[1] - a[1])


def measure():
    out = {"mm_per_px": round(MM_PER_PX, 4), "scale_basis": "centre panel 0.295 m / 904 px (sheet 3)"}
    nut = {}
    for sheet, readings in NUT_AF_PX.items():
        af = [v[0] for v in readings.values()]
        nut[sheet] = {"median_af_px": round(sorted(af)[len(af) // 2], 1),
                      "af_mm_at_scale": round(sorted(af)[len(af) // 2] * MM_PER_PX, 1)}
    out["nut_check"] = nut
    panels = {}
    for name, p in PANELS.items():
        tl, tr, br, bl = p["corners"]
        row = {"sheet": p["sheet"], "note": p["note"],
               "top_m": _m(_dist(tl, tr)), "bottom_m": _m(_dist(bl, br)),
               "left_m": _m(_dist(tl, bl)), "right_m": _m(_dist(tr, br))}
        if not p.get("rotated"):
            row["height_m"] = _m((bl[1] + br[1]) / 2 - (tl[1] + tr[1]) / 2)
        panels[name] = row
    w = WING_ROTATED_READING
    panels["command_pilot_wing"] = {
        "sheet": w["sheet"], "note": w["note"],
        "bottom_m": _m(w["bottom_width_px"]), "top_m": _m(w["top_width_px"]),
        "inboard_height_m": _m(w["inboard_height_px"]), "outboard_height_m": _m(w["outboard_height_px"]),
    }
    w = PILOT_WING_ROTATED_READING
    panels["second_astronaut_wing"] = {
        "sheet": w["sheet"], "bottom_m": _m(w["bottom_width_px"]),
        "inboard_height_m": _m(w["inboard_height_px"]), "outboard_height_m": _m(w["outboard_height_px"]),
    }
    out["panels"] = panels
    return out


def overlay(out_dir):
    from PIL import Image, ImageDraw

    out_dir = pathlib.Path(out_dir)
    out_dir.mkdir(parents=True, exist_ok=True)
    for sheet, path in SHEETS.items():
        image = Image.open(path).convert("RGB")
        draw = ImageDraw.Draw(image)
        for name, p in PANELS.items():
            if p["sheet"] != sheet:
                continue
            draw.polygon(p["corners"], outline=(220, 0, 0), width=4)
            draw.text(p["corners"][0], name, fill=(220, 0, 0))
        image.save(out_dir / f"sheet{sheet}_panels.png")


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--overlay", help="directory for sheet images with the recorded corners drawn")
    args = parser.parse_args()
    for path in SHEETS.values():
        if args.overlay and path.stat().st_size < 1024:
            sys.exit(f"{path} is a Git LFS pointer; run git lfs pull first")
    if args.overlay:
        overlay(args.overlay)
    print(json.dumps(measure(), indent=2))


if __name__ == "__main__":
    main()
