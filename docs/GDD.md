# Lantern Depths — Game Design Document

Version 1.0 · 2026-12-23 · Engine: Godot 4.8 (GL Compatibility) · Platforms: iPhone / iPad (iOS 16+) · Price: USD 2.99 buyout · Regions: 174 App Store territories, mainland China excluded.

## 1. Concept

**Lantern Depths** is a no-guess minesweeper roguelite. The player is a lantern-bearer descending nine drowned vaults across three Acts. Every vault is a small minesweeper board that has been mathematically certified solvable by counting alone. Between vaults the player takes one of three relics; between runs they spend Sparks on permanent Charms at the Lantern Bench.

**Position in the G-series.** G1 Neon Breach = deckbuilding; G2 Sablewake = survival horde; G3 Bonewager = dice-crafting; **G4 Lantern Depths = logical digging / deduction**. It shares the premium offline roguelite shell (three Acts, relics, permanent meta currency, daily seeded mode, accessibility options) while making the core verb a thinking puzzle rather than combat or chance.

**Design pillars.**

1. *Fairness is mechanical.* A board that would require a guess is never shown.
2. *Every decision is legible.* Numbers, pins, Sonar and relics all change visible state; no hidden modifiers.
3. *Failure is informative.* A gloom hit costs one Vigil, the cracked tile remains known gloom for the solver, and the run continues until Vigil reaches zero.
4. *Short runs, long bench.* A fresh descent is 3–6 minutes; mastering all Charms is a multi-hour campaign.

## 2. Core loop

1. **Read** — tap covered stone in DIG mode; safe tiles show the count of touching gloom. Empty tiles flood.
2. **Pin** — switch to FLAG mode and tap to pin or unpin suspected gloom. Pins lower the Gloom counter. Wrong pins block safe stone and must be removed before the vault can clear.
3. **Sonar** — when counting stalls, spend one Sonar charge. Sonar picks the hidden safe tile with the most revealed neighbours, floods it, and never hits gloom.
4. **Clear** — revealing all safe tiles (with correct or automatic final pins) clears the vault. A flawless vault took zero gloom hits.
5. **Choose** — pick one of three distinct relics. Relics stack across the run.
6. **Descend or finish** — nine vaults; losing all Vigil ends the run with Renown and Sparks banked from progress so far.

## 3. Content

### Acts and vaults

| Act | Board | Gloom per vault | Clear Renown | Vaults |
|---|---|---|---|---|
| I — The Shallows | 7×7 | 7 / 8 / 9 | 100 | Moss Gate, Drowned Steps, Toll-Keeper's Lock |
| II — The Undertow | 8×8 | 10 / 11 / 12 | 150 | Bell Cistern, Choir of Bells, Bell-Warden's Lock |
| III — The Sunken Crown | 8×8 | 12 / 13 / 14 | 200 | Last Stair, Crown Antechamber, The Sunken Crown |

Each Act's third vault is its named Warden vault. Act III's final vault is the run's climax.

### Delvers

| Delver | Vigil | Trait | Unlock |
|---|---|---|---|
| Mira the Cartographer | 3 | Surveyor: +2 extra safe tiles revealed when every vault opens | Unlocked from start |
| Bram the Deep Ear | 3 | Deep Ear: +1 Sonar charge in every vault | Reach Act II in a Wager run |
| Ysolde the Red Thread | 3 | Red Thread: every vault begins with 1 gloom already pinned | Win a Wager run |

### Relics (10, selected 3-at-a-time after each clear)

| Relic | Tag | Effect |
|---|---|---|
| Brass Compass | Survey | +1 extra safe tile opened at vault start |
| Echo Reed | Sonar | +1 Sonar charge per vault |
| Thread Spool | Flag | Every vault starts with 1 extra gloom pinned |
| Warden's Nail | Vigil | +1 max Vigil and heal 1 on pickup |
| Gilded Pick | Sparks | +25% Sparks from clear rewards and bonuses (multiplicative with Long Wick additively in the multiplier) |
| Candle Stub | Ward | First gloom hit in each Act costs no Vigil; re-arms each Act |
| Pocket Sundial | Score | +50 Renown per vault cleared |
| Bone Chisel | Score | +40 bonus Renown per flawless vault |
| Tally Cord | Score | +6 Renown per correct flag at vault clear |
| Tide Bell | Heal | Heal 1 Vigil whenever a vault clears |

Reward roll: three distinct relics chosen uniformly from all ten; duplicate picks across vaults are allowed and stack.

### Charms (6 permanent upgrades, bought with Sparks)

| Charm | Effect per rank | Costs (Sparks) | Max rank |
|---|---|---|---|
| Thick Wax | +1 max Vigil | 840 | 1 |
| Long Wick | +10% Sparks | 360 / 1080 / 2160 / 3480 | 4 |
| Survey Kit | +1 opening tile per vault | 480 / 1440 / 2880 | 3 |
| Echo Horn | +1 Sonar per vault | 600 / 1980 | 2 |
| Ward Polish | Absorbs first gloom hit each run | 1260 | 1 |
| Warden's Purse | +2 Sparks per flawless vault | 420 / 1200 / 2460 | 3 |

**Total sink: 20,640 Sparks.** Fresh-bot income averages 73.9 Sparks/run; full-Charm bot averages 194.8. The progression therefore spans roughly 140–280 runs depending on skill, estimated 8–12 hours (a labelled hypothesis until real player data arrives).

### Scoring and economy

- **Renown:** +1 per safe tile revealed; on vault clear add `act.clear_score` (+100/150/200) + 50 per Pocket Sundial + 40 per Bone Chisel if flawless + 6 × Tally Cord × vault gloom.
- **Sparks (wager):** clear pays `8 + act_index*3`, plus `3 + 2×purse_rank` if flawless; win bonus +30. Final Sparks = round(base × (1 + Long Wick% / 100 + 0.25 × Gilded Picks)).
- **Daily Descent:** date-seeded run (FNV-style hash of YYYY-MM-DD), Charms ignored, fixed Mira start, same scoring without meta scaling; finishing banks a streak day; replaying the same date can improve best Renown but does not add streak days.

### Achievements

First Light (clear first vault), Vaultbreaker (clear all nine vaults), Quiet Hands (clear a vault without spending Sonar), Packed Satchel (hold five relics at once). Daily runs do not grant standard achievements.

## 4. Fairness and generation

`_generate_board(n, mine_count, seed)`:

1. Seed a local RNG with `vault_seed + attempt * 7919`. Fisher–Yates place `mine_count` gloom; compute adjacency; pick a random zero-count safe tile as opening.
2. `_certify_solvable` simulates an opening flood, then alternates single-point deduction (revealed number minus known gloom/flags; reveal when remaining is 0, flag when remaining equals all hidden neighbours) with global count (`mines − known` vs remaining hidden). Cracked gloom from hits counts as known, matching live play.
3. Reject if the deduction cannot finish, or if the opening flood leaves fewer than 8 hidden safe cells (prevents opening from auto-clearing the vault).
4. Retry up to 600 attempts; seed windows chosen so attempts stay low (typical < 10). A failure to certify raises rather than shipping a guessy board.

**Sonar selection.** Hidden safe, un-revealed, un-flagged tile with the maximum count of revealed neighbours; lowest index breaks ties. It floods from the chosen cell. Sonar is a relief valve, not a requirement: certified boards are solvable without spending Sonar.

## 5. Balance model and results

`tests/test_balance.gd` runs a deterministic casual bot that slips on 10% of frontier decisions (digs a random hidden tile instead of the deduction), across 100 seeds (7000–7099) per Delver and meta state. Full meta = `{wax:1, wick:4, survey:3, echo:2, ward:1, purse:3}`.

| Delver | Fresh win | Fresh Sparks | Fresh vaults | Full win | Full Sparks |
|---|---|---|---|---|---|
| Mira | 42% | 79.7 | 5.7 | 67% | 193.2 |
| Bram | 31% | 69.4 | 5.2 | 60% | 180.1 |
| Ysolde | 31% | 72.7 | 5.4 | 78% | 211.1 |
| **Average** | **35%** | **73.9** | **5.4** | **68%** | **194.8** |

