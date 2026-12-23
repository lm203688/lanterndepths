# Lantern Depths

A no-guess minesweeper roguelite for iPhone and iPad. Built with Godot 4.8 (GL Compatibility), portrait 360x640 logical layout, all English copy, fully offline, premium buyout — no ads, no IAP, no accounts, no tracking.

## Pitch

Nine drowned vaults. Three lantern-bearers. One promise: every board can be finished by counting. Clear three vaults in each of three Acts, choose one of three relics after every clear, and spend Sparks at the Lantern Bench on permanent Charms that make the next descent stronger.

Core verb: **logical digging / deduction** (the fourth distinct verb in the G-series, after deckbuilding in Neon Breach, survival in Sablewake and dice-crafting in Bonewager).

## Features

- **Certified no-guess boards** — a single-point + global-count solver proves every generated vault before play; openings leave hidden safe stone so a vault never auto-clears.
- **Three Acts × three vaults** — The Shallows (7×7, 7–9 gloom), The Undertow (8×8, 10–12), The Sunken Crown (8×8, 12–14), each with a named Warden vault at step 3.
- **Three Delvers** — Mira the Cartographer (extra opening tiles), Bram the Deep Ear (+1 Sonar per vault, unlocks on reaching Act II), Ysolde the Red Thread (one gloom pre-pinned per vault, unlocks on first win).
- **Ten relics** — stacking rewards offered three at a time, from Echo Reed (+1 Sonar) to Candle Stub (first gloom hit each Act is free).
- **Six permanent Charms** — 20,640 Sparks total sink across Thick Wax, Long Wick, Survey Kit, Echo Horn, Ward Polish and Warden's Purse.
- **Daily Descent** — one date-seeded, Charms-off run for everyone, with streak tracking.
- **Accessibility** — larger text, high contrast, reduce motion, colour + numeral + shape redundancy, WCAG-checked palette and colour-blind simulations in CI.
- **Original procedural audio** — synthesized SFX and music loops, no external assets; Lato fonts under SIL OFL.

## Run locally

Requires Godot 4.8 stable and Python 3 with Pillow for the tooling.

```bash
godot --headless --path . --import
godot --headless --path . --script tests/test_rules.gd
godot --headless --path . --script tests/test_state.gd
godot --headless --path . --script tests/test_balance.gd
xvfb-run -a -s "-screen 0 720x1280x24" godot --path . --resolution 360x640 \
  --audio-driver Dummy --script tests/smoke_ui.gd -- --capture
LANTERN_SHOT_DIR="$PWD/shots" xvfb-run -a -s "-screen 0 720x1280x24" godot --path . \
  --resolution 360x640 --audio-driver Dummy --script scripts/capture_shots.gd -- --capture
python3 tools/make_icon.py
python3 tools/make_store_shots.py shots store
python3 tools/check_copy.py && python3 tools/check_contrast.py && python3 tools/check_pages.py
```

## Project layout

- `scripts/data.gd` — single source of truth for Acts, Delvers, relics, Charms, achievements, help copy and metadata copy.
- `scripts/engine.gd` — board generator, no-guess certifier, solver, fallible and perfect bots.
- `scripts/save.gd` — local JSON save with float→int normalization, charms, unlocks, achievements, daily streak.
- `scripts/ui_kit.gd` — palette, typography, vector lantern/relic/Delver art, buttons and backdrop.
- `scripts/main.gd` — all screens and input flow.
- `scripts/audio.gd` — procedural SFX/music.
- `scripts/capture_shots.gd` — deterministic 23-shot capture driver with semantic pose checks and flat-frame rejection.
- `tests/` — rules, state, 100-seed balance, full UI smoke.
- `tools/` — balance batch, icon renderer, store-frame compositor, copy/contrast/pages validators.
- `docs/` — GDD, Day-0 postmortem with G5 gates, metadata draft, contrast report and accessibility contact sheet.
- `index.html`, `privacy.html`, `support.html`, `web/` — static GitHub Pages landing, privacy and support bundle.

## Links

- Landing: https://lm203688.github.io/lanterndepths/
- Privacy: https://lm203688.github.io/lanterndepths/privacy.html
- Support: https://lm203688.github.io/lanterndepths/support.html
- App Store: https://apps.apple.com/app/id6851038976 - listed as **Lantern Depths: No Guess** (App Apple ID 6851038976)

## License

Game code and art © 2026. Lato fonts by Łukasz Dziedzic, SIL Open Font License 1.1 (see `assets/fonts/OFL-Lato.txt`).