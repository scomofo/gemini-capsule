# SC-4 Candidate Data — Locator Disposition Update

This update records the first primary-source verification pass over the candidate SC-4 package preserved in `reference/incoming/sc4/`.

For compact reusable locators, see `reference/incoming/sc4/SOURCE_LOCATORS.md`. For the executable promotion in this branch, see `SC4_PRIMARY_SOURCE_PROMOTION.md`.

## Supported and now usable

- Gemini IV Mission Report Table 5.1-VIII, p. 5-59: five RCS angular-acceleration rows, including the Ring-B TCA-5 failure condition.
- Mission Report / crew narrative: command pilot inserted a 15 deg/s **left-roll command** for the rolling entry; this was a command, not the actual maintained rate.
- Mission Report: full-lift boundary near 400,000 ft at GET 97:42:52.5; initial established roll about 6.5 deg/s; roll later grew to high rates after command activity ceased.
- Gemini electrical documentation: four 45-Ah main batteries, three 15-Ah squib batteries, 28.8–29.9 V silver-zinc open-circuit range.
- Gemini IV Mission Report §3.1.2.6 / Table 3-I: SC-4 adapter battery module contained six silver-zinc batteries.
- NASA Gemini Technical Summary `19680016105`, Adapter Batteries subsection: **SC-4 used six 400-Ah adapter batteries**; S/C 3 and 6 used three 400-Ah units.
- Applicable S/C 3/4 SEDR electrical schematic: Main Bus, Common Control Bus, OAMS Squib Bus #1/#2 and BUS TIE paths.
- NESC-IB-22-05 Appendix B: RCS/OAMS locations, force vectors, command mappings and minimum impulses.
- McDonnell drawing 52-00005 identity: `Interior Arrangement “Gemini” Spacecraft (Inboard Profile)`, early indexed version dated 1962-01-29.

## Contradicted candidate claims

- retrofire GET `097:59:00`;
- actual roll held continuously at 15 deg/s;
- historical roll stop at 40,000 ft;
- identification of Mission Report Table 5.1-VIII as an OAMS maneuver table;
- candidate OAMS first separation row at `00:00:12`, 3.2 s;
- OAMS TCA 9/10 = 85 lbf and 11/12 = 100 lbf;
- Main Bus A / Main Bus B topology as the applicable SC-3/4 flight-power architecture;
- direct equivalence of candidate nose-apex `Xa/Ya/Za` with the structural frame used by `GeminiFrame`.

## Still source-pending

- candidate M1C/M3C panel bounds and 18°/22° angles;
- component-by-component candidate `Xa/Ya/Za` coordinates;
- blanket historical status for the candidate CB-01..CB-18 schedule;
- candidate `<23.5 V` bus-lamp threshold and 150-A contactor;
- numeric L/D ≈0.18 at a specifically defined Gemini-IV re-entry condition.

None of the still-pending candidate rows should be promoted solely from their internal `trace_status=Historical` label.
