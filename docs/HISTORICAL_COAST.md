# Flying the long Gemini IV coast

In **Operations → Missions**, choose **Full flight**. The duration selector sets when the guide asks you to prepare for retrofire.

| Preset | After spacecraft separation |
| --- | --- |
| Practice | Begin retro preparation straight away. Use manual retrofire. |
| One orbit | Wait 90 simulation minutes from separation, then begin retro preparation. |
| Historical | Configure electrical power, then coast to five minutes before the Gemini IV retrofire time. |

**Historical** uses the mission's ignition target of GET 97:40:00.7, rounded to 97:40:01 on the display. The exercise uses the simulator's propagated trajectory and crew inputs. It does not reproduce every intermediate manoeuvre or guarantee a particular landing point.

## From launch to entry

1. Follow the normal power and launch checklists, wait for thrust decay and press **SEP SPCFT**. Verify spacecraft separation.
2. Follow **Long coast · Preserve power**. Leave both adapter sections, all six stacks and all three squib batteries on. Turn **BUS TIE 1** on. Turn **MAIN BATT 1–4** off, then switch off OAMS and both RCS **control power** switches, the platform and the computer. The checklist points to each outstanding setting. Leave the UHF receiver on for mission radio.
3. When the checklist shows the coast, press **F4** or open **Operations → Missions**, select **Retro preparation** under **Event warp** and press **Fly to event**. The displayed countdown uses simulation time. Speed can reach 1,000× in passive coast. At that rate a 97-hour interval takes nearly six real minutes. Actual time depends on performance, enabled systems and interruptions.
4. **F4** or **Cancel warp** stops a run. A crew command, fault, phase transition or checklist change can stop it too. You can select an earlier radio or tracking event, review it at normal speed and resume the coast. A saved flight retains the planned duration and current checklist position. Loading it leaves acceleration off.
5. Around GET **97:35:01** the guide returns to retro preparation. Turn all four main batteries on and verify Main Bus power **before** removing the adapter supply. Leave the tie on. The guide restores attitude controls and platform setup, then calls for alignment, squibs and separations. Use **ARM AUTO RETRO** for timed ignition when properly configured. The **Readiness** page reports the effective circuit and any remaining crew checks.

### Joining from the Orbit sortie

Open **Operations → Missions**, select **Historical retro preparation** under **Event warp**, then choose **Show long-coast power checklist**. This joins the retro preparation guide in the existing orbit. It leaves all switches unchanged. Finish the indicated power checks, then use F4 or select **Retro preparation** in the event picker. After preparation, use the full flight guide to follow ignition and entry. The direct Orbit start has synthetic separation history.

## Why these checks matter

The electrical model in [electrical.json](../assets/data/spacecraft/electrical.json) gives the three squib batteries 45 Ah in total. Its estimated 0.5 A sequencer load alone would consume about 49 Ah over this coast. The tie supplies the first squib bus from the main bus and allows the common control bus to draw through the existing diode path. The six adapter batteries carry the orbital loads. Reserving the four main batteries protects entry power. The application neither replenishes batteries nor changes their modeled capacity.

This configuration is an operating strategy for the simulation. Its switch order and the event warp's six-hour preparation threshold are training choices. The checks do not guarantee reserve on a previously depleted vehicle. A long automatic-ignition jump from retro preparation is unavailable because the adapter supply may already be disconnected. Complete the long coast before arming retro power. For the underlying command and timing model see [Physics](PHYSICS.md) and [Mission procedure testing](MISSION_PROCEDURE_TESTING.md).
