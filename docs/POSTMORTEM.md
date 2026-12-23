# Lantern Depths — Postmortem (Day 0) and G5 Forward Gates

Status: pre-launch Day 0. No real user data exists yet. Every player-behaviour statement below is labelled **Hypothesis** until replaced by App Store Connect data in the Day 7 / 14 / 28 tables.

## 1. What G3 (Bonewager) taught us

Source reviewed before starting G4: `C:\Users\xing\ho-review\bonewager\app\docs\POSTMORTEM.md` and its H1–H6 gate list.

**Verified findings from G3 build and review prep**

- Full-meta progression in G3 ran 5–7 hours against an 8–15 hour target — the meta sink was too small.
- Some labels shipped at 8–9 px, which is tight on small iPhones.
- An 80-seed balance window produced noisy pass/fail swings between adjacent seed ranges.
- `v1.0` shipped without a preview video.
- G3's highest-win gambler (Maddox, 74.3% full-meta) was the hardest to balance because of three rerolls.
- Public TestFlight external link pipeline was a dead end (HTTP 422 `ENTITY_UNPROCESSABLE` / public link 404); internal build + App Review is the only reliable path.
- Screenshot capture without semantic assertions can silently ship a wrong screen or flat frame.
- Shipping required a cross-environment handoff (VM builds/tests, Windows holds GitHub + ASC + Xcode workflow credentials).

## 2. What G4 (Lantern Depths) changed

| G3 weakness | G4 response | Status |
|---|---|---|
| 5–7 h meta progression | Charm sink scaled to 20,640 Sparks; bot income calibrated so full mastery spans ~140–280 runs | Implemented; real playtime is a **Hypothesis** |
| 8–9 px tiny labels | Base UI sizes raised where possible; Larger Text adds +2 px globally; WCAG-checked palette | Partially fixed — several uppercase micro-labels are still 8–9 px; see G5 gate |
| 80-seed window sensitivity | Balance gate uses 100 seeds per Delver × meta state, prints full tables, wide guard rails | Implemented |
| No preview video | Not addressed in v1.0 | Deferred to G5 gate |
| One build warping balance (Maddox) | Ysolde is deliberately the strongest full-meta Delver; Bram weakest fresh; skew bounded and documented | Accepted for v1.0; revisit on real data |
| Public TestFlight dead end | Internal build + App Review only; no public link created | Enforced |
| Silent screenshot failures | 17 semantic pose checks + pixel statistics reject flat/blank frames | Implemented in CI |
| Cross-environment friction | Same VM/Windows split retained; packaging and handoff documented in RELEASE_STATUS.md | Verified in release flow |

## 3. What G4 did well (to keep)

- **Single source of truth** (`scripts/data.gd`) plus one engine made 100-seed sweeps run in ~10 seconds, so tuning was empirical rather than guessed.
- **Fairness by construction**: the no-guess certifier caught the "opening clears the entire vault" bug early and turned it into a hard invariant (≥ 8 hidden safe cells after opening).
- **Solver parity**: after making cracked gloom count as known mines, the fallible bot no longer stalls on its own holes, which keeps casual-bot win rates meaningful.
- **Reusable UI kit**: procedural vector art (lantern, relics, Delvers, pins) produced a distinctive look with zero external art dependencies and tiny build size.
- **Test depth**: 421 rules assertions, 77 state assertions, 45 balance checks, 562 UI smoke checks, plus capture pose checks.
- **Complete release packaging**: icon, 23 screenshots, 16 App Store frames, static pages, CI, metadata draft all produced in one pipeline.

## 4. What remains weak or unproven (honest list)

1. **Bram is ~11 points weaker than Mira fresh** (31% vs 42%) and ~18 points weaker than Ysolde full (60% vs 78%). Sonar is situational; extra opening tiles are always useful. *Hypothesis:* players may perceive Bram as the "wrong" pick. Watch Delver usage / best-by-Delver once live.
2. **8 px uppercase micro-labels** remain ("VIGIL", "SATCHEL", "TIPS", small codex tags). Larger Text mitigates but the default is still small.
3. **Charms sink calibration is bot-based.** The bot chooses rewards by a fixed priority; humans may prefer score relics over defensive ones, changing income and clear rates.
4. **No preview video / App Store preview** for v1.0.
5. **No local notification** for Daily Descent streak reminders; daily retention depends on player habit alone.
6. **Ysolde's unlock requires a win**; with 35% fresh casual-bot win rate, some players may take many runs to meet her. *Hypothesis:* acceptable aspiration, but could feel gated.
7. **Store screenshot 4 and 7 rely on injected fixture progress** (Act III satchel, mid-Bench). They represent reachable real states but were seeded for capture speed; no false claims are made in copy.
8. **No localization.** English only by deliberate scope; markets outside English-speaking countries may have lower conversion.

