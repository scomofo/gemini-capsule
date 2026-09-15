# SC-4 oxygen routing and recovery controls

This pass connects O2 HI RATE, its overhead RECOCK handle, EMERG 10.6K DROGUE
and PARA JETT to modeled consequences. The inventory is now 106 entries:
91 crew inputs and 15 displays. The rightmost overhead ring replaces existing
passive geometry at the same provisional position.

## Oxygen valve, relays and fan

`environmental_control.gd` owns the mechanical valve and relay state. It runs
before SequenceControl within the command-system stage, in both the main scene
and headless SimRuntime. SequenceControl only renders its sequence indication;
it no longer maintains an independent O2 selection latch.

| Crew action or condition | Modeled result | Source |
|---|---|---|
| Powered O2 HI RATE press | High-rate valve opens; normal suit recirculation closes. The mechanical latch retains this routing without continued solenoid power. | FAM VI 6-27–29, 6-41–43 |
| High rate before TR−5 | Non-latching K7-3 fan disconnect follows valve-open status and Common Control power. Green remains inhibited. | SC-3/4 Fig. 6-8 sheet 1, VI 6-14; VI 6-28 |
| Powered TR−5 mode transfer | The mode relay latches. An already-open valve sets the equipment-disconnect/confirmation latches without another press. | Fig. 4-5, IV 4-14–15; Fig. 6-8, VI 6-14 |
| RECOCK pull, including without power | Mechanical cable closes high-rate supply and restores normal recirculation. | VI 6-29, 6-41 |
| RECOCK held with Common Control power | Electrical reset contact clears the equipment-disconnect/confirmation latches. Restoring power while still holding the handle also resets them. | Fig. 4-5, IV 4-14–15 |
| RECOCK without Common Control after TR−5 | Valve returns to normal, but electrical latches persist. With MAIN lamp power, green can remain on until a powered reset. | Fig. 4-5, IV 4-14–15 |
| Equipment-disconnect contact opens | Existing aggregate suit-fan load, its current draw and fan audio turn off. Crew breaker position is unchanged. | IV 4-15; VI 6-37 |

MAIN powers the telelight, while Common Control powers its control/reset
circuit. They are separate supplies. The individual O2 HI RATE and TR−5
breakers remain unlocated/unmodelled; neither is replaced by the generic
CbSequencer. Separate cabin fans, coolant controls and low-pressure automatic
initiation are not modeled.

An open valve publishes **nominal oxygen demand**, 0.08 lb/min per person,
0.16 lb/min total (0.00120958 kg/s). FAM VI 6-37/6-43 specifies a ±10%
per-person tolerance. This is not delivered flow or bottle depletion. The
primary and secondary systems share a manifold; HI RATE alone does not imply
that secondary storage is supplying it. Although the manual describes two
6.5-lb usable secondary bottles (VI 6-7), pressure, source arbitration,
reservoir depletion and thermal state require a further model. No unrelated
fuel-cell oxygen quantity is substituted.

Electrical loads support a data-defined inhibit contact. When that contact
changes, Electrical performs a zero-time solve to update load power/current
without consuming additional battery charge. This also makes a restored
open-valve checkpoint immediately show the correct fan state.

## Mechanical control and guided check

Fig. 3-5 sheet 4, III 3-24, identifies the rightmost overhead ring as
**O2 HI RATE RECOCK**. The operated part is the upper loop, not the lower fixed
cable mount. Its retained panel-local rest position is
(112.398, −105.435, 9) mm. The loop shape, six-sided tube and lower cable mount
retain the previous visual fit. Six millimetres of pull travel and its return
animation are presentation estimates, not measured hardware travel.

Click or wheel-up to pull; wheel-down releases. A fingertip crossing outward
from the panel is supported by the existing XR interaction contract. The
stationary touch volume covers the grip's full travel, so animation does not
release a fingertip that is still holding it. Withdrawal releases the handle.
Gaze text reads PULLED / RELEASED.
New headset acceptance is still required.

The **Oxygen high-rate check** is available through the C-key/wrist-menu
checklist cycle. It guides power setup, HI RATE selection, fan/routing checks
and mechanical RECOCK. The procedure runner has a corresponding `pull_control`
action; the guide observes the actual handle channel and highlights its target.
This is a simulator control checkout, not a historical flight checklist.

## Recovery controls

| Control | Modeled result | Boundary |
|---|---|---|
| EMERG 10.6K DROGUE | A powered, armed fresh press during reentry or drogue descent selects emergency main descent; cuts retained drogue drag; pilot event at 0.5 s and coarse main availability at 2.5 s. | FAM XII 12-7 / Fig. 12-4 (12-8). These delays run in parallel. Pilot-only drag, 50–70 ms R&R mechanics and detailed disreefing are not modeled. The 18.3-ft pilot does not borrow the 8.3-ft drogue's drag. |
| PARA JETT | After the accepted post-splashdown event, removes canopy drag and two-point suspension; clears carrying flags while retaining event history, landed state and original splashdown time. | FAM IV 4-59; XII 12-7 and 12-18. The runtime's landed guard enforces procedure; it is not a claimed historical water-contact electrical interlock. |

The emergency branch takes priority over a simultaneous normal deployment
command. Normal drogue/main phases remain unchanged. 40K/10.6K barostats remain
cues, not automatic deployment. Limiting emergency initiation to the two
implemented flight phases is a runtime capability boundary, not a historical
altitude interlock; earlier commands are consumed rather than queued for entry.

## Checkpoints and verification

Mission data version **7** includes the new ECS state owner and emergency
recovery semantics. Older mission snapshots are rejected explicitly; shipped
checkpoints are regenerated through the full crew-commanded mission. ECS
snapshots retain valve, mode and disconnect latches separately, plus input
history. Restoring a handle updates its contact, grip and cable without
emitting another crew activation.

Verification exercises actual installed controls, independent MAIN/Common
Control supplies, fan current/audio, TR−5 transfer, unpowered mechanical reset,
held-contact power restoration, pending/consumed input edges, malformed
checkpoint rejection, emergency timing/branch priority and canopy release.
Geometry checks retain both seated-eye sightlines, all overhead hardware
samples, the moving grip/shaft and closed/open hatch clearances. Desktop
verification does not establish headset reach or Quest performance.

Abort dynamics and flight-computer programs remain separate pending work.
The supplied manual omits Section VIII; this pass does not invent those laws.
