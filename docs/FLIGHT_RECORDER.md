# Flight recorder

Open **Ops [F3] → Recorder** or **Flight Ops → Recorder** on the wrist menu. Recording starts automatically with the flight, including when the recorder is hidden. The recorder is a training aid. The cockpit's [TAPE PLYBK switch](ANCILLARY.md) controls a separate simulated spacecraft telemetry recorder.

## Review a flight

- Drag the slider or select a point on a trace. **Play** runs forward from the cursor. Choose 1×, 10×, 100× or 1000× replay and zoom to two minutes or thirty seconds. **Live** returns to the current flight.
- The spacecraft continues flying during review. Scrubbing, changing replay speed and selecting a saved recording affect only the display. Use the simulator's pause control to hold the live flight if necessary.
- **Previous** and **Next** step through controls and events, including events at identical timestamps. **Rejections** jumps to the next red marker, showing the rejected command, the blocker when known and the missing confirmation.
- **Retry before press** asks for confirmation before replacing the live flight. It restores the pre-command spacecraft, controls, guide and training state at 1×, then starts a new recording. A raised guard stays raised. Your manual save remains separate.
- Choose a previous recording on the left and a second attempt under **Compare with…**. The coloured and grey traces share an elapsed-time axis and a common scale per measurement. The displayed difference is the selected value minus the comparison value at the same elapsed time. A blank difference means the comparison has ended.

The plot follows altitude, inertial speed, acceleration in g and combined OAMS plus RCS propellant. The horizontal axis is elapsed simulated time since the start of that attempt. Ground elapsed time (GET) appears in the header. This keeps the pad countdown and flight in order when liftoff resets GET. The display uses the latest sample at or before the cursor. Replay shows recorded measurements and events without issuing commands or reconstructing a 3D cockpit.

## Local history and export

**Save live recording** writes the current live attempt. The app also saves it at splashdown, parachute release, flight replacement and normal exit. Short idle starts under five simulated seconds are skipped. Loading a checkpoint begins another attempt. The history keeps the eight latest recordings plus the highest-scoring landed attempt for each starting phase. The score comes from the simulator's flight evaluation.

**Export CSV** saves the selected attempt. **Open folder** shows the files beside the manual checkpoint. Recording names end in `.recorder-<id>.gfr`, with `.csv` for exported data. Each CSV contains time-ordered telemetry and event rows followed by a summary. It includes elapsed seconds, GET, phase, command channel, raw input value, description, metres, metres per second, g and kilograms. Re-exporting the same attempt updates its CSV. CSV files are independent of history cleanup.

## Resolution and limits

- Timestamped inputs come from changes on the control bus. The recorder also tracks covers, mission events, phase changes, blackout transitions and fault changes. A rejected press requires an explicit command confirmation that the owning system did not supply on its next step. These markers cannot diagnose every procedural mistake.
- A retry checkpoint is retained for each of the latest 16 rejected presses in an attempt. Older markers remain reviewable. A checkpoint must pass the simulator's normal validation before it can replace a flight.
- Normal sampling is every 0.2 simulated seconds. Accelerated orbital coast uses 15 seconds, with extra samples at discrete inputs and events. At 48,000 samples the recorder retains alternate samples to bound memory use. It tracks peak g independently. At 120,000 events the oldest 30,000 are dropped, and the summary reports the omission.
- The local archive contains checkpoint data for retry. Playback and CSV export never send it to another service.