## 5. G5 (next game) — executable gates

G5 must read this section at M0 and copy every gate into its design spec and CI.

- **G5-1 Difficulty calibration from real data.** Before tuning G5, fill the G4 tables below with real App Store Connect data. Do not invent metrics. If Delver pick-rate spread exceeds 2:1 or one Delver's fresh win rate is > 15 points below another in real sessions, rebalance before reusing the archetype.
- **G5-2 Two-source balance sample.** Keep 100-seed deterministic bot gates, but also run a second seed window (e.g. 9000–9099) in CI so a gate cannot pass by seed luck; fail if the two windows disagree on a band by more than 8 points.
- **G5-3 Readable default type.** No gameplay-critical label below 10 px, no uppercase micro-label below 9 px at 360×640. Verify on a 200 px-wide thumbnail contact sheet in CI.
- **G5-4 Preview media.** Produce a 15–30 s scripted preview (ffmpeg slideshow or screen recording of the deterministic capture run) for App Store / social before submission, generated with zero paid tools.
- **G5-5 Retentive Daily.** Add a zero-cost local reminder for Daily (UNUserNotificationCenter via Godot plugin or store-only copy: an in-game countdown + "next daily in Xh" badge) and measure Day 2–7 return against G4 baseline.
- **G5-6 New verb, no reuse of minesweeper/roguelite deck/dice/horde.** G5 must pick a fifth core verb and a visual palette that is not deep-sea lantern gold. Reuse engine shell, save normalization, CI and release scripts — never reuse a board grid or clue system.
- **G5-7 Ship-time honesty.** Day 0 postmortem must keep the "Verified vs Hypothesis" split; Day 7/14/28 tables filled only from ASC exports; anything unavailable stays marked "no data".
- **G5-8 First-minute clarity.** One-screen tutorial overlay (as G4's tutorial panel) plus contextual hint; verify via 5-second screenshot test that a new player can state the goal from the first screen.

## 6. Real user data tables (to fill after launch)

All cells empty until populated from App Store Connect → Analytics / Trends / Sales and Reports, and App Store ratings. No bot numbers belong in these tables.

### Day 7

| Metric | Value | Source | Notes |
|---|---|---|---|
| Impressions | _no data_ | ASC Analytics | |
| Product page views | _no data_ | ASC Analytics | |
| Conversion rate | _no data_ | ASC Analytics | |
| Downloads / first-time downloads | _no data_ | ASC Sales & Trends | |
| Sessions per device | _no data_ | ASC Analytics | |
| Crash rate | _no data_ | Xcode Organizer / ASC | |
| Ratings / reviews | _no data_ | ASC | |
| Refund requests | _no data_ | ASC Financial Reports | |
| Top territory | _no data_ | ASC Sales | |

### Day 14

| Metric | Value | Source | Notes |
|---|---|---|---|
| Impressions | _no data_ | ASC Analytics | |
| Product page views | _no data_ | ASC Analytics | |
| Conversion rate | _no data_ | ASC Analytics | |
| Downloads | _no data_ | ASC Sales & Trends | |
| Day 1 / Day 7 retention proxies | _no data_ | ASC Analytics | only if Apple exposes |
| Session length | _no data_ | ASC Analytics | |
| Crash rate | _no data_ | Xcode Organizer / ASC | |
| Ratings / reviews | _no data_ | ASC | |
| Refund requests | _no data_ | ASC Financial Reports | |

### Day 28

| Metric | Value | Source | Notes |
|---|---|---|---|
| Impressions | _no data_ | ASC Analytics | |
| Product page views | _no data_ | ASC Analytics | |
| Conversion rate | _no data_ | ASC Analytics | |
| Downloads | _no data_ | ASC Sales & Trends | |
| Revenue | _no data_ | ASC Financial Reports | net of Apple commission |
| Crash rate | _no data_ | Xcode Organizer / ASC | |
| Ratings / reviews | _no data_ | ASC | |
| Refund requests | _no data_ | ASC Financial Reports | |

## 7. Verified vs Hypothesis ledger

**Verified by build and automated tests:** every generated board in the exercised seed sets solves without guessing; perfect bot wins all runs with zero hits; charm sink equals 20,640 Sparks; casual-bot balance table in GDD section 5; 23 captures pass pose and flat-frame checks; palette contrasts meet thresholds; save round-trips and resets safely.

**Hypotheses awaiting real data:** campaign length 8–12 hours for a median player; Bram's low pick rate; Daily Descent streak value; conversion at USD 2.99; review score; whether score relics are picked more often than defensive relics; whether Larger Text gets used.