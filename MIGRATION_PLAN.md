# Poop Clicker migration

Android SDK compilation and offline release checks are recorded in [the report](MIGRATION_REPORT.md). Keep live gates open until verified on a Play installation. See [the release checklist](docs/RELEASE_CHECKLIST.md).

## Balancing and skin perks in 1.3.0

This release follows the original migration and keeps its checklist denominator unchanged. The [verification record](MIGRATION_REPORT.md) covers the four delivered items below.

| Item | Status |
| --- | --- |
| Apply a single conversion to free GTP, including previews and saved claims | Verified locally |
| Taper new FP and adjust requirements after the 25th Flush | Verified locally |
| Preserve existing inventories and support one independent, optional skin perk | Verified locally |
| Check PL/EN at phone and desktop sizes and compare campaign pacing | Verified in Godot simulations and rendered windows |
| Validate pacing with human players and on physical phones | Open |

## First bathroom in 1.2.1

The native game uses the existing first-room task count to select three paintings. The original remains until two objectives are complete. A clean daylight scene appears at two and an emerald finish appears at three. The first room suppresses extra art layers, including equipped decorations. Other rooms, ownership, balance and the save format remain unchanged. The map and renovation panels use the current finish name.

The [1.2 campaign](CAMPAIGN.md) is a separately approved post-migration change. Its verification covers the room route, new chest economy, save upgrade, event timing and rendering. Physical-device checks, human pacing tests and commercial integrations remain open.

The [post-migration playtest ledger](docs/godot/UX_FIXES.md) tracks 34 UX and audio items separately. The [desktop follow-up](docs/godot/UX_FIXES.md#desktop-follow-up-after-build-11015) adds rendered edge and pointer regression checks. This pass leaves the original 55 acceptance criteria and seven open distribution checks unchanged.

Baseline is main at bdfac90c1b0c4616f3f38dd66c76a6ce944e957e. Preserve the web/Capacitor tree, including its original release jobs. All native runtime paths are relative to godot/. Compare behavior to the executable TypeScript, especially where historical reports describe earlier builds. Each box has equal weight. Only mark an item after checking it. Outstanding work and evidence belong in MIGRATION_REPORT.md.

## Source audit

- [x] Read project, release, economy, Android incident, visual, testing and monetization documentation. Map engine calls, component interactions and save fields.
- [x] Identify authoritative data and discrepancies. 22 generators, 53 upgrades, 31 Royal nodes, 86 achievements, 59 skin IDs mapped to 15 materials, 12 world IDs mapped to 10 environments. Only four active event definitions remain in src/content/events.ts. Do not silently add retired ones.
- [x] Audit files and runtime paths. Reference tree contains 285 SVGs, 135 PNGs, 37 WebPs and four MP3s including store art, Android icons and unused variants. Runtime uses P4 backdrops, bodies, expressions, thumbnails, shower, chests and flush frames, P1 icons, recorded taps and synthesized cues.
- [x] Identify risks. Pending offline awards can be lost before claim, completion can depend on itself, mounted panels rebuild frequently, WebView data is isolated, high generator levels exceed binary64, native advertising once crashed before startup. Confirm live SDK readiness separately.

## Data and production

- [x] Native 4.7 project with typed scripts, scenes, resource catalog and no web runtime.
- [x] Import and verify content, runtime art, animations and audio.
- [x] Large values, comparisons, compact formatting, precision and non-finite guards.
- [x] Tap, crit, chain, splash, combo decay, speed bands, frenzy and quality effects.
- [x] Idle, best generator, temporary/permanent effects, bonus breakdown.
- [x] Generator unlocks, milestones, geometric 1/10/25/MAX and insufficient funds.
- [x] Upgrade categories, levels, unlocks, advisor and archetypes.
- [x] Auto-Buy unlock, speed, strategies, category switches and execution.
- [x] Flush preview, daily bonus, reset/retention, milestones and re-entry.
- [x] Royal tree prerequisites, threshold, GTP spend and effects.
- [x] Differential checks against the original economy with identical inputs.

## Progression

- [x] UTC challenges, reroll, daily chest, seven-day streak, saver and Bathroom Break.
- [x] Session missions, daily cap, next goals and counters.
- [x] Daily Dump start, scoring, restoration, abandonment, reward and weekly grade.
- [x] Scheduling, cooldowns, restore, Golden Poop and Golden Rain targets.
- [x] Mega Clog, Plumber Inspection, success/failure, reward and retry.
- [x] Achievement conditions, secret entries, claims, permanent effects and completion.
- [x] Skins, aliases, Poopdex, world unlocks, purchase, equip and switch.
- [x] Chest/key inventory, tier offers, odds and reward outcomes.

## Persistence and time

- [x] Versioned atomic local writes, checksum, revision, valid backup and recovery.
- [x] Read legacy JSON and migrate existing players without overwriting on invalid input.
- [x] Export, import and confirmed reset, retaining preferences.
- [x] Timed persistence, shutdown, pause, resume and long sleep.
- [x] Analytical offline cap, UTC, rollback, repeat resume and once-only claim.

## Presentation

- [x] Shared native theme, typography, responsive portrait and side-by-side desktop.
- [ ] Mouse, touch, shortcuts, resize, safe areas, Android back and fullscreen.
- [x] World, body and six face levels, tap feedback, animated totals, reduced motion.
- [x] Contextual HUD, multipliers, boosts, tutorial, goals and quick shop.
- [x] Shop tabs, bulk controls, recommended buys, Auto-Buy, chests and premium gates.
- [x] Daily, missions, Daily Dump and results, grade sharing.
- [x] Achievements, collection, flush confirmation and Royal panels.
- [x] Event controls, timing feedback, rewards, chest and flush sequences.
- [ ] Statistics, settings, language switching, audio, haptics and FPS caps.
- [x] English and Polish native translations including content.
- [x] Repeated navigation and geometry checks at multiple resolutions.
- [x] Capture actual rendered game and compare to the source.

## Platforms and delivery

- [x] Platform boundaries, local operation and missing-service failure tests.
- [x] Product IDs, grant handling, cooldowns, removal of ads and desktop policy.
- [ ] Android Play Billing purchase, pending, consume, restore on a test account.
- [ ] Android AdMob, consent/privacy, analytics and reminders on device.
- [ ] Android Play Games sign-in, achievements and cloud conflict verification.
- [ ] GodotSteam achievements, stats, cloud and offline verification with real App ID.
- [x] iOS extension points and plugin audit with license and version caveats.
- [x] GUT, automated regression, rapid input, FPS and 1h/24h/7d/30d simulations.
- [x] Measured performance with environment and limitations recorded.
- [x] GitHub Actions validation, tests, versioned exports and artifacts without publishing.
- [x] Linux export and launch.
- [x] Windows export and launch.
- [ ] Android APK and AAB build, install and device verification.
- [x] English documentation, measured report, remaining issues and readiness assessment.
- [x] [PR #12](https://github.com/SundreamSoftware/PoopClicker/pull/12) merged with approval. The default branch was renamed from `main` to `master`. No store release.

## Verification history

[Run 49196658260](https://github.com/SundreamSoftware/PoopClicker/actions/runs/49196658260) passed the reference checks, native tests, desktop exports, Android exports and a Windows headless launch. The emulator check, native touch feedback and exact PP persistence were added after that run. Use the report for the separate device and release status.

The [migration report](MIGRATION_REPORT.md) records 48/55 passed checks (87.3%). Manual export is required to preserve legacy data. The physical-device criteria stay open even when the emulator passes.
