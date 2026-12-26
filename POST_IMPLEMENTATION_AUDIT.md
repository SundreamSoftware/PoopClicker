# POST_IMPLEMENTATION_AUDIT

## R05 · 2026-12-26

[Google Play Internal run 29](https://github.com/SundreamSoftware/PoopClicker/actions/runs/51947659384)
published version 100029 from `49a29715` after the merge of PR #40. It ends
at R04 F100. This separate branch unlocks the Observatory after a fourth
Prestige. I matched the 25 IDs, English and Polish toilet names, eras,
Flush thresholds and five generator names and gates against the 250-toilet
workbook. Earlier generator definitions and prices are unchanged.

| Verification | Observed result |
|---|---|
| Campaign | Godot 4.7.2 on Xorg/Mesa passed 5,064 checks in each of two runs. I compared 158 pairs of screenshots, including all 125 toilets. All pairs matched. The test funds each goal and forces write failures at the reset gates during 500 Flushes including 20 Floods, plus four Prestiges. R05 F100 keeps the album accessible and blocks progression to R06. |
| Album and store | Five translated tabs overflowed on the narrow Polish layout. I reduced the gaps and horizontal padding. With all five tabs visible, PL and EN at 320×568 and 390×844 passed 5,948 headless checks and 6,296 Xorg/Mesa checks with 348 screenshots. Each of 20 pointer inputs opened the expected chapter. The tests purchased all five R05 generators through the shop. |
| Regression | The full headless regression passed, including 4,906 campaign checks. All six GUT suites and four Node reference checks passed, including 323 economy vectors. The reference catalog did not change. |
| Economy | At four taps/s during three 10-minute sessions per day, the [campaign replay](docs/ERA_BALANCE.md) took 285 min 30 s of active play in R05. Keeping the same route and omitting only the new generators took 330 min. Neither run included ads, events or spending GP or GTP. |
| Saves | A synthetic 100029 account at R04 F100 retained its selected Beacon in the Void and purchases until confirmation. A forced write failure preserved the original file. The retry kept 477 GTP and increased lifetime GP from 15 to 20 once. All 29 backend tests and 15 Play tooling tests passed. |

The save format remains v6. The new client loaded and rewrote 202 prior
R04 checkpoints and restored 40 v5/v6 histories. With simulated sign-in
and Firestore, new writes succeeded, retries were deduplicated and stale
uploads were rejected at all 202 R05 checkpoints. These cover every F0–F100
state with and without generator purchases. Version 100029 kept its local
slot and revision when offered a later chapter. Real two-device sync
remains a check for the production release. R05 has not been published.

## R04 · 2026-12-26

The [internal release of PR #39](https://github.com/SundreamSoftware/PoopClicker/actions/runs/51942666015)
uses `35cb0331` and version code 100028. That client ends at R03 F100.
This branch adds the third Prestige and the route from Night Watch to the
Intergalactic Throne. I compared IDs 76–100, PL and EN names, chapter,
era, Flush thresholds and all five new generator names and gates with
the 250-toilet workbook.

| Verification | Observed result |
|---|---|
| Campaign on Godot 4.7.2, Xorg/Mesa | 4,045 checks passed. The project entry scene displayed 100 different anchored toilets and persisted 400 Flushes including 16 Floods, plus three Prestiges. The test funds each goal, forces write failures at the gates and retries the actions. At R04 F100 the player can use the album and cannot reset into R05. |
| Interface | 4,132 headless and 4,404 Xorg/Mesa checks passed in PL and EN at 320×568 and 390×844. The test captured 272 screenshots and verified the ×1,000 preview, four album tabs, the final goal and all five R04 shop purchases at the exact price. |
| Regression and reference | Six GUT suites passed, including 323 economy vectors. The four Node reference checks passed. The reference catalogue stayed unchanged. In eight simulations, all 2,400 steps through R03 matched the results from `35cb0331` for time, goals and reported production. |
| Economy | In the [campaign replay](docs/ERA_BALANCE.md) at four taps/s during three 10-minute sessions per day, R04 took 324 active minutes. Removing the five new generators from the same route increased that time to 364 minutes. The test omits ads, events and spending GP or GTP. |
| Persistence | 28 backend tests and 15 Play tooling tests passed. The original R03 F100 fixture kept its selected seat until Prestige. A failed write preserved the local state. After one successful Prestige the wallet stayed at 477 GTP and lifetime GP increased from 10 to 15. |

With simulated player identity and Firestore, the v6 client saved and
restored 202 R04 checkpoints across F0–F100 with and without the new
generators. Stale writes could not replace them. The 100028 client refused
the newer chapter and retained its local slot and revision. A separate
check covered 36 histories with pre-campaign cycles. Update all clients
on the account before the third Prestige. Two-device restore on live Play
and real purchases remain unverified. R04 has not been published.

## R02 finale and R03 · 2026-12-26

Baseline `4234d9d8` from PR #38, published to Google Play internal testing as
100027. The expansion on this branch continues from R02 F90. I compared
IDs 46–75, both localized names, chapter, era and unlock thresholds
with the toilet catalogue. All 30 matched.

| Verification | Observed result |
|---|---|
| Campaign on Xorg/Mesa, Godot 4.7.2 | 3,026 checks passed. The entry scene displayed 75 distinct rooms and persisted 300 Flushes including 12 Floods, plus two Prestiges. Failed writes and retries granted no duplicate rewards. The paired Charon seat kept the character in frame after resizing. |
| Interface | 2,092 headless and 2,292 Xorg checks passed in PL and EN at 320×568 and 390×844, including both Prestige previews, confirmation, the R03 limit, milestone grants and generator display. |
| Regression and reference | All six GUT suites passed, including 323 economy vectors. The four Node reference checks passed. The original catalogue stayed unchanged. |
| Economy | All [eight campaign runs](docs/ERA_BALANCE.md) reached R03 F100 and bought all six new generators. Through R02 F90 the 1,520 transitions matched the previous version in time, target and displayed PP/s. With four taps/s and three 10-minute sessions daily, the extension took 7 h 10 min 20 s of active play. |
| Saves and Play | 27 backend and 15 Play tooling tests passed. A v6 fixture from the old F90 limit continued through the F91 Flood and the second Prestige. The tests cover the wallet, migration, failed imports, backups and stale revisions. |

With mocked Firestore and player identity, 222 v6 checkpoints between R02
F91 and R03 F100 survived a round trip, with and without purchases of the
new generators. Stale writes from the F90 client failed for all 222.
The backend still accepts v5 and v6. Update all clients before passing R02
F90. This branch has not been published. Live Play restore across two
physical Android devices and real purchases remain unverified.

## R02 eras 2–4 · 2026-12-25

Baseline `d37b86c` from PR #37. The route now reaches R02 F90. I checked the
15 new IDs, PL and EN names, eras and unlock thresholds against rows 31–45
in the toilet catalogue. The old F19 cap is preserved as a save fixture.

| Verification | Observed result |
|---|---|
| Campaign on Xorg/Mesa, Godot 4.7.2 | 1,540 checks passed. The project entry scene displayed 45 distinct seats. All 190 Flushes and one Prestige persisted. Failed writes and repeated actions granted no duplicate items or GTP. |
| Interface on Xorg/Mesa | 1,004 checks passed in PL and EN at 320×568 and 390×844. Checked the Flood previews, reset confirmation and cancellation, nine chapter generator icons, milestone rewards and the F90 limit. |
| Regression and reference | Six GUT suites passed, including 323 economy vectors. The four Node reference checks passed. The original catalogue stayed unchanged. |
| Economy | [Seeded replay and comparisons](docs/ERA_BALANCE.md). At 4 taps/s with three 10-minute sessions daily, the baseline and final runs both reached R01 F100 in 570 active minutes and R02 F19 in 640. R02 F90 took 935 min 40 s in the final run. |
| Saves and Play | 26 backend tests and 15 Play tooling tests passed. The F19 fixture continued at F20. Crediting 100 GTP at lifetime 150 changed a debt of 23 to a balance of 77 exactly once. |

With mocked Firestore and player identity, the old client could not replace
any of the 71 newer checkpoints from F20 to F90 on a stale revision. I repeated
the check with and without purchases of the three new generators. This checks
revision handling. The server does not validate individual campaign unlocks.
Both clients use v6, so update all devices before going beyond F19. A local
downgrade is unsupported. Real device restore, billing and live services were
outside these tests. No release or backend deployment was performed.

## Era pilot · 2026-12-25

Baseline `edc39f2` on `master`. The branch entry scene enables R01 through
F100 and R02 through F19. The test runner checks both the earlier native
scene and the configured project entry point. The earlier reference economy
and generated TypeScript fixtures stay unchanged.

| Verification | Observed result |
|---|---|
| Godot 4.7.2, `tools/godot/test.sh` | All six GUT suites passed, including 323 reference economy vectors. All scripted regressions and four new pilot suites passed. |
| Project entry scene | 631 checks headless. 665 with OpenGL on Xorg, including 30 distinct paintings, selection, chapter archive and narrow album layout. |
| UI and notation | 388 checks headless, 436 on Xorg. PL and EN, 320×568 and 390×844, normal and scientific notation, all six generator icons, reset previews and cancellations. |
| Save transactions | 119 Flushes including four Floods, plus one Prestige. Reloaded every checkpoint. Forced a failed write at all four Floods, F100 and Prestige and rejected repeated transitions. |
| Cloud and Play | 25 server tests and 15 Play tooling tests passed. Simulated stale-device conflicts and v5 to v6 migration. No production service calls. |
| Reference data | Node 24 economy, progression and save comparisons passed. Regenerating the archived catalog left it unchanged. |
| Economy | [Measured pace, parameters and reproduction](docs/ERA_BALANCE.md). The reference profile reached F100 in 570 minutes of active play. The replay excludes event rewards, ads, GTP and paid gear. |

### Remaining release checks

These are Linux tests. The Xorg run uses the compatibility renderer. No signed
Android build, account-backed cloud restore or real rewarded-ad callback was
tested for this change. Deploy the compatible server before distributing a v6
client. Check migration from a previous internal installation and cloud
recovery on two physical devices. Preserve v6 support during any rollback.
For legacy saves with a completed breakthrough the pilot maps to R02 and caps
local progress at F19. Cycle history, highest F and earned account benefits remain.

## Historical audit

Branch: `cursor/retention-progression-expansion-44b8`  
PR: https://github.com/SundreamSoftware/PoopClicker/pull/1  
Date: 2026-08-08

## Implemented

- Real Daily Dump (60s, countdown, normalized scoring, claim idempotency)
- Event scheduler (`nextRandomEventAt` / `nextGoldenPoopAt`) — no per-frame spawn RNG
- Per-event mechanics via `eventSystem` + `EventOverlay` (golden, rain, TP storm, plumber CPS band, clog/mega phases, burrito/quake, mystery choice)
- Auto-Buy system + UI toggle when unlocked
- Flush start bonus = post-flush PPS × minutes; `eventBonusPercent` via `milestoneEventBonus`
- Streak cycle increments only on day-7 wrap (not on break)
- Daily crit scaling + rewarded reroll exclusions
- Frenzy lifecycle (`frenzy_started` / `frenzy_completed` + `frenzy_complete` challenge)
- Modular `PoopCharacter` + `skinsVisual` + `WorldStage` procedural worlds
- Procedural `AudioManager` (SFX + music layers) synced to settings
- AdMob / UMP / Billing architecture (`createAdService`, consent, IAP catalog, restore)
- Analytics wired into `GameEngine.fromStorage({ analytics })` with Firebase on native
- Notifications scheduler + delayed permission prompt helpers
- Android package smoke tests for `pl.sundreamsoftware.poopclicker`
- CI: PR-only + Android assembleDebug artifact; `android-release.yml` workflow
- Economy simulator profiles + expanded content/ads/billing/UI/time tests
- Debug APK removed from git (CI artifact instead)

## Bugs fixed

| ID  | Priority | Category           | Description                                                   | Status   |
| --- | -------- | ------------------ | ------------------------------------------------------------- | -------- |
| F01 | P0       | ECONOMY            | Flush start bonus used `100 * minutes` instead of PPS×time    | RESOLVED |
| F02 | P0       | BUG                | Event spawn `Math.random() < 0.002` per rAF frame             | RESOLVED |
| F03 | P0       | ANALYTICS          | Analytics sink not passed into GameEngine singleton           | RESOLVED |
| F04 | P0       | MONETIZATION       | Native packages missing from package.json → CI typecheck fail | RESOLVED |
| F05 | P1       | RETENTION          | Streak cycle increased on break                               | RESOLVED |
| F06 | P1       | INCOMPLETE FEATURE | Daily Dump demo random score                                  | RESOLVED |
| F07 | P1       | ECONOMY            | `eventBonusPercent` unused                                    | RESOLVED |
| F08 | P1       | MISSING FEATURE    | Auto-Buy unlock flag only                                     | RESOLVED |
| F09 | P1       | ANDROID            | Instrumented test expected `com.getcapacitor.app`             | RESOLVED |
| F10 | P1       | DEVOPS             | APK committed to repo                                         | RESOLVED |
| F11 | P1       | TESTING            | `frenzy_complete` never progressed                            | RESOLVED |
| F12 | P1       | ECONOMY            | Daily reroll could duplicate templates                        | RESOLVED |

## Gameplay improvements

- Scheduled random events with cooldowns and luck/progression modifiers
- Boss/catch/CPS-hold events instead of generic tap counters for all types
- Normalized Daily Dump scoring independent of run tap power
- Auto-buy conservative purchase decisions on a 1.5s tick

## Game feel improvements

- Layered SVG/CSS character with face states + CPS animation variants
- Toilet + world environment presentation
- Floating rewards with pooling limits (existing floating numbers)
- Procedural SFX with tap variants; music frenzy/event layers
- Haptics retained on tap/crit

## Event implementations

| Event              | Runtime                                        | UI                        |
| ------------------ | ---------------------------------------------- | ------------------------- |
| Golden Poop        | floating target                                | EventOverlay catch        |
| Golden Rain        | multi floating + intensity                     | multi catch               |
| Toilet Paper Storm | pooled falling rolls                           | catch                     |
| Plumber Inspection | CPS band 4–6                                   | TOO SLOW/PERFECT/TOO FAST |
| Clogged Toilet     | health/taps                                    | boss bar                  |
| Mega Clog          | 3 phases                                       | boss bar + phase          |
| Burrito Rush       | timed tap boost mode                           | banner                    |
| Toilet Quake       | production mult + shake (reduced-motion aware) | banner                    |
| Mystery Flush      | awaiting choice + reveal                       | mystery cards             |

## Skin/asset implementations

- `skinsVisual.ts` modular accessories/VFX/animation variants
- Status vocabulary: FINAL / PROCEDURAL_FINAL / TEMPORARY / MISSING
- Corny / Diamond / Cyber / 404 / Black Hole etc. have distinct procedural layers
- Classification: **PROCEDURAL_FINAL** (not FINAL raster art)

## World implementations

- `WorldStage` + `worlds.css` palettes/props/animated elements per world id
- Worlds still grant production bonuses; visuals now change with `currentWorldId`

## Retention systems

- Daily challenges (scaled, reroll exclusions)
- Streak + saver + correct cycle
- Bathroom Break charges
- Daily Dump real minigame
- Next-goal UI (max 2)

## Monetization

- Stub for web/test; Capacitor AdMob on native Android
- UMP consent init before ads.init (non-blocking on error)
- Rewarded placements + interstitial gates (frenzy/event/session age/remove_ads)
- IAP: remove_ads, GTP packs, toilet_tycoon_pack; `applyIapGrant` idempotent
- **Native Play Console IDs / keystore still env/secrets-dependent**

## Analytics

- Engine receives `createAnalytics()` sink
- Aggregated taps; retention/product events listed in `docs/ANALYTICS.md`
- Firebase on native via dynamic import

## Notifications

- Capacitor local notifications wrapper + Memory scheduler for tests
- Prompt deferred via `shouldPromptForNotifications` after engagement moments

## Economy validation

- Deterministic profiles through 100 flushes in `tests/economy/economySimulation.test.ts`
- Asserts first-purchase speed, first-flush window, late-game no hard wall

## Android

- Package `pl.sundreamsoftware.poopclicker`
- Instrumented smoke asserts correct package
- PR CI runs `cap sync` + `assembleDebug` + uploads artifact
- Release workflow: `android-release.yml` (manual)

## Tests

- 135 Vitest tests (systems, monetization, UI, time, economy, content, engine, e2e journey, Android config)
- Lightweight E2E: `tests/e2e/coreJourney.test.ts` (tap→buy→flush→restore + Daily Dump idempotency)
- Local: format, lint, typecheck, test, build, Android app + test APK assembly green
- Emulator: MainActivity + Capacitor bridge/WebView instrumented smoke green

## CI

- Prefer `pull_request` + `workflow_dispatch` (no duplicate push+PR on feature branches)
- Concurrency cancellation enabled
- Android compile on PR
- **Main validation GREEN** — https://github.com/SundreamSoftware/PoopClicker/actions/runs/31256380011
- **Android emulator smoke GREEN** — https://github.com/SundreamSoftware/PoopClicker/actions/runs/31256380065
- Open P0: **0** · Open P1: **0** (remaining items are P2/P3 ops/polish)

## Manual validation

| Area                    | Result                                                                                                              |
| ----------------------- | ------------------------------------------------------------------------------------------------------------------- |
| Web build               | Verified (`npm run build`)                                                                                          |
| Unit/integration tests  | Verified (135 pass)                                                                                                 |
| Android `assembleDebug` | Verified locally (BUILD SUCCESSFUL)                                                                                 |
| Android emulator launch | **PASS** — MainActivity, Capacitor bridge, visible WebView                                                          |
| Browser game-feel pass  | **PASS** — hero character+toilet, world background, taps, Daily Dump Start (no demo), Shop/IAP, Collection settings |
| Physical Android device | **NOT VERIFIED ON PHYSICAL DEVICE**                                                                                 |

Screenshots (agent run): play hero, daily, shop, collection under `/opt/cursor/artifacts/screenshots/`.

## Remaining issues

| ID  | Priority | Category     | Description                                                                     | Evidence                                                  | Recommended fix              | Verification  | Status   |
| --- | -------- | ------------ | ------------------------------------------------------------------------------- | --------------------------------------------------------- | ---------------------------- | ------------- | -------- |
| F20 | P2       | MONETIZATION | Production AdMob/IAP store IDs need Play Console + release env (`VITE_ADMOB_*`) | Debug uses Google test IDs when unset — by design         | Set secrets for release      | Device ad/IAP | OPEN     |
| F21 | P1       | GAME FEEL    | Browser smoke                                                                   | Modular character, worlds, daily/shop/collection verified | Continue device pass         | Browser       | RESOLVED |
| F22 | P2       | ANALYTICS    | Firebase needs `google-services.json` for real emission                         | Plugin no-ops without config                              | Add Firebase Android config  | Logcat        | OPEN     |
| F23 | P2       | PERFORMANCE  | Event target DOM vs canvas on low-end                                           | Overlay absolute buttons                                  | Profile mid-tier Android     | FPS storms    | OPEN     |
| F24 | P2       | UX           | Auto-buy cheapest heuristic only                                                | `decideAutoBuy`                                           | Preference weights           | Economy sim   | OPEN     |
| F25 | P3       | ASSETS       | Procedural only (PROCEDURAL_FINAL)                                              | assetManifest                                             | Commission FINAL art         | Visual QA     | OPEN     |
| F26 | P2       | ANDROID      | Physical device run not executed; emulator smoke is green                       | No physical device in agent                               | Install v1.0.1 APK on device | adb           | OPEN     |

## New findings

- CI typecheck failed when native packages were imported but not listed in `package.json` (F04) — fixed by adding deps + `firebase` peer.
- Analytics wiring regressed during mid-flight GameEngine rewrite (F03) — fixed.
- Android CI workflow briefly regressed to web-only — restored.
- v1.0.0 startup crash: missing Google Mobile Ads application-id metadata caused process termination before MainActivity. Fixed in v1.0.1; see `docs/ANDROID_STARTUP_INCIDENT.md`.

## Recommended next actions

1. Close F21 with browser/device smoke (tap states, 6 skins, 5 worlds, all events once).
2. Configure production AdMob + Play Billing product IDs; keep test IDs for debug.
3. Add `google-services.json` for Firebase Analytics emission.
4. Install v1.0.1 on physical Android hardware and run the device matrix.
5. Generate a signed AAB after release secrets are configured.
