# Owner decision 2026-09-11 — panel planes

**Decision:** graduate `CabinDatum.panels` centres and tilts for the six forward plates, overhead, and pedestal from `[estimated]` to `[owner]`.

**Not decided:** plate sizes; consoles; circuit-breaker panels; water panel; design eye; seat reference; hatch; window; pressure-vessel inner mould line. Those stay `[estimated]`.

**Numbers** (cabin frame: origin on the long axis at the command-pilot eye station; −Z nose; +Y hatch; +X right seat):

| Plate | centre x,y,z (m) | tilt_deg | toe_deg |
|---|---|---|---|
| LeftInstrumentPanel | −0.3302, 0.0406, −0.6858 | 16.0 | 0 |
| LeftSwitchPanel | −0.1905, −0.2286, −0.6350 | 16.0 | 0 |
| CentreInstrumentPanel | 0.0000, 0.0254, −0.7176 | 16.0 | 0 |
| RightSwitchPanel | 0.1905, −0.2286, −0.6350 | 16.0 | 0 |
| RightInstrumentPanel | 0.3302, 0.0406, −0.6858 | 16.0 | 0 |
| OverheadPanel | 0.0000, 0.4572, −0.3556 | 68.5 | 0 |
| Pedestal | 0.0000, −0.3810, −0.3810 | −52.0 | 0 |

Inch decode of those centres: ±13.00 / ±7.50 / 0 in X; +1.60 / −9.00 / +1.00 / +18.00 / −15.00 in Y; −27.00 / −25.00 / −28.25 / −14.00 / −15.00 in Z.

**Frame / composition:** Godot `panel_transform` is `Ry(toe) * Rx(tilt)`. These plates have toe 0, so owner `Rx * Ry` matches.

**What this is not:** a McDonnell printed dimension, Report 8635, or SEDR 300 installation geometry.

**What supersedes it:** any dimensioned crew-station / panel-installation drawing or Report 8635 page that supplies the same quantity.

**Reach:** the centre plate moved about 4.6 in farther from the eye station than the previous estimate. Do not raise `CabinDatum.reach` to hide a failed reach test.

**GEO_PANELS:** remains `blocked_source` in the M5A manifest. This decision is the runtime blockout datum only.
