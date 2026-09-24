#!/usr/bin/env python3
"""Stations and outer mould line from SEDR 300 Vol. I Fig. 2-4 (Stations Diagram).

Fig. 2-4 (PDF page 23, p. 2-6) is a left-side profile of the spacecraft with
leader lines to labelled Z stations (inches, increasing toward the nose). It
is a diagram, not a scale drawing:
  * the station leaders scatter up to ~2 in about a straight line;
  * Z103.44 and Z108.00 point at almost the same corner;
  * its vertical scale (the 90 in heat shield) is ~6 % smaller than its
    horizontal station scale.
So stations are fitted from the cabin-region leaders, radii are calibrated
on the heat shield's sourced 90.00 in diameter (52-00103 Rev B), and the
result carries about +/-2 in (5 cm) along the axis and +/-3 cm in radius.

No panel station is on the figure. What it gives the crew station is:
  * the window station, Z149.15 (leader into the hatch window outline);
  * the conical outer mould line (OML), which bounds the pressure vessel
    and everything inside it.
The cabin frame (CabinDatum: origin on the axis at the eye station, -Z toward
the nose) is registered two independent ways, reported below: the model's
aft bulkhead at the start of the cone (Z108.00), and the model's window
reference at Z149.15.

Usage: python3 tools/measure_sedr_stations.py [--overlay OUT.png]
Needs Pillow, NumPy, pdftoppm and the PDF pulled from LFS.
"""
import argparse
import json
import pathlib
import subprocess
import sys
import tempfile

PDF = pathlib.Path("reference/FAM/SEDR300-VOL1.pdf")
PAGE = 23
DPI = 300
HEAT_SHIELD_DIA_IN = 90.00

# Leader-line x positions (300 dpi page px), read as the darkest column in
# a band below (or above) the drawing. The bent leaders of Z16.37 and Z70.00
# are omitted.
CABIN_LEADERS = {103.44: 1047.5, 108.00: 1053.0, 132.50: 1259.0,
                 149.15: 1401.0, 160.20: 1474.5, 173.97: 1591.5}
# Heat shield base, top and bottom outline rows at Z104.50 (column 1057).
HEAT_SHIELD_ROWS = (669, 1335)
# The OML is sampled on the cone between the cone's aft end and the R&R
# joint, avoiding the columns the Z149.15/Z173.97 leaders cross.
OML_STATIONS = [110.0, 115.0, 120.0, 125.0, 130.0, 135.0, 140.0, 145.0, 155.0, 160.0, 165.0, 170.0]
OML_ROWS = (640, 1420)

# CabinDatum values the registration uses (src/cabin/cabin_datum.gd).
MODEL_AFT_Z = 0.70
MODEL_WINDOW_Z = -0.3319  # hatch_centre_cmd.z + tilted window_offset_along


def _render():
    out = pathlib.Path(tempfile.mkdtemp()) / "fig24"
    subprocess.run(["pdftoppm", "-r", str(DPI), "-f", str(PAGE), "-l", str(PAGE), "-png",
                    str(PDF), str(out)], check=True)
    return next(out.parent.glob("fig24*.png"))


def measure(page_png):
    import numpy as np
    from PIL import Image

    dark = np.asarray(Image.open(page_png).convert("L")) < 128
    z = np.array(list(CABIN_LEADERS))
    x = np.array(list(CABIN_LEADERS.values()))
    px_per_in, x0 = np.polyfit(z, x, 1)
    residual_in = (x - (px_per_in * z + x0)) / px_per_in
    vertical_px_per_in = (HEAT_SHIELD_ROWS[1] - HEAT_SHIELD_ROWS[0]) / HEAT_SHIELD_DIA_IN
    radii = {}
    for station in OML_STATIONS:
        col = int(round(px_per_in * station + x0))
        rows = np.where(dark[OML_ROWS[0]:OML_ROWS[1], col - 1:col + 2].any(axis=1))[0]
        radii[station] = (rows.max() - rows.min()) / 2 / vertical_px_per_in * 0.0254
    s = np.array(list(radii))
    r = np.array(list(radii.values()))
    slope, r0 = np.polyfit(s - 110.0, r, 1)
    eye_from_aft = 108.00 + MODEL_AFT_Z / 0.0254
    eye_from_window = 149.15 + MODEL_WINDOW_Z / 0.0254
    return {
        "source": f"{PDF} page {PAGE} (Fig. 2-4, p. 2-6)",
        "station_px_per_in": round(float(px_per_in), 3),
        "station_residual_in": {str(k): round(float(v), 2) for k, v in zip(z, residual_in)},
        "vertical_px_per_in": round(float(vertical_px_per_in), 3),
        "oml_radius_m": {str(k): round(float(v), 3) for k, v in radii.items()},
        "oml_fit": {"radius_at_z110_m": round(float(r0), 3), "dr_per_in_m": round(float(-slope), 5),
                    "half_angle_deg": round(float(np.degrees(np.arctan(-slope / 0.0254))), 1)},
        "eye_station": {"aft_bulkhead_at_z108": round(eye_from_aft, 2),
                        "window_at_z149_15": round(eye_from_window, 2),
                        "adopted": round((eye_from_aft + eye_from_window) / 2, 1)},
    }


def overlay(page_png, result, out):
    from PIL import Image, ImageDraw

    image = Image.open(page_png).convert("RGB")
    draw = ImageDraw.Draw(image)
    a = result["station_px_per_in"]
    x0 = next(iter(CABIN_LEADERS.values())) - a * next(iter(CABIN_LEADERS))
    vpi = result["vertical_px_per_in"]
    centre = sum(HEAT_SHIELD_ROWS) / 2
    for station, radius in result["oml_radius_m"].items():
        x = a * float(station) + x0
        half = radius / 0.0254 * vpi
        draw.line([(x, centre - half), (x, centre + half)], fill=(220, 0, 0), width=3)
    image.crop((900, 500, 1800, 1500)).save(out)


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--overlay", help="write a crop with the sampled OML radii drawn on it")
    args = parser.parse_args()
    if PDF.stat().st_size < 1024:
        sys.exit(f"{PDF} is a Git LFS pointer; run git lfs pull first")
    page = _render()
    result = measure(page)
    if args.overlay:
        overlay(page, result, args.overlay)
    print(json.dumps(result, indent=2))


if __name__ == "__main__":
    main()
