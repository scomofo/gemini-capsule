# Tracking and return planning

Open **Tracking** in the operations console. Ground elapsed time (GET) continues while the page is open. The controls on this page change only the map and its forecasts.

- **Follow** centres longitude on the capsule. At higher zoom it tracks latitude too. Drag to pan. Select a point to measure surface range from Gemini and the recovery reference, then use **+** to zoom in on that point. **Reset view** clears the pin.
- **Coverage** shows the next network acquisition (AOS), loss (LOS), sunrise and sunset as countdowns. Use the arrows to inspect a particular station and **Locate station** to centre its footprint. Stations can overlap. A handover between them keeps the network in view. Reception still depends on UHF availability and radio blackout.
- **Landing planner** lets you vary the delay to ignition, pitch and yaw relative to the commanded retro attitude and the entry lift profile. The amber path starts at the trial firing point. **Centre on projection** shows the estimated landing area. GETs in this panel are absolute times. The delay is relative to each new live solution. No setting schedules a real burn.
- **Gemini IV reference** overlays a violet reference revolution. Choose one of four historical navigation updates.

The white trace records recent positions while Tracking is visible. Solid mint projects one orbit without thrust. Dashed mint shows the following orbit. Blue rings show station horizons at the current radius and elevation mask. The gold line separates day and night at the surface. Sunrise at spacecraft altitude can occur before the ground beneath Gemini is illuminated.

## Calculation and limits

The map uses the project's NASA Blue Marble June texture with geodetic latitude and longitude. A separate worker propagates a copy of the current inertial state with the simulation's RK4 gravity and J2 settings. Earth rotation and sunlight use the mission Julian date. The contact and shadow forecast covers up to two periods of passive orbital flight. Samples are 12 seconds apart with bisection for network and eclipse transitions. Very brief grazing passes can fall between samples. Station locations and the 5° mask in `assets/data/missions/gemini_4/comms.json` are approximate. Eclipse timing uses the solar centre and the spherical Earth limb, near the midpoint of the rendered solar disc transition.

Trial burns assume four nominal motors. The planner uses the mission ignition order, motor thrust, propellant flow and remaining mass. It approximates each firing with a single impulse at mid-burn and holds the initial attitude inertially. While the motors burn the estimate is suspended. After burnout the planner uses the measured state vector, so errors in the actual firing now affect the estimate. Landing solutions also pause above 10× to avoid displaying a stale ignition time.

The descent model uses the rotating atmosphere, US76 density table, reentry mass and analytic trim from the flight model. Lift up and lift down keep lift in the vertical plane. Rolling averages vertical lift to zero from 400,000 to 100,000 feet, following the profile described in the Gemini IV Mission Report MSC-G-R-65-3 §§4.3 and 5.1.4. The planner assumes crew drogue and PARA actions near 15,240 and 3,230 m until the actual events occur. Deployment delays, reefing and opening areas come from the mission and spacecraft configuration. The simulator still requires crew actions.

A forecast omits wind, attitude transients, off-axis bank steering and future hardware faults. It stops after 7,000 seconds without surface contact. Peak g describes only the remaining modeled path. A surface crossing can be over land. **REF** is the approximate mission recovery reference in `mission.json`. The practice orbit and direct start use different initial states, so the same plan can produce very different distances from REF.

## Historical overlay

The [NASA Gemini IV technical air-to-ground transcript](https://www.nasa.gov/wp-content/uploads/2026/01/gt04-tec.pdf) records these onboard map updates. Times of the ascending nodes come from the radio exchanges. Their dates follow from launch UTC and the GET of each call.

| June 1965 | Ascending node (GMT) | Longitude | CAPCOM GET | Printed page |
| --- | --- | --- | --- | --- |
| 3 | 16:34 | 157° W | 01:36:30 | 14 |
| 4 | 05:53 | 3° W | 14:14:54 | 103 |
| 5 | 23:18 | 82° E | 55:07:48 | 255 |
| 7 | 12:10 | 124° W | 91:33:19 | 342 |

The overlay reconstructs a circular orbit through the selected point using the mean insertion altitude and inclination in `mission.json`. Only the crossing is a historical fix. The rest of the line is a reconstruction.
