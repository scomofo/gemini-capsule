# Orbital lab

Open **Operations** (F3 on desktop), select **Orbital lab**, choose a flight and press **Start**. Each exercise begins at the manoeuvre or decision. A flight lasts about one to three minutes. The instrument shows lab time, active controls, the next objective and the result.

These are independent training scenarios. The capsule stays at its existing point in Gemini IV while the exercise runs. **Pause** holds the exercise. Leaving the lab pauses it, closes any crew connection and releases the capsule clock if the lab paused it. Return and press **Resume** to continue. **Reset** and changing exercises ask before replacing an attempt in progress. Exercises stay in memory for the session and are outside the cockpit save file.

## Flying solo or with a second crew member

Any button works by pointing or clicking. Lit switches are on. For shared keyboard play, the commander uses the top row **1 2 3 4 5** and the pilot uses **6 7 8 9 0 −**, matching their respective rows from left to right. Only the visible slots are active. Commands are individual presses. The controls change after capture and separation. Solo players use both rows.

For a two-device flight, use two copies of the same build on a **trusted private network**.

1. The commander selects the flight, opens **Crew link**, chooses the computer's private IPv4 address and presses **Host as commander**.
2. The pilot opens **Crew link** and enters the displayed IP address and six-digit code. **Keypad** provides number entry on the tablet. Select **Host IP** or **Code** to change fields. Press **Join as pilot**.
3. Once both stations show a link, the commander presses **Start** or **Resume**. The commander controls time and the first row. The pilot controls the second row. The pilot sees a copy of the commander's lab instruments. Local cockpit controls, saves, audio and microphone input are outside the link.
4. **Disconnect** ends the link. After a dropped connection the commander's exercise pauses. The commander can continue locally or host again.

The host opens one listener on the selected address, TCP port 48267. For two instances on one machine select `127.0.0.1`. A device on another machine needs a private address reachable from that machine. The link is unencrypted. The invitation code helps pair the seats and provides no protection against eavesdropping. Keep the port off public networks. No relay, account, discovery service or port forwarding is needed. A wrong code closes the session. Host again to get a fresh code.

## Flight cards

| Flight | How to fly |
| --- | --- |
| Gemini III · Orbit change | Ask the pilot for **Review**. Use the negative increments to plan about −16.5 m/s. Check the predicted apogee against 169 ± 4 km. Have the pilot **Arm**, then **Execute**. Changing the plan disarms the engine. Watch the 12-second coast to perigee. |
| Gemini IV · First US EVA | **Open**, **Pay out**, **Exit**. The pilot drifts outward. Use **Out** or **In** to change speed, **Brake** near the 3.8 m camera zone, then **Photo** when the ring turns green. **Reel in**, slow at the hatch, **Enter** and **Shut**. The line changes colour under tension. |
| Gemini V · Eight days | Start **Science** and keep **Cells** enabled. The supply pressure falls sharply on day one. Try switching the **Heater** on below 50% and off above 78%. Select **Economy** after securing four days of data. Heating and experiments compete for battery power. Each day takes ten seconds. |
| Gemini VI-A / VII · Rendezvous | Acquire **Radar**, then use **Centre** or pilot translation pulses. The target is already closing. The commander can adjust the rate with **Close** and **Brake**. Select **Match** at 2–4 m. Hold for five seconds with less than 0.5 m lateral error and less than 0.10 m/s relative speed. Crossing 1 m ends the attempt. |
| Gemini VIII · Docking and roll | **Radar**, **Centre**, **Latch**. Keep the mark within 0.16 m of centre, lateral speed at or below 0.12 m/s and closure between 0.02 and 0.20 m/s. Once docked, observe the coupled roll response. On uncommanded roll, **Undock**, **Isolate** OAMS and use **RCS stop**. For normal dock and separation practice turn **Fault** off before contact. |
| Gemini XI · High orbit | With Agena already attached, raise apogee to 1,374 ± 12 km. Try +284 m/s, then **Arm** and **Execute**. Coast to perigee and reverse the burn to reach 297 ± 12 km. Check the remaining impulse budget. |
| Gemini XII · Worksite EVA | **Open**, **Pay out**, **Exit**. Use **Next grip** five times, waiting a second for each move. At the worksite the commander selects **Secure** and the pilot selects **Fasten**. **Unclip** and use **Back grip** five times. **Enter** and **Shut** before suit reserve runs out. |

The radar's white mark is the target relative to your vehicle. Pulse toward it to centre it. A manual pulse disengages **Centre**. The amber line projects three seconds of lateral drift, limited at the edge of the display. **Axial** is distance along the approach axis. Positive closing rate means the distance is decreasing. **Match** cancels relative velocity using the remaining impulse budget. It does not maintain position automatically.

## Historical basis and model boundaries

The mission events follow the programme history in NASA SP-4203, *On the Shoulders of Titans*, and the mission context in NASA SP-138, *Gemini Summary Conference*. See [reference sources](REFERENCE_SOURCES.md). The dates identify events or flights. The objectives, parameter values, switches, role assignments, thresholds, timing and order of actions are training choices. They should not be read as flight telemetry or spacecraft procedures. Crewed orbit change, the US spacewalk, fuel cell oxygen pressure trouble, rendezvous without docking, Gemini VIII's runaway thruster, the Agena high orbit and restrained EVA work are the historical anchors.

- The model runs in 0.02 s steps independently of the capsule. Host time is authoritative in linked play. The pilot receives snapshots at about 10 Hz and sends button presses for the current exercise and stage. A link carries scalar JSON data with bounded packet sizes. The pilot never sends spacecraft state.
- The orbit plot exaggerates altitude. A tangential impulse at perigee changes apogee by the two-body vis-viva equation. The marker follows Kepler's equation during each accelerated revolution. The model omits finite burn duration, perturbations and intermediate targeting.
- Terminal approach uses the linear Hill–Clohessy–Wiltshire equations about a circular reference orbit with midpoint integration. Controls consume a finite Δv budget. Capture is inelastic. After capture the model follows a single roll axis. The assumed combined roll inertia is 2.8 times the capsule value. On separation the angular rate is continuous and the same disturbance torque produces greater angular acceleration. The 18°/s² free-capsule disturbance, 65°/s² recovery authority and 240°/s loss threshold are illustrative.
- Gemini IV uses a straight outbound track, limited hand-jet impulses and a tension-only spring and damper with a hard extension stop. Gemini XII uses discrete handhold transfers, line reach and a work restraint. The displayed slack, astronaut, worksite geometry, suit reserves and procedures are schematic.
- Gemini V integrates a simplified battery balance using pressure-dependent supply and selectable loads. The heater is an exercise control. The graph and four-day experiment quota illustrate resource tradeoffs.
