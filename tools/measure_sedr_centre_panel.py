#!/usr/bin/env python3
"""Measure the S/C 4 centre panel's outer border on SEDR 300 Fig. 3-5 sheet 3.

Sheet 3 (p. 3-23) is a flat orthographic front view (register D5), so the
ratio of the panel's drawn height to its drawn width holds whatever the
drawing scale is. The absolute drawing scale is not taken from here: the
toggle-nut anchor is too loose (a 34-44 px across-flats spread at 300 dpi
gives 0.22-0.30). The width comes from the register's two-method
0.295 +/- 0.025 m, and this script supplies the aspect ratio that turns it
into a height.

Each border is found as the darkest line within a small search window
around where it was first read by eye. The windows are listed below, so
the result can be re-derived and audited.

Usage: python3 tools/measure_sedr_centre_panel.py [--overlay out.png]
Prints JSON. Needs Pillow and NumPy, and the sheet PNG pulled from LFS.
"""
import argparse
import json
import pathlib
import sys

SHEET = pathlib.Path("reference/incoming/sc4/cabin/panels/SEDR300_VOL1_FIG3-5_SHEET3_SC4_P3-23.png")
DPI = 300
REGISTER_WIDTH_M = 0.295
REGISTER_WIDTH_BOUND_M = 0.025

# (search range, span the line must cover) in 300 dpi page pixels.
LEFT = {"x": (1660, 1690), "y": (700, 1800)}
RIGHT = {"x": (2565, 2592), "y": (700, 1800)}
# Top: the raised header line above EVAP PRESS (the "CENTER PANEL" title
# sits just above the window). Bottom: the centre panel has no closing line
# of its own; its side borders run into the pedestal, whose top border
# (broken by the flange tabs) is the shared edge. The audio boxes' lower
# edge at y ~1891 is inside the panel and is excluded.
TOP = {"y": (475, 490), "x": (2000, 2250)}
BOTTOM = {"y": (1925, 1940), "x": (1760, 2500)}


def _darkest_column(dark, window):
    lo, hi = window["x"]
    band = dark[window["y"][0]:window["y"][1], lo:hi]
    return lo + int(band.mean(axis=0).argmax()), float(band.mean(axis=0).max())


def _darkest_row(dark, window):
    lo, hi = window["y"]
    band = dark[lo:hi, window["x"][0]:window["x"][1]]
    return lo + int(band.mean(axis=1).argmax()), float(band.mean(axis=1).max())


def measure(sheet=SHEET):
    import numpy as np
    from PIL import Image

    image = Image.open(sheet).convert("L")
    dark = np.asarray(image) < 128
    left, left_cover = _darkest_column(dark, LEFT)
    right, right_cover = _darkest_column(dark, RIGHT)
    top, top_cover = _darkest_row(dark, TOP)
    bottom, bottom_cover = _darkest_row(dark, BOTTOM)
    width_px = right - left
    height_px = bottom - top
    aspect = height_px / width_px
    return {
        "sheet": str(sheet),
        "dpi": DPI,
        "border_px": {"left": left, "right": right, "top": top, "bottom": bottom},
        "line_coverage": {"left": round(left_cover, 3), "right": round(right_cover, 3),
                          "top": round(top_cover, 3), "bottom": round(bottom_cover, 3)},
        "extent_px": [width_px, height_px],
        "aspect_height_over_width": round(aspect, 4),
        "width_m": REGISTER_WIDTH_M,
        "height_m": round(REGISTER_WIDTH_M * aspect, 4),
        "height_bound_m": round(REGISTER_WIDTH_BOUND_M * aspect, 4),
    }


def overlay(result, out):
    from PIL import Image, ImageDraw

    image = Image.open(result["sheet"]).convert("RGB")
    b = result["border_px"]
    draw = ImageDraw.Draw(image)
    draw.rectangle([b["left"], b["top"], b["right"], b["bottom"]], outline=(220, 0, 0), width=3)
    image.crop((b["left"] - 60, b["top"] - 60, b["right"] + 60, b["bottom"] + 60)).save(out)


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--overlay", help="write a crop with the measured border drawn on it")
    args = parser.parse_args()
    if SHEET.stat().st_size < 1024:
        sys.exit(f"{SHEET} is a Git LFS pointer; run git lfs pull first")
    result = measure()
    if args.overlay:
        overlay(result, args.overlay)
    print(json.dumps(result, indent=2))


if __name__ == "__main__":
    main()
