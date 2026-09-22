# MAIN BATTERY TEST load model

Priority 4 follow-up to external power and reverse-current protection.

MAIN BATTERY TEST now connects the selected battery to a shared resistive load,
separate from the Main Bus. BT indication reports loaded terminal voltage and
load current; current consumes battery charge. Switching the meter away from BT
changes indication without removing the load. OFF and ON remove that battery
from the test path; ON reconnects it to the Main Bus.

## Evidence and estimate

[SEDR 300 Volume I](https://www.ibiblio.org/apollo/Documents/GeminiManualVol1.pdf),
Fig. 5-4, S/C 3 and 4 (printed 5-6), shows the common TEST wiring, resistor and
shunt. Printed 5-15–19 describes individual MAIN TEST/BT current and voltage
indication and the S/C 4 0–20 A ammeter. The drawing does not give the load's
resistance. **The configured 3 ohms is a simulator tuning choice, not historical
calibration.** With the existing estimated 0.05 ohm battery resistance and 29.3 V
open circuit, one full battery supplies approximately 9.61 A. Meter range does
not establish test resistance or impose an electrical current limiter.

`electrical.json` records this distinction in `battery_test._status`, `_source`
and `_note`. Replace `load_ohm` when an applicable source establishes its value.
No electrical setting or fictional cockpit control is added for calibration.

## Circuit and state

The solver computes the common test-node voltage from parallel selected battery
conductances and the single load resistance. Multiple TEST contacts therefore
share one load, rather than multiplying independent test loads or arbitrarily
choosing the first battery. Individual source currents sum to load current.
Negative current is possible between unequal unprotected main batteries; the
existing primary-battery accounting does not replenish their usable capacity.

Telemetry: `elec.test.selected`, `.volts`, `.amps`, `.watts`, `.model_valid`.
`model_valid` means the configured resistance is finite and positive, not that
it is historically calibrated. Invalid/missing resistance disables the model
and reports invalid, with zero current and voltage. Empty batteries are excluded
under the existing electrical model. Detailed depleted-cell absorption, heating,
damage, meter movement dynamics and discharge curves remain unmodeled.

No new checkpoint owner is needed. Battery charge and crew inputs already
persist; restore solves at zero elapsed time, so indication returns without
spending charge. Normal flight power and the separate test circuit remain
independent. BT voltage is now loaded voltage, not open-circuit voltage.

## Acceptance and remaining priority 4 work

Automated checks cover Ohm's law, shared-load current balance, charge use,
selector-independent loading, OFF/ON isolation, depletion, invalid resistance,
and same/fresh-runtime checkpoint replay. These verify the chosen circuit model,
not the historical 3-ohm value or physical meter calibration.

Still open: source the real test resistance; identify/rate the older generic
breakers; graduate the [synthetic overload model](BREAKER_OVERLOAD_SCENARIOS.md)
to historically supported automatic trip/fault behavior and curves; calibrate source/load analog behavior. Headset acceptance is separate.
