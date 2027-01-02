# Gemini flight operations

Open **Ops [F3]** in the cockpit guide or **Flight Ops** on the wrist menu. **Cockpit**, **Esc** or **F3** returns to the spacecraft. Flight time continues while you browse. Use **Pause** or **P** to take a closer look. In the orbital lab, **Start** takes over the clock for an independent exercise.

In VR, aim the right controller at the tablet, press the trigger to select and use the right stick to scroll. With optical tracking, point with the right hand, pinch to select and use **Page up** or **Page down**. If the tablet loses both pointing methods it returns to the cockpit after four seconds. The menu blocks interaction with the switches behind it.

## Three short flights to try

1. **Watch a sunrise.** Start in the practice orbit. On **Tracking**, look for the upcoming sunrise and the gold day/night boundary. Open **Missions**, select **Sunrise** under **Event warp** and choose **Fly to event**. Watch the countdown and the clock return to 1×. **F4** cancels a run at any time.
2. **Diagnose an inhibited burn.** Choose **Missions → Retrofire** and confirm. Set RETRO SQUIB 3 to SAFE. Open **Readiness**, select **Locate** and restore the switch to ARM. Lift the MAN FIRE RETRO guard and press the button. Check the countdown to JETT RETRO. For a different outcome, arm a motor fault in **Emergencies** before firing.
3. **Practise a docking.** Open **Orbital lab**, choose **Gemini VIII** and select **Start**. Use both rows yourself or give a crewmate the second row. See the [flight cards and two-device setup](ORBITAL_LAB.md).

![Gemini IV practice orbit, station coverage, estimated landing and time until sunrise](images/operations/tracking.png)

## Mission selection and time

**Missions** offers a full pad-to-splashdown Gemini IV flight, launch practice, orbit practice, retrofire, entry and a first-flight lesson. Read the objectives and key controls before confirming a replacement. **Save now** writes the manual slot. Select **Keep current flight** to cancel.

- **Practice** guides the crew directly to retro preparation after separation.
- **One orbit** adds a 90-minute coast.
- **Historical** targets the published retrofire time at GET 97:40:00.7. Follow the [long-coast power checklist](HISTORICAL_COAST.md) to keep the sequencer supplied and protect entry batteries. The simulator propagates your spacecraft throughout the coast. Intervening historical manoeuvres are outside this preset.

GET is Ground Elapsed Time. The guide highlights the current phase and shows the next crew action. Fixed waits count down in simulation time. Altitude and blackout indications track observed descent or heating. Changing time rate does not change a predicted time into a scheduled event.

**F4** heads for planned retro preparation when a longer coast is due. Otherwise it selects the next available orbital event. Choose a specific contact, recording, Sun crossing, retro preparation or armed automatic firing in **Missions**. The clock slows as the event approaches. A new command, fault, phase change, changed checklist step or pause returns control to the crew. Warp never operates a switch. Outside orbital coast, F4 also toggles the regular checklist speed-up for eligible passive waits, including re-entry and blackout.

**Resume flight** lists the manual slot, the last active session and seven phase checkpoints when present. The session slot updates about every 45 real seconds during active flight and at a normal window or wrist-menu quit. A fresh, untouched practice session leaves the previous session intact. **F5** and **F9** still access the separate manual slot. A restored event warp returns at 1×. To resume a flight from a prior version, the simulator can infer the guide from its phase and control state.

## Readiness and navigation

**Readiness** checks the live flight phase from pad power to chute release. **INHIBITED** indicates a missing command condition. **HOLD** marks a crew procedure, including a cue or an altitude check. A live control can still fire during a hold. **READY** means the listed conditions pass. **Locate** points to the first relevant control without operating it. The retrofire view distinguishes timer arming from the manual path.

**Tracking** combines telemetry, coverage, recent positions, two predicted orbits and a landing planner. Try changing ignition delay, pitch, yaw or lift. The trial changes only the forecast. Historical overlays use four published Gemini IV crossings. Read [Tracking and return planning](TRACKING.md) for sources, assumptions and limitations.

