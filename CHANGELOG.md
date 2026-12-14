# Change log

## 1.3.0 · 2026-12-14

- Reduced free GTP credits by 35% before final integer rounding. Kept saved balances, product grants, refunds and prices intact.
- Added six optional skin perks, one active slot, filters, free unlock paths and warnings for duplicate effects. Appearance is independent. A costume and its underlying material no longer both appear equipped.
- Tapered new FP gains beyond 100 times the run requirement and set the threshold growth factor to 1.35 for Flushes 26–100. Existing FP stays in the wallet.
- Preserved completed Daily Dump prizes across UTC rollover. Fixed wrapping that moved skin purchase buttons on narrow layouts. Added English and Polish UI tests and regressions for save compatibility and award timing.

## 1.2.1 · 2026-12-14

- Replaced standalone repair overlays in the first bathroom with three aligned paintings. Completing any two tasks restores the room. Three unlock the emerald finish.
- Anchored the character to the seat and matched the room title in gameplay, renovation and the map. Selecting a decoration now explains where it will appear.
- Retained vault ownership, all other rooms, progression rules and the v4 save format. The comparison build's fixture shortcuts are absent from this build.

## 1.2.0 development build · 2026-12-14

- Added 12 room renovations, 36 objectives, 11 throne parts and an optional coronation. The strongest room bonus follows the player.
- Switched new chests to earned decoration choices, retained legacy stock, deferred zero-income rewards and added key exchange.
- Added a progressive Flush curve and stopped starting funds from paying for the next Flush. Native v3 saves keep their current threshold and a separate local checkpoint.
- Animated facial features and gaze. Single gold exits continuously after four seconds. Rain now shows catch milestones.
- Added themed Flush effects, Northern Lights, water ambience and a completion cue. Resuming the game restores paused music.
- Added campaign, vault, art, timing, audio and input regressions. See [measurements and remaining questions](CAMPAIGN.md).

## Unreleased · gameplay feedback and input safety

- Removed white sprite edges and replaced rigid arms with animated energy trails at high tap rates.
- Moved desktop navigation to the left, grouped balances and added 22 illustrated generator entries. Kept the bottom navigation on narrow screens.
- Stopped purchases moving the playfield, preserved upgrade focus and fixed a double-click buying a newly reordered item in Quick Shop.

- Fixed keyboard input reaching a hidden reset, duplicate Space actions, integer labels, task rerolls and covered event timers.
- Added native chest and Flush animation, skippable reveals, two selectable instrumental tracks and independent music and effects controls.
- Revised the wallet, collection, tutorial, reward filters, Royal upgrades, offline choice, import comparison and event receipts. Preserved prices, weights, formulas and existing saves.
- Extended input, layout, audio, wardrobe and reward regression coverage. See the [34-item ledger](docs/godot/UX_FIXES.md).

## 1.1.0 native development build · 2026-12-14

The reference is the TypeScript and Capacitor game on main at [bdfac90](https://github.com/SundreamSoftware/PoopClicker/tree/bdfac90c1b0c4616f3f38dd66c76a6ce944e957e). This branch has no store release.

### Added

- A standalone Godot 4.7.2 project in `godot/` with typed GDScript, a shared catalog, data-driven balance, native Controls, portrait and desktop layouts, keyboard shortcuts and EN/PL localization.
- Original P4 materials, worlds, expressions, recorded taps, chest and Flush frames, native motion and synthesized audio cues. See [media provenance](docs/godot/ASSETS.md).
- A local schema 3 save envelope with validation, staging, backup recovery, a pre-import checkpoint, offline offers and user-confirmed JSON transfer from the original application.
- Platform capability detection and adapters for optional Android and Steam services. Desktop optional reward actions use the existing values and cooldowns without ads. Online services remain disabled or unavailable until configured and verified.
- A GUT runner, deterministic reference fixtures, UI and timing checks, native export presets and GitHub Actions for versioned QA artifacts.

### Gameplay and recovery fixes

- Persist pending offline offers before display, move the activity timestamp forward only, separate suspended and active time, and prevent repeated collection after restart or repeated resume.
- Keep an explicit single Auto-Buy order independent of the manual quantity selector. Integrate time-dependent effects over elapsed intervals.
- Make the final collection achievement attainable by checking all other achievements and categories. Expose collectible aliases that are needed to complete the collection.
- Discard excess whole Bathroom Break intervals at full capacity. Keep active foreground trials valid across UTC midnight under their original deadline.
- Handle very large PP exponents, decimal formatting boundaries and prestige gains that overflowed the previous numeric conversion. Keep the limits in [ECONOMY.md](ECONOMY.md) explicit.
- Protect the previous valid snapshot on failed import, reject stale writes and preserve the original save on unsupported formats. Retain historical counters for retired event types.
- Avoid duplicate provider grants within a save, block settlement on a failed local commit and reject stale callbacks after changing the active player.
- Preserve each PP mantissa exactly across native JSON reloads after the month simulation exposed a last-bit change on day 19.
- Count each finger once while ignoring synthetic mouse duplicates. Request vibration permission in both Android exports and provide light feedback for Daily Dump and stronger feedback for critical hits.

### Implementation fixes during verification

- Bound short-lived effects, avoid rebuilding unchanged shop calculations, throttle panel refreshes and guard scroll callbacks after navigation.
- Recheck premium reward visibility after resume and handle expired boosts in the UI.
- Use the official Gradle template for both Android targets after inconsistent package metadata in the prebuilt APK path. Provision the SDK command-line tools explicitly on the hosted runner.

### Still open

Physical Android validation, a safe signed upgrade path, device sound and haptics, and live store and cloud checks remain open. See the [migration report](MIGRATION_REPORT.md) for precise release gates.
