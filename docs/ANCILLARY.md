# Gemini IV panel functions

Open **Systems** in the cockpit guide and clear the component selection to see the communications report. It lists energized beacons, the UHF route, HF deployment, transmitters, ground receipt, PCM tape motion and launch switch status. Guided and assisted modes also display a short response when you move a switch. Authentic mode suppresses those aids.

## Try a telemetry downlink

1. With main and DC-DC power available in orbit, put **STBY TM** at **OFF**, **T/M** at **R/T & AC** and **TAPE PLYBK** at **RESET**. Watch the PCM head advance and the acquisition aid turn on.
2. Change **CALIB** to mark the recording. Let the spacecraft fly for at least a minute so the tape holds several measurements.
3. Select **R/T & D/T**, then **CONT** on **TAPE PLYBK**. The head moves backwards at 22×. Watch the stored GET, altitude, speed, acceleration and calibration marks pass in reverse. Two minutes of tape take about 5.5 seconds to play.
4. **Ground receipt** indicates whether a station can receive the corresponding stream. Transmission can be enabled outside coverage. For automatic playback, use **CMD** while in range with delayed telemetry enabled. Return to **RESET** to resume recording over the tape.

This switch operates the digital telemetry tape. For crew voice recordings use **Flight Ops → Radio**. For a scrubber, pilot input log and CSV export use the [flight recorder](FLIGHT_RECORDER.md).

## Control reference

| Control | Effect in the simulator |
| --- | --- |
| **C-ADPT**, **C RNTY** | **CONT** powers the selected C-band beacon. **CMD** follows simulated station commands while the equipment interface is intact. Tracking requires a powered beacon, coverage and no blackout. |
| **ANT SEL** | Routes real-time and standby telemetry through the retro adapter whip or reentry stub. Select **RNTY** before jettison. R&R separation removes the stub. **LDG ATT** extends the descent and recovery antennas. |
| **RESC** | **W/O LT** or **ON** powers the rescue beacon after two-point suspension. **ON** also energizes the recovery light once **PARA JETT** has extended it. |
| **HF ANT** | **EXT** extends the orbital whip after booster separation. **OFF** stops motion. S/C 4 retains the orbital extension until retro section jettison. After splashdown, use **EXT** and **RET** for the recovery antenna. |
| **T/M** | Select real-time plus delayed transmission, automatic station control or real-time plus acquisition aid. The primary delayed transmitter and acquisition aid share the equipment antenna. |
| **STBY TM** | Routes the spare transmitter to **D/T** or **R/T** independently of the primary. **OFF** removes the spare. |
| **CALIB** | Changing the selection produces a short MA22 marker with the selected number, requiring converter power. |
| **TAPE PLYBK** | **RESET** releases playback, **CMD** follows station contact and **CONT** requests continuous reverse playback. A full tape stops recording. A rewound tape waits for the playback command to clear. Only recording overwrites data. |
| **SEC GUIDANCE** | With a powered BOOST CUTOFF feed and an attached booster, **IGS** latches backup guidance selection. Momentary **RGS** reselects primary guidance. Centre retains the selection. |
| **JETT FAIRING** | Open the cover and press after second-stage cutoff. Either powered BOOST-INSERT feed can latch nose fairing and scanner cover release. The timing is a crew procedure. An unpowered press produces a rejection. |

The main simulator checkpoint retains both antenna positions, the tape and head position, the calibration interval and launch latches. Older checkpoints without this section start with empty tape and default latches. Restoring switch positions is silent.

## Evidence and scope

The reference is **SEDR 300, Volume I**, in `reference/FAM/SEDR300-VOL1.pdf`.

- Section IV, pp. 4-12, 4-43, 4-45–46 and 4-52–53, describes BOOST-INSERT and BOOST CUTOFF supplies, the jettison relays and RGS/IGS selection. The model reports relay state and guidance selection. The scripted ascent, vehicle geometry, scanner operation and actual guidance laws are unchanged.
- Section IX, pp. 9-14–23, 9-32–33 and 9-78–79, describes antenna routing, beacon operation, separation losses and ground control. Station visibility outside blackout stands in for a DCS command. ANT SEL chooses which automatic C-band beacon is requested. There is no RF link budget, ground interrogation protocol or automatic transmitter-failure detection. The model uses the existing main and common-control buses and assumes unrepresented breakers are closed. It adds no estimated electrical current. Historical voice playback and existing UHF audio controls remain independent.
- The orbital HF extension uses the approximate one-minute crew procedure. The recovery whip uses 25 seconds out and 40 seconds in. The manual describes a PST LDG position for S/C 4 while the cockpit model has RET, OFF and EXT. The recovery mapping follows the displayed labels as a training approximation.
- Section X, pp. 10-37–38 and 10-56–58, describes MA22, four hours of PCM recording capacity and reverse readout at 22 times record speed. The simulator stores representative ten-second measurement blocks and uses a one-second calibration marker. It omits bit encoding, exact sensor calibration voltages and tape mechanics. The model treats loss of the equipment interface as loss of delayed data service.
- **OAMS REG** remains position-only because its system behavior lacks a verified source.