Additional measurements at slip 0.10: first-vault clear rate 96%, Act I Warden clear rate 68%. Perfect bot (slip 0): 100% wins, zero hits across all 300+ generated boards exercised by the test suite.

CI gates: perfect bot 100%; aggregate fresh win 27–43%; aggregate full win 58–76%; full − fresh ≥ 15 points per Delver; first vault clear ≥ 94%; Act I Warden clear ≥ 62%; fresh Sparks 45–95; full Sparks 150–230; Charm sink exactly 20,640 Sparks; fresh income implies 180–420 runs for full mastery.

**Known skew (accepted for v1.0):** Bram is the weakest casual Delver (~11 points below Mira fresh) because Sonar only helps when counting stalls, while Mira's extra opening information helps every vault. Ysolde scales best with full Charms. This is intentional variety (safe opener vs. late-game consistency) and will be revisited only if real player data shows Bram being avoided.

## 6. Interface and art

- 360×640 logical portrait; stretch `canvas_items`/`expand`; centered stage rails.
- Screens: Title, Choose Delver, Run (board + HUD + satchel + tutorial), Reward, Result, Lantern Bench, Codex (Relics / Delvers / Records), Daily Descent, How to Play (4 pages), Settings, Pause modal.
- Palette: deep sea navy `#071018`–`#122838`, lantern gold `#ffc857`, teal `#4fd1c5`, violet Act III accent `#c084fc`, coral danger `#ff6b6b`.
- Numbers use colour + numeral; pins use flag silhouette; covered tiles carry a diamond mark; cracked gloom uses an eight-point burst. This provides redundant encoding for colour-blind players.
- Relic and Delver art is drawn procedurally as vector primitives; app icon is generated at 1024×1024 by `tools/make_icon.py`.
- Audio is synthesized at runtime (menu/run/end loops plus 8 SFX families).

## 7. Accessibility and quality gates

- Settings: Music, SFX, Reduce Motion, High Contrast, Larger Text (global +2 px scaling in UI kit). Reset Progress uses a two-tap confirmation and preserves settings.
- Contrast report covers 15 palette pairs plus 18 grayscale/deuteranopia/protanopia simulations across 6 frames (`docs/contrast_report.json`, `docs/accessibility_simulations.png`). Lowest text pair is 7.25:1.
- Capture driver rejects wrong-size, near-flat or low-colour frames and enforces 17 semantic pose checks over 23 canonical screenshots.

### G3 → G4 gate compliance (H1–H6)

| Gate | G3 lesson | G4 implementation |
|---|---|---|
| H1 | One data table + deterministic bot from M1 | `scripts/data.gd` is the only tuning table; `auto_run` deterministic from seed; `tests/test_balance.gd` gates CI |
| H2 | JSON save round-trip and float→int normalization day one | `tests/test_state.gd` covers float→int normalization, corrupt/missing files, reset keeps settings, daily streak edges |
| H3 | Screenshot capture fails on pose failure or blank frames | `scripts/capture_shots.gd`: 17 pose checks + pixel stats (size, stdev, colour buckets, mean luma) |
| H4 | Accessibility checks in CI including thumbnail review | `tools/check_contrast.py` + 180×320 simulation sheet; store frames reviewed at 1320×2868 / 2064×2752 |
| H5 | Post-launch review + Day 7/14/28 real ASC tables; mark hypotheses | `docs/POSTMORTEM.md` includes empty Day 7/14/28 tables and explicit hypothesis labels |
| H6 | No public TestFlight link pipeline | Internal build + App Review only; TestFlight public links are never created |

## 8. Out of scope for 1.0

Android, web playable build, cloud saves, accounts, leaderboards beyond local bests, additional Acts, localization beyond English, IAP or ads. If real uptake justifies content updates, new Acts or Delver packs would ship as free versioned updates rather than IAP.