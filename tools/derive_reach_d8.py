#!/usr/bin/env python3
"""Derive the D8 shoulder-pivot reach bounds from the NASA RP-1024 reach tables.

Inputs are the values transcribed in
reference/incoming/sc4/cabin/reach/NASA-RP-1024-VOL1_arm-reach_evidence.txt;
the arithmetic is written out in docs/D8_REACH_DERIVATION.md.
"""

from __future__ import annotations

# Men's grasping reach, directly forward, cm from the seat reference vertical,
# for the horizontal planes bracketing seated shoulder height (Tables 6 and 7).
KENNEDY_FORWARD_CM = {
    "p5": (64.8, 66.5),
    "p50": (72.9, 72.4),
    "p95": (80.5, 80.0),
}
BACKREST_DEG_FROM_VERTICAL = 13.0      # 103 deg backrest, RP-1024 Table 20 basis
CM_PER_DEG_FORWARD = 1.02              # Table 20, direct forward
KNOB_ROTATION_LOSS_CM = 6.4            # RP-1024 Ch. V task reduction
LEVER_GRASP_LOSS_CM = 12.7
# Shoulder joint ahead of the back-of-shoulder plane: not in RP-1024, assumed.
PIVOT_DEPTH_M = (0.05, 0.10)
MODEL_REACH_M = 0.95                   # CabinDatum.reach [owner]
NEAREST_PANEL_M = {"CentreInstrumentPanel": 0.895, "LeftInstrumentPanel": 0.863}


def shoulder_plane_reach_m(percentile: str) -> float:
    """Lowest tabulated value at shoulder height plus the 90-degree-backrest shift."""
    if percentile == "p95":
        base = max(KENNEDY_FORWARD_CM[percentile])
    else:
        base = min(KENNEDY_FORWARD_CM[percentile])
    return (base + BACKREST_DEG_FROM_VERTICAL * CM_PER_DEG_FORWARD) / 100.0


def pivot_reach_bounds_m(percentile: str) -> tuple[float, float]:
    """Fixed-shoulder maximum grasp radius from the shoulder pivot: (low, high)."""
    plane = shoulder_plane_reach_m(percentile)
    return plane - PIVOT_DEPTH_M[1], plane - PIVOT_DEPTH_M[0]


def main() -> None:
    print("Fixed-shoulder maximum grasp radius from the shoulder pivot, m")
    for p in ("p5", "p50", "p95"):
        lo, hi = pivot_reach_bounds_m(p)
        print(
            f"  {p:>3}: plane {shoulder_plane_reach_m(p):.3f}  pivot {lo:.2f}-{hi:.2f}"
            f"  knob {lo - KNOB_ROTATION_LOSS_CM / 100:.2f}-{hi - KNOB_ROTATION_LOSS_CM / 100:.2f}"
            f"  lever {lo - LEVER_GRASP_LOSS_CM / 100:.2f}-{hi - LEVER_GRASP_LOSS_CM / 100:.2f}"
        )
    print(f"Model reach {MODEL_REACH_M:.2f} m; shoulder travel it implies beyond a fixed shoulder:")
    for p in ("p5", "p50", "p95"):
        lo, hi = pivot_reach_bounds_m(p)
        print(f"  {p:>3}: {MODEL_REACH_M - hi:.2f}-{MODEL_REACH_M - lo:.2f} m")
    for name, d in NEAREST_PANEL_M.items():
        print(f"  {name}: {d:.3f} m from the shoulder")


if __name__ == "__main__":
    main()
