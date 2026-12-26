# Native game verification

## Five chapters through R05 F100

- [x] Run the configured main scene through 500 Flushes and four Prestiges. Force write errors before all 20 Floods, each F100, each Prestige and the six lifetime rewards. Replay every action. Check the persisted state after every successful transition and verify the 125 distinct, anchored images in `godot/tests/era_campaign.gd`.
- [x] Check PP upgrade retention, zero production, active stock timers, both ad counters, GTP debt, purchase history, old cycles, bad imports and recovery in `era_save.gd` and `cloud_sync.gd`.
- [x] Check 25 chapter generator unlocks, PP upgrade availability, MAX, AutoBuy, boost isolation, the 15-room bonus cap and large amounts in `era_balance.gd`. Reproduce the [campaign replay](docs/ERA_BALANCE.md) separately from CI.
- [x] Load a synthetic R02 F19 save from `d37b86c`, fail and retry the F20 transition, verify the 100 GTP credit once at lifetime 150 and reject a stale cloud revision.
- [x] Continue the synthetic R02 F90 run from `4234d9d8` across F91 and the second Prestige through R03 F100. Check lifetime 200, 225 and 250 grants after reload and reject invalid chapter transitions.
- [x] Load a synthetic R03 F100 save from `35cb0331`, retry a failed third Prestige, verify the ×1,000 factor and preserved account, then reload after buying each R04 generator and recover the R04 F100 backup.
- [x] Import the R04 F100 fixture from `49a29715`, force a failed write and retry the fourth Prestige. Verify that the player gains 5 GP only once, retains 477 GTP and starts R05 with a ×10,000 multiplier. Reload after buying each R05 generator and recover the final save from backup.
- [x] Check all five album tabs in PL and EN, cancellation, confirmation, notation and final cap in `era_interface.gd` at 320×568 and 390×844. With a display, run each of the following from the Godot directory using an existing private output folder.

```sh
godot --fixed-fps 30 --script tests/era_interface.gd -- --capture /path/to/frames
godot --fixed-fps 30 --script tests/era_campaign.gd -- --capture /path/to/frames
```