## Voice and telemetry

- **Radio** searches 26 historical recordings by subject, recording identifier, source, phase or text from 399 selected transcript exchanges. Choose a recording and drag the position slider, or play an individual time-stamped line. Manual playback does not change GET. The **Play at mission time** switch controls automatic historical passes.
- **Simulated CAPCOM** provides optional training calls from current telemetry and command feedback. It needs a powered receiver, ground coverage and 1×. It stays silent in blackout, during other transmissions and in Authentic mode. Text works offline. Optional speech requires an available English system voice. The last 20 calls are available below the archive.
- The guide's **Audio** page still provides the nine action-linked clips, subtitles and last-call replay. Recorded Gemini IV speech illustrates events. It cannot confirm the result of your current command.
- The **Systems** report includes beacon, antenna, downlink, calibration, fairing and guidance selector states. **TAPE PLYBK** operates the spacecraft PCM telemetry tape. See [panel functions](ANCILLARY.md).

## Emergency training

Select one exercise at a time. Arm it before its trigger phase or use the corresponding start in **Missions**. **Training** shows a recovery action. **Operational** shows a symptom and lets you reveal the procedure. **Expert** uses Authentic mode during the fault. The prior assistance mode returns when the exercise ends. **Surprise** selects an orbital problem. The original three guided procedures remain in the cockpit guide.

| Exercise | What to observe |
| --- | --- |
| UHF 1 loss | A powered primary receiver stops passing calls. Verify the alternate receiver. |
| Computer halt | Start the computer before the failure. Cycle power and restart it to recover the running indication. |
| Platform loss | Start with a valid reference. Cage, reset and restore BEF. |
| Stuck thruster | Begin in RATE CMD. Centre the controls, select DIRECT and restore RATE CMD. |
| ACME overload | Wait for the breaker trip. Reset the breaker and verify restored power. |
| Cabin leak | Observe falling simulated pressure, use high-rate oxygen and recock the valve. |
| Motor 3 misfire or half thrust | Compare measured velocity change against the nominal band. Check the changed orbit and jettison at the cue. |
| Drogue circuit failure | The primary path fails below 15,240 m. Use the emergency path at the 10.6K indication. |
| Launch abort | At or after GET 120 s, the booster shuts down. Check the four motor arms, BOOST-INSERT and squib power. Move the gated handle to ABORT. Confirm separation and the jettison cue. |

These are simplified training cases. The computer case draws on Gemini IV history. Ending a drill clears the injected condition. A completed burn, separation or deployment remains part of the flight. Use a saved checkpoint to fly the event again.

## Review and comfort

The [flight recorder](FLIGHT_RECORDER.md) provides a synchronized event log, telemetry plots, replay, comparisons, best landed scores, confirmed retry before a rejected input and CSV export. It records capsule flights locally. The [orbital lab](ORBITAL_LAB.md) has separate objectives, instruments and scoring for seven mission exercises. Its optional crew link is unencrypted and intended for a trusted private network.

**Experience** stores independent effects, cabin, radio, vibration, desktop camera and visual levels on this device. Switches can sound from their cockpit positions. Radio transitions, power relays, ventilation, acceleration and deployment use simulated effects. Camera motion defaults to zero and never moves an XR camera. See [cabin presentation](CABIN_EFFECTS.md) for instrument power response, daylight, glass and canopy behaviour.

![Gemini VIII exercise showing the command pilot and pilot seats at radar acquisition](images/operations/docking.png)

## Verification

Use Godot 4.4.1 after project import. The following check clicks through all pages, exercises the pause and lab clocks, verifies input isolation and starts a one-orbit flight. Remove `--headless` to capture screenshots with a display.

```sh
godot --headless --xr-mode off --path . tools/operations_acceptance.tscn -- screenshots
```

The GUT suites include operations, the tablet, emergency circuits, historical power setup, tracking, recording, ancillary switches, cabin effects and cooperative exercises. See [VR acceptance](VR_ACCEPTANCE.md) for the separate hardware pass.
