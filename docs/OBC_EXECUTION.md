# Historical OBC execution: source gate and instruction runner

**The complete Gemini IV operational program is not implemented.** The exact
target is **MF-3 Mod II, memory-loader program 6444909 revision C**, identified
by the IBM software-history memo. No complete listing, loader tape, core dump,
or matching constant/address set for that revision was located in the sources
reviewed on 2026-09-22. This is a finding about the reviewed collection, not a
claim that no copy exists anywhere.

The expanded [program/constant search](OBC_SOURCE_SEARCH.md) recovered a period
geophysical-constant sheet and the full 1963 ascent-simulation report with its
constant appendix. Their factual values are recorded as **unmatched candidates**;
neither source verifies a 6444909 C load. The search also identifies concrete
NARA record-series leads and the exact artifacts an archival request should seek.

`src/computer/obc_cpu.gd` now executes the documented instructions from an OBC
memory image in an **offline laboratory runner**. It does not supply the missing
flight program, implement the physical peripherals, or certify hardware timing.
The only bundled machine program is an independently authored instruction test.
The capsule still uses the functional ASC orbit-adjust reconstruction described
in [COMPUTER_PROGRAMS.md](COMPUTER_PROGRAMS.md).

## Historical target and recovered material

| Source | What was inspected | What it establishes |
|---|---|---|
| [IBM software-history memo](https://www.ibiblio.org/apollo/Documents/GeminiSoftwareHistory.pdf), 10 February 1966, p.2 | GT-4 row and notes | MF-3 Mod II; program 6444909 C. A math-flow release date does not identify the flown revision; program numbers through MF-6 refer to memory-loader tapes. |
| [SEDR 300 Vol.I guidance section](https://www.ibiblio.org/apollo/Documents/GeminiManualVol1Sec2.pdf), printed pp.8-73, 8-78 through 8-108 | Encoding, instruction descriptions, memory organization, sequencing, executor and applicability | 4096 x 39-bit core memory, 13-bit instructions, 26-bit data, nominal 140 microsecond instruction cycle; catch-up/rendezvous not used on S/C 3, 4 or 7. This separate scan recovers the guidance section missing from our earlier main-volume acquisition. |
| [IBM Gemini Programming Manual](https://www.ibiblio.org/apollo/Documents/GeminiProgrammingManual.pdf), 66-542-01A, 24 May 1966, printed pp.2-7 | Original instruction list and pre-ATM/ATM distinctions | Operand order, SPQ memory destination, precision, startup address and restrictions. The replacement page 12 was written in 2011 and is not used as an original program listing. |
| [Detailed drawing 6444540 B](https://www.ibiblio.org/apollo/Documents/GeminiMinnickMathFlow.pdf) | Earlier algorithm diagrams, previously inspected | A reconstruction reference, not proof of the GT-4 revision or its memory/constant set. The archive's MF-2/MF-3 family labels conflict; see the expanded search report. |
| [IGS Appendix E](https://www.ibiblio.org/apollo/Documents/GeminiAscentAppendixE.pdf), E-25 and following listings | Early simulation description and its stated omissions | The FORTRAN simulation explicitly omits/unexercises several functions, including orbit velocity adjust and Stage 2 SECO. It is not a complete flown ASC listing. |
| [Later Module III flow](https://www.ibiblio.org/apollo/Documents/GeminiOBC-MathFlow-III.pdf), drawing 6449883 | Title/first sheet | Catch-up/rendezvous **Module III**, not the GT-4 **MF-3 Mod II** program. Similar names do not make these interchangeable. |

The three instruction/architecture source scans have hashes and acquisition manifests in
`reference/IBM-OBC-PROGRAMMING`, `reference/FAM-OBC`, and
`reference/IBM-SOFTWARE-HISTORY`. Only manifests are published; binary archival
awaits Git LFS upload. No missing binary pointer is committed. The machine-readable
source/uncertainty ledger is `reference/gemini_obc_execution_sources.json`.

## Implemented instruction model

The CPU has sixteen sectors, three syllables per word, and a latched sector and
syllable. Its nine-bit instruction counter includes the residual bit; a branch
into residual sector 17 octal does not replace the latched sector used by ordinary
data references. Full data words combine syllables 0/1, with a two's-complement
sign at bit 25. Half-word reads use syllable 2, zero-extended. A half-word HOP
returns to full-word mode and syllable 0.

| Octal opcode | Instruction | Implemented operation |
|---|---|---|
| 00 | HOP | Load sector, syllable, instruction address and data-read mode from a memory word |
| 01 | DIV | Divide memory by accumulator; preserve accumulator; stage a quotient for SPQ |
| 02 | PRO | Read/OR an explicit input or write an explicit output; A9 selects input replacement/output clearing; documented PRO70 is a no-op |
| 03 | RSU | Memory minus accumulator, wrapped to 26 bits |
| 04 | ADD | Add with 26-bit wrap |
| 05 | SUB | Accumulator minus memory, wrapped to 26 bits |
| 06 | CLA | Load accumulator from memory |
| 07 | AND | Bitwise AND |
| 10 | MPY | Multiply signed 24-bit truncated factors; preserve accumulator; stage a product |
| 11 | TRA | Unconditional branch; preserve sector/syllable registers |
| 12 | SHF | Left shift with zero fill; right shift with sign extension; invalid code clears accumulator |
| 13 | TMI | Branch when accumulator sign is negative |
| 14 | STO | Store accumulator into syllables 0/1; preserve accumulator and syllable 2 |
| 15 | SPQ | Store product/quotient into memory; preserve accumulator; without an arithmetic operation, store zero |
| 16 | CLD | Read an explicit discrete into all 26 accumulator bits |
| 17 | TNZ | Branch when accumulator is nonzero |

Timing uses integer microseconds. Every retired instruction consumes 140 us;
MPY/DIV run concurrently with other instructions. SPQ is allowed after one/four
intervening instructions respectively, following the SEDR hardware description.
Power-off prevents execution; power-on restarts at 00:0:000 while retaining
core memory. Volatile register/output initialization is a deterministic model
convention, not measured power-transient behavior.

The Q25 word represents a signed number divided by 2^25. MPY truncates two low
input bits and zeroes two low output bits per the IBM instruction footnotes.
DIV produces 24 retained bits and two low zeroes. Positive inexact arithmetic
truncates low fractional bits. Exact negative results are supported; negative
inexact rounding stops for source resolution. These tests are independent binary
fraction cases, not original IBM acceptance vectors.

## Explicit unresolved behavior

| Issue | Model action | Required evidence |
|---|---|---|
| Half-word STO/SPQ | Stop with `UNRESOLVED_HALF_WORD_STORE` before writing | SEDR 8-92 says stores are not executed; IBM 66-542-01A 4.1.2.1 describes a ten-bit store for pre-ATM hardware. Resolve against the SC4 hardware revision. |
| DIV latency discrepancy | Use six cycles including DIV/SPQ | SEDR 8-73/8-94/8-102 agree; IBM instruction-list p.2 says four cycles later. Hardware traces or detailed IBM description must settle the difference. |
| Negative inexact arithmetic | Stop with `UNRESOLVED_NEGATIVE_ROUNDING` | Detailed arithmetic circuits or independently verified bit results |
| Out-of-range product/quotient, zero divisor, early SPQ, overlapping arithmetic, MPY immediately after DIV/SPQ | Stop at the faulting PC | These are diagnostic checks, not a recreation of the hardware's behavior on invalid schedules/overflow. |
| Result retention after its ready cycle | Retain until SPQ | Verify product/quotient delay-line behavior against the exact hardware; readiness alone is not cycle-level validation. |
| Unread stored multiplicand low-amplitude-bit restriction, serial phase timing, voltage transients | Not modeled | IBM p.6 4.1.7 and detailed hardware records |
| Unknown instruction/data or unbound PRO/CLD port | Stop explicitly | Complete verified memory and peripheral mapping |

The runner's `fault` is a simulator diagnostic. It is not the spacecraft MALF
latch. PRO/CLD maps are laboratory inputs/outputs. Accelerometer pulse counting,
gimbal resolver timing, MDIU, IVI, DCS, TRS, AGE and DAS protocols are not simulated
by registering a port number. There is no connection from this runner to capsule
steering, cutoff, thrust or re-entry bank commands.

## Run and replay an instruction program

```sh
godot --headless --xr-mode off --path . -s tools/run_obc.gd -- \
  --image res://tests/fixtures/obc/instruction_exercise.json \
  --ports res://tests/fixtures/obc/instruction_ports.json \
  --cycles 30 --save-state /tmp/obc-state.json

godot --headless --xr-mode off --path . -s tools/run_obc.gd -- \
  --restore /tmp/obc-state.json --cycles 10
```

The first command should report 30 instructions, 4200 us, PC `[1,1,2]`, accumulator
4194304 (0.125 in Q25), output port 5 = 67108863, port 28 = 0, and an empty fault.
It marks the program as `synthetic` and `flight_integration` as false. The second
command continues from the saved loop without restarting the processor. Omitting
the ports file stops at the first unbound discrete instead of inventing inputs.
Exit codes are 0 for the requested instruction budget completed, 1 for invalid
arguments/image/state, and 2 for stopped execution.

Images use `gemini-obc-image-v1`, hardware `gemini-pre-atm`, a provenance object
(`kind`, `source`, `program`, `revision`), a payload `sha256`, and `syllables` rows
`[sector, syllable, address, bits]`. All JSON numbers are decimal. A row holds one
13-bit syllable; coordinates are 0..15, 0..2, 0..255. The loader rejects duplicates,
out-of-range values, a missing start word and a changed digest before mutation.
Absent syllables stay unknown, not zero. It does not decode IBM loader tape formats.

Digest input is UTF-8: `gemini-obc-image-v1\ngemini-pre-atm\nstart=00:0:000\n`, then
rows sorted by `sector*768 + address*3 + syllable`, each formatted as
`%02d:%d:%03d:%04x\n`. Provenance is metadata outside that payload. A digest verifies
the supplied memory bytes, **not** the asserted program identity or authenticity.
A historical image needs a separately reviewed acquisition record and revision
match before any flight-use claim; a caller can label arbitrary bytes historical.

Snapshots preserve memory (including self-modification), registers, pending
arithmetic, timing remainder, power, diagnostics, and port values. Restore checks
all ranges and pipeline/port invariants before changing the processor. Integer
words remain bit-exact across JSON; no float tolerance is used for CPU replay.
This offline state format is separate from capsule mission checkpoints.

## Exact requirements for the full-program gate

| Area | State after this change | Still needed |
|---|---|---|
| Program identity | Established for SC4 | Verified bytes or complete same-revision math flow, memory assignments, constants and revisions for 6444909 C |
| Executor / PRE-LN | Operations described in SEDR; instruction runner available | Actual executor/diagnostic program and sector checksum constants; authentic pass/fail vectors |
| ASC | Modern orbit-adjust subprogram remains available | SC4 navigation, boost steering, cutoff, abort, IVI/attitude routines and constant set |
| CTCH-UP / RNDZ | Correctly classified as not flown on SC4 | No SC4 implementation required; other missions need their own program identity and evidence |
| RE-ENT | Operational descriptions and earlier math flow available | Matching prediction/bank algorithms and constants, initialization/uplinks, failure chronology and independent results |
| CPU / interfaces | All opcode dispatch paths exercised, bounded semantics above | Resolve listed hardware ambiguities and implement/validate peripheral protocols |
| Flight integration | Functional reconstruction explicitly identified on the bus | Run the verified program with authentic I/O through power, mode, acceleration and checkpoint paths before giving it control authority |

The runtime publishes the identified program, `PROGRAM_SOURCE_UNAVAILABLE`, and
`FUNCTIONAL_RECONSTRUCTION` for the current ASC calculator. Selecting CTCH-UP or
RNDZ while running on SC4 yields `NOT_FLOWN_ON_SC4` and no orbit-adjust output.
Other spacecraft are `VARIANT_UNRESEARCHED`; SC4 identity is not silently reused.

## Validation of this change (2026-09-22)

Godot 4.4.1 headless checks passed:

- 76 tests / 2860 assertions across the OBC interpreter (17), computer integration
  (10), test-script compilation (1), checkpoint input history (8), checkpoint
  validation (10), cockpit layout (9), platform power (10), presentation (4),
  and archive audio (7).
- 35 additional abort/feed, recovery-stage, cabin-equipment and panel-QA tests
  passed while reconciling the earlier priority-6 branch with current `main`.
- All six panorama geometry tests passed after updating two stale inventory
  counts to include the two orbit-adjust display proxies. The geometry probes
  and their assertions remain active for those displays.
- The combined audio script compiled; four motor events produced exactly four
  retro sounds. Salvo, landing-attitude and the two bookkeeping chute transitions
  remained silent. The `SILENT_EVENTS` declaration is unique.

The 11 Python reference-provenance tests also passed. The actual CLI completed
the 30-cycle synthetic exercise, saved state, then resumed another ten cycles;
omitting port bindings stopped with `UNBOUND_CLD_PORT` and exit code 2.

These are instruction-model and software-regression checks, not IBM acceptance
vectors or a complete flight simulation. The full CI/export/headset gates were
not run locally. Seat-covering/webbing binaries already present on the remote
base were preserved without local texture validation. New archival PDFs remain
local acquisitions with published manifests, as described above.