- [ ] Before release, repeat the [cloud checks](PLAY_CLOUD.md#campaign-pilot-rollout) on two Android devices. Upgrade v5 and v6 profiles at the old limits, verify offline and rewarded callbacks, and check restore after the fourth Prestige into R05 with both clients updated. Verify stale writes from the old build are rejected.

## Legacy flush-only toilets and independent boost inventory

- [x] Run all 100 Flushes without completing repairs or switching rooms. Check exact gates, refusals before each threshold, one signal per grant, final selection, old saves and breakthrough retention in `tests/room_campaign.gd`.
- [x] In `tests/campaign_ui.gd`, check the single list, disabled final teaser, new and restored games, and Royal Bathroom entry at Flush 100 without parts. Exercise PL and EN at 320×568, 360×800 and 1280×800.
- [x] Check Boosts shortcuts with and without active timers, separate store groups, partial consumption of legacy pairs, save/reload, expiration and daily caps in `tests/panel_ux.gd`, `tests/panels_suite.gd`, `tests/expansion.gd` and `tests/retention.gd`.
- [ ] On Android, check the installed build with an older save and a real rewarded callback. Activate one effect, restart and use the other.

## Offer and retention checks

The main test command includes the retention regression. To capture the same fixtures, run the following from the repository root with a display. The store bridge is local to the test. Prices in the images are fixtures.

~~~bash
godot --path godot --audio-driver Dummy --fixed-fps 60 --script tests/retention.gd -- "$PWD/artifacts/godot/retention"
python3 -m unittest discover -s tools/play
~~~

Check card size and dismissal, the badge, current and next pace, expiry, date, and premium shop navigation on 320×568, 360×800 and 1280×800 in both languages. The [closed test procedure](docs/RETENTION_PL.md) covers real observations.

## 1.4 economy and display

The default suite includes `tests/expansion.gd` and `tests/journey_display.gd`. On a graphical desktop, run the following from the repository root. The tour uses a private save and staged checkpoints. Portrait and desktop recordings should use matching window override and capture dimensions.

```bash
mkdir -p artifacts/godot/journal
godot --path godot --fixed-fps 24 --script tests/journey_display.gd -- "$PWD/artifacts/godot/journal"
godot --path godot --fixed-fps 24 --write-movie "$PWD/artifacts/godot/tour.avi" --script tests/journey_display.gd -- "$PWD/artifacts/godot/journal" movie
godot --path godot --fixed-fps 60 --script tests/room_decor.gd
```

See [the simulator profiles and comparison](ECONOMY.md#economy-140) for the numerical test matrix.

## Fast regression run

Run from the repository root on Linux with Git, Python 3 and the Godot 4.7.2 editor on PATH. The first run downloads the pinned GUT 9.7.1 source. See [BUILD.md](BUILD.md) for installing the editor and export templates.

```bash
tools/godot/test.sh
```

The runner uses an isolated XDG data directory. It imports the project, parses all first-party GDScript files with the engine, executes the six GUT entry points and verifies their names and JUnit results in `artifacts/godot/test/gut.xml`. Scene and presentation checks follow in separate engine processes. Review the process output for assertion counts inside each suite. JUnit reports the wrapper assertions only. A nonzero exit, missing suite, engine error or failed check fails the job.

| Runner | Regression coverage |
| --- | --- |
| [Economy](godot/tests/economy_suite.gd) | Big arithmetic, formatting and extreme levels, cost and affordability, manual and automatic orders, income, effects, combo, repeated taps, Flush, Royal and FPS invariance |
| [Progression](godot/tests/progression_suite.gd) | UTC tasks, streaks, break capacity, missions, Daily Dump, four live events, aliases, all 30,000 chest roll positions, reward credits, individual achievement and skin conditions |
| [Persistence](godot/tests/persistence_suite.gd) | Legacy save replay, malformed data, backup rotation, interrupted claims, import, reset, rollback, repeated resume and absence caps |
| [Platform](godot/tests/platform_suite.gd) | Missing SDKs and simulated provider outcomes, failed commits, callback identity, consent, rewards, notifications and cloud transfers |
| [Session](godot/tests/session_suite.gd) | Earn, spend, idle, streak, suspend, double claim, normal progression through first Flush, cold load, reset, import |
| [Panels](godot/tests/panels_suite.gd) | Commands through native buttons and tabs, purchase modes, settings, repeated navigation and deferred cleanup |
| [Scene](godot/tests/ui_smoke.gd) | Live entry scene, purchases, navigation, geometry, EN and PL, boosts, events, timed trial, offline modal, transfer and reset |
| [Presentation](godot/tests/presentation.gd) | Keyboard and two-finger inputs, duplicate mouse suppression, trial tap feedback, face progression, reduced motion, frame caps, audio stream data, target catch, chest and Flush frame sequences |
| [Interaction](godot/tests/interaction.gd) | Modal confinement, reset protection, Space, trial expiry, offline choices and import preview |
| [Interstitial](godot/tests/interstitial.gd) | Confirm Flush result, skip, Back, reduced motion, focus, consent, expiry, failure and stale callbacks with a fake SDK. See [Android checks](PLAY_INTERNAL_PL.md#weryfikacja-reklamy-po-spłukaniu). |
| [Reward motion](godot/tests/reward_motion.gd) | Three chest tiers, reward receipts, skipped and reduced animation, keyboard, touch and duplicate input |
| [Event field](godot/tests/event_field.gd) | Covered time, full-height drops, per-catch receipts, variable inspection bands, 20,000 seeded draws per event and boss inventory totals |
| [Audio](godot/tests/audio.gd) | Loop selection, volumes, playback priorities, saved preferences, mute and suspend |
| [Panel UX](godot/tests/panel_ux.gd) | Guided purchase, achievement filtering, Royal navigation, time and odds displays |
| [Wallet layout](godot/tests/wallet_layout.gd) | Narrow windows, large values, text sizes and reachable controls |
| [Wardrobe](godot/tests/wardrobe.gd) | Appearance IDs, preview and distinct rendered backdrops and characters |
| [Campaign](godot/tests/room_campaign.gd) and [curve](godot/tests/flush_curve.gd) | Gates, staged rewards, 11 parts, throne, coronation, veteran migration and extreme values |
| [Vault](godot/tests/vault.gd) | Combined room and inventory stock, touch opening, v4/v5 migration, 45 cosmetic unlocks, completed pools, key exchange, deferred claims and counter limits |
| [Room art](godot/tests/room_decor.gd) and [motion](godot/tests/facial_motion.gd) | Distinct room states, inactive legacy decorations, gaze, blink, frenzy, reduced motion and animation timing |
| [Campaign UI](godot/tests/campaign_ui.gd) | Real main scene with isolated saves, PL/EN phone and desktop layouts, navigation, purchases, chest rewards, room variants and throne assembly |
| [Free credits](godot/tests/gtp_balance.gd) | Payout rounding, mission caps, trial rollover, achievement total, prices and refunds |
| [Skin ownership](godot/tests/skin_perks.gd) and [income](godot/tests/perk_income.gd) | Direct purchases, aliases, optional save fields, profile swaps, projected and credited PP, offline caps and event snapshots |
| [Skin UI](godot/tests/skin_ui.gd) | PL and EN filters, free paths, duplicate warnings, button stability, buying, equipping and switching |

For rendered perk checks run `godot --path godot --fixed-fps 60 --script tests/skin_ui.gd -- --capture "$PWD/artifacts/godot/perks"` on a display. The test uses isolated 1280 × 800, 360 × 800 and 320 × 568 windows.

For timed active and offline scenarios run the optional [campaign simulations](CAMPAIGN.md#reproducible-simulations). These longer scripts are separate from CI. To record the campaign interface in a graphical session, run `godot --path godot --fixed-fps 60 --script tests/campaign_ui.gd -- --capture "$PWD/artifacts/godot/rooms"`. The visual tests use seeded progression states. They do not measure natural play time.

### Desktop regression checks

The native runner also executes two focused checks. For the edge scan and rendered input test use the following commands in a graphical session.

```bash
godot --path godot --script tests/portrait_edges.gd
godot --path godot --fixed-fps 60 --script tests/purchase_stability.gd
```

[Portrait edges](godot/tests/portrait_edges.gd) checks 15 full textures and their thumbnails. The renderer inspects all 15 silhouettes at 205, 336 and 650 px. [Purchase stability](godot/tests/purchase_stability.gd) drives mouse presses through the actual viewport and compares playfield, navigation, scroll, purchase target and focus on every frame. Run with a fixed time step for reproducible receipt durations.

The Windows job runs the unmodified export once headless. Its second launch uses a temporary override and the [capture script](tools/godot/desktop_capture.gd) to load the exported main scene with an isolated save. Inspect the render log and four PNG files in the windows-smoke artifact. A driver warning alone does not establish a successful visual test.

## Independent reference checks

Use Node 24 for development against the retained TypeScript source. Keep a clean working tree before regenerating the catalog. Review any reference changes separately from runtime fixes.

```bash
npm ci
npm run ci
npm run e2e:install
npm run e2e
node --experimental-transform-types scripts/godot-economy.mjs --check
node --experimental-transform-types scripts/godot-progression-reference.mjs --check
node --experimental-transform-types scripts/godot-save-reference.mjs --check
node --experimental-transform-types scripts/godot-catalog.mjs
git diff --exit-code -- godot/data/catalog.json
```

The stock Playwright configuration uses the Pixel 7 Chromium device profile. A second desktop run can use the same test file with the Desktop Chrome profile. Both profiles exercise the original game. Test the exported native game separately.

The comparison uses fixed clocks, forced outcomes where required and identical input snapshots. Compare numeric PP within relative tolerance 10⁻¹⁰ and discrete results directly. The four horizon cases integrate production from one constant generator profile. The 500-tap test drives domain commands, independent of OS input delivery. Keep physical multi-touch and long-running consumption tests separate. See [ECONOMY.md](ECONOMY.md).

## Long session replay

```bash
godot --headless --path godot --script tests/month.gd
```

[The month runner](godot/tests/month.gd) starts 30 fresh sessions in one process. It simulates 120 seconds per UTC day in 100 ms steps with five taps per second, attempts a purchase every ten seconds and a Flush every week. Each day starts from disk and claims any offline offer and the daily streak exactly once. It checks the stored taps, lifetime PP mantissa and exponent without tolerance, session count, balance sign and prestige count. This exercises the real save writer and clock boundaries. It does not measure continuous 30-day operation. The long runner is separate from quick iteration.

## Display and performance

Use a working graphical session for frame captures and rendered profiling. The capture runner instantiates the main scene, changes real window dimensions, advances the game clock and directly selects test states for rare situations. It saves the viewport after rendering. These images do not verify a particular mobile OS or GPU.

```bash
godot --path godot --script tests/ui_smoke.gd -- --capture "$PWD/artifacts/godot/screens"
for suite in presentation interaction panel_ux reward_motion event_field wardrobe; do
    godot --path godot --script "tests/$suite.gd" -- --capture "$PWD/artifacts/godot/screens" || exit 1
done
godot --path godot --script tests/profile_scene.gd
godot --headless --path godot --script tests/profile_economy.gd
godot --headless --path godot --script tests/profile_persistence.gd
godot --headless --path godot --script tests/profile_progression.gd
```

For reproducible software-rendered comparisons use the same display size, driver, audio driver, FPS cap and idle system load. Record frame time percentiles, memory, device, processor, renderer, engine build and sample size. Do not compare memory-backed filesystem timings directly with phone flash writes.

The [playtest ledger](docs/godot/UX_FIXES.md) records the display and audio measurements. The wardrobe runner needs a rendered session for image uniqueness checks. In headless mode it verifies state and resources only.

## Before distribution

- Extract the desktop archive into an empty directory. Keep the PCK next to the executable. Start offline, dismiss the tutorial, earn 15 PP or more, buy Plunger Intern, wait for production, switch language and relaunch. Check both the inventory and the PP balance. On Windows and Linux test window resizing, F11, focus changes, keyboard shortcuts, scrolling and audible sound.
- The CI Android smoke script uses only a new API 35 x86-64 emulator with a debug APK. It checks Back, taps, backgrounding, the on-disk checksum, persisted input and a higher session count after a forced process restart. Review the PNG and log artifacts. An emulator cannot validate haptics, vendor lifecycle restrictions, thermal limits or the production signing identity.
- Install on small and large physical Android devices. Check notches, gesture insets, font scale, touch targets, fast taps, audio interruptions, vibration toggles, task switching, screen lock, process death, restart after reboot and no double claims. Run a prolonged session on low-end hardware with battery, frame timing and storage traces.
- Rehearse a signed update on a disposable device using a real exported legacy JSON and an independent backup. Verify currencies, unlocks, timers, active event, paid entitlements and return income before any rollout. Ensure existing players can export before replacing their installed app.
- Execute the live provider and privacy matrix in [PLATFORM_INTEGRATIONS.md](PLATFORM_INTEGRATIONS.md). Verify both failure and recovery with real sandbox identities. Check platform data mappings, receipts, restored purchases, refund handling and conflicting saves before enabling live services.

## Fitting room and tap cadence

- [x] Open Collection → Wardrobe in English and Polish at 320×568, 360×800 and 1280×800. Check paging, collection and rarity filters, all four accessory slots, undo and touch dragging.
- [x] Begin with the equipped collection items. Replace only the skin, then mix both collections in both directions. Equip, reload and clear a debug look. Check older v5 saves, invalid slot IDs, existing purchases, bonuses and the GTP balance.
- [x] In Linux release, preview everything and wear owned classic items together. Reject unowned or preview-only selections in both UI and session. Recheck ownership on save restore, import and refund.
- [x] Drive 1,260 game taps across all integer rates from 1 to 20 CPS on three outfits. Switch glasses at peak and check reduced motion and release.
- [x] Use `--all-pairs` on a display to render 72 skins × 84 costumes. Sample the body beneath 37 facial landmarks for each of the six poses. Check accessory bounds and eyewear clearance with each costume and without one.
- [ ] Verify on a physical Android device, including texture memory and input latency at high CPS.

The headless suite runs the three wardrobe scripts. For render captures and an independent release check, install the matching Linux release template and run from the repository root on a display. The release runner copies the executable and PCK to a temporary directory. Omit CAPTURE_DIR for headless release checks.

```bash
out="$PWD/artifacts/godot/fitting"
mkdir -p "$out"
godot --path godot --fixed-fps 60 --script tests/wardrobe_cps.gd -- --all-pairs --capture "$out/cps"
godot --path godot --fixed-fps 60 --script tests/wardrobe_ui.gd -- --capture "$out/debug"
godot --headless --path godot --export-release Linux "$out/PoopClicker.x86_64"
CAPTURE_DIR="$out/release" tools/godot/test_wardrobe_release.sh "$out/PoopClicker.x86_64"
```

After changing a skin silhouette or the order of the original skins, regenerate the scanline table with `godot --headless --path godot --script "$PWD/tools/godot/bake_wardrobe_profiles.gd"`. Run `godot --headless --path godot --import` before the display checks.

## Updated collection and timed inventory boosts

- [x] Run `tests/wardrobe.gd` on a display. Check 59 unique appearances, 44 distinct atlas cells, 2,400 three-layer selections, 585 headgear cut lines and 15 uncut skins with kernels.
- [x] On a display, run `godot --path godot --fixed-fps 60 --script tests/portrait_edges.gd -- --all-skins`. Inspect the rendered shoulder boundaries and neckline on 39 outfits and the kernel coverage on Corny Poop. Use all 15 skins at both texture sizes. Without the flag the check uses Pearl.
- [x] The same display test compares both cheeks against the corresponding bare skin. Use Lava at both texture sizes in Collection, plus Lava and Magma in Wardrobe. Check Taco, Gamer, Vampire and Toilet Tycoon. Keep mean absolute RGB error below 0.02 per cheek on the 0–1 scale.
- [x] Reproduce with Lava, Taco Poop, Royal Ruby, Phoenix pin and Golden Chalice. Compare the rock texture below the eyes at rest and at the highest expression. Remove and reapply the costume and check that the cracks stay in place.
- [x] Select Corny Poop with and without accessories. Check that the kernels sit inside the silhouette and the complete swirl and facial rig keep their original size and position. Check all six expressions and run the playfield at each integer speed from 1 to 20 CPS.
- [x] With the garment hidden, check both cheeks at three heights between the eyes and shoulders. With the garment visible, check for gaps across the join up to 116 units either side of centre in the 400-unit frame. Compare all 40 outfits at 480 × 480 with the classic skin, Pearl, and a peak expression with an accessory.
- [x] For Void, CEO, Gamer, Holographic, Multiverse, Schrödinger and Toilet Tycoon, extend the gap check to both sides at 130 units. Hide the body and sample the garment alone at the centre and at offsets of 100, 120 and 148 units on both sides. For the new Multiverse and Toilet Tycoon folds, use 115 instead of 120 and add samples at 35 and 54 respectively. Check that the shoulders reach past the cheeks and the front edge stays below the mouth at 20 CPS.
- [x] Compare the two new collars against f4ec9c6 on the classic skin, Pearl and a peak expression with an accessory. Verify that only these six of 177 collection renders change and run both outfits at every integer speed from 1 to 20 CPS.
- [x] In the same test, hide the skin and check the front edge of the vampire cape and nuclear neck seal at the centre and three mirrored pairs of points. Require transparency above the edge and opaque cloth or metal below it. Verify the mask clears on unequip.
- [x] Check the wizard, devil, vampire and nuclear collars at rest and at peak tapping speed. In `tests/skin_ui.gd`, verify the diver appears under the original inventory ID in both languages with its 450 GTP price and offline perk.
- [x] Run `tests/wardrobe_cps.gd`. Check 37 brow, eye and mouth samples for each of the 15 original bodies, 40 costumes and six poses, in addition to the v12 cases.
- [x] Exercise the six GTP offers and both orders of activation. Check duplicate use, separate daily limits, expiry, partial offline income, refunds, a Starter Pack arriving mid-boost, restore and both resets in `tests/expansion.gd`.
- [x] Verify PL/EN inventory actions, separate counters, paused timers, independent expiry and combined rewards in `tests/panels_suite.gd`. Confirm layout in a rendered run at 320×568, 360×800 and 1280×800.
- [ ] Check texture memory, interaction and frame pacing on a physical Android device.

## Wardrobe and navigation regression

- [x] Godot 4.7.2 headless, tools/godot/test.sh passed on the wardrobe branch. The three-layer skin_ui.gd passed 594 checks across PL and EN at 320×568, 360×800 and 1280×800.
- [x] Drag a label and a purchase button using mouse and simulated touch. Verify scrolling without spending GTP. Check Back, independent layers, removal and reload.
- [x] Verify claimable awards appear first without filtering, additive bonuses, single-source deduplication and frozen rewards.
- [ ] Verify native Android gestures and rendered costume alignment on a physical device. The Linux display run used Mesa llvmpipe.
- [x] Check PP, Auto-Buy, upgrade, trial, helper, album, season, Royal and pipe visibility. Panel UX passed 63 checks.
- [x] Verify 404 skin checks and 129 income checks including snapshot and material purchase cases. Render Wood, Pirate and Coffee together at 414×896. Inspect the accessory list and requirements.

### Menu v5 review

- [x] Inspect portrait navigation, store and wardrobe on the 4.7.2 compatibility renderer (408×850, Polish, isolated fixture).
- [ ] Inspect Android smoke artifacts (808×1680) for Play, Shop, Boosts, Rewards, Collection and More.
- [ ] Check the platform store, restore and rewarded placements against a licensed device before release.

Use tests/economy_suite.gd for upgrade quotes and tests/panels_suite.gd for EN/PL
routes. The Android launch smoke captures the navigation rail after checking the
cold restart. It does not purchase anything or exercise a live billing account.

### Menu v5 follow-up
- [x] Verify stored boosts charge once, preserve stock on failed use and consume once on success (expansion suite).
- [x] Check both chest routes and both boost routes on six sizes in Polish and English (UI smoke).
- [ ] Review the new Android tab captures and verify real store flows separately.

### Independent chest shop and premium card
- Exercise key-first, chest-first and repeated purchases, exact debits, insufficient funds, save round-trip and counter overflow in the vault and progression tests.
- Compare the [reward table](ECONOMY.md#chest-rewards) with the in-game odds for all three tiers. Check that zero-weight rows cannot win and each completed cosmetic pool gives one Double Production item of the matching duration.
- Combine room and purchased chests. Check one row per tier, room stock spent first, one matching key per draw and unchanged equipment. Open during an event and verify the remaining time on return.
- Open each tier with normal and reduced motion. Tap outside **Skip animation** and verify playback continues. Skip, reload and verify that the displayed reward was credited exactly once.
- Restore v4 and v5 saves with partly and fully collected decorations. Verify the previous unopened stock, inactive legacy equipment and no repeated awards on a second load.
- Restore a v5 backup containing a former GTP purchase from the chest pool. Confirm that release builds can wear the owned piece and the shop cannot sell it again. Reject an unknown table version without replacing the live save.
- Check the featured card with the test catalog in retention. Navigation must not request payment. Production prices require a connected store with eligible products.

### Flush strip and stock rewards
- Panel UX checks progress, exact preview FP and non-destructive navigation to confirmation.
- Retention exercises the four inventory ad buttons, cancellation, stale and duplicate callbacks, independent 60-second timers, fifth and sixth attempts, restart and UTC rollover. Persistence covers paired grants from Play 100024, split counts, an invalid timer and recovery from an older backup.
- Expansion checks both short-skip payouts and bundle replay protection. Real rewarded ad delivery and Play purchases require separate device testing.

### Daily rewards and pack migration checklist

- [x] Two streak cycles, full event budget, daily settlement, duplicate prevention and reroll.
- [x] Old and current grants using the same product IDs, shared bonus eligibility, ledger reload, refunds and cloud validation.
- [ ] Android sandbox purchase and pending-order recovery across versions, Play price and metadata validation.

### Standard Collection and Android version
- Run wardrobe_policy.gd and wardrobe_ui.gd on isolated data. Check all 145 entries, 92 individual GTP debits, 45 chest-exclusive IDs (15 skins, 15 costumes and 15 accessories), the single Abyssal Lord transaction and the day-seven reward.
- Run the panels suite with a synthetic build code. On an internal Play install compare Settings against the deployed version name and code.
- With a Play license tester, verify the localized Cosmic Lord price, one grant, restore without consumables and revocation. Test with the verifier deployed first.
