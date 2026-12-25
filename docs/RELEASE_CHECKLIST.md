# Godot Android • Internal Testing

Use [the configuration guide](../PLAY_INTERNAL_PL.md) and a test-only device or profile. This checklist covers the existing Play package. Never paste receipts, raw device identifiers, player saves or payment details into public issues.

## Inventory chests

- [x] Compare every room and shop draw on the same row and seed. Check both stock sources in one inventory row and one debit per draw.
- [x] Verify that opening during live events pauses the covered playfield and preserves the remaining time. Check that touches outside Skip animation leave the reel running.
- [x] Import pre-upgrade room stock with previously equipped decorations. Verify retained IDs, no new decorations, and no duplicate chests after reload.
- [ ] On a phone upgraded from Play 100023, check all three tiers during an event and verify the reward after a cold restart.

- [x] Verify the displayed odds and the entire weighted roll range for regular, silver and golden chests. Check that the matching key and chest are consumed once per grant.
- [x] Verify the revised GTP rows in both locales. For each tier, confirm that exactly 17% of draws pay more GTP than the chest and key cost together.
- [x] Check the release build for correct key, lid and reward presentation, skipping, reduced motion and repeat opening. Verify that the 45 chest-only items cannot be bought, earlier purchases survive and collected rarities pay the stated substitute.
- [ ] On a test Android device, check frame pacing and memory during repeated openings and verify the upgraded save after a process restart and cloud restore.

## Launcher and store graphics

- [x] Validate the 512 × 512 Play listing icon (RGBA, below 1 MiB), all launcher PNG dimensions, separate 432 × 432 Android layers and the seven Windows ICO entries; verify identical synced Android PNGs using `python3 -m unittest tools.play.test_icons`.
- [x] Inspect simulated circular and rounded-square adaptive masks; the artwork fits within the 66-unit safe zone.
- [ ] Inspect the installed launcher icon on a physical Android device (including alternate launcher shapes) and the exported Windows executable icon.
- [ ] Upload the reviewed Play listing icon and Steam shortcut/app icons in their respective consoles; verify the listings before publication.

## Android ads

- [x] Run the local ad bridge through both 15-minute boost buttons. Check one item per completed ad, distinct counters, minute timers, sixth attempts, UTC reset and migration of the old paired reward.
- [ ] On a registered Android test device, earn each of the four rewards five times. Exhaust Double Tap first and verify five Double Production claims remain on a fresh day. Check the skip and chest quotas, cancel before earning and restart during a countdown.
- [ ] Confirm the first four Flush results with ads loaded. Expect three impressions at most, none on the fourth or outside the Flush flow. Verify ad removal and a fresh session.

Repeat for the current build. The store-check workflow runs both plain JVM ad tests.

- [ ] At 15, 30 and 60 FPS wait on the result, then confirm. Expect at most one test ad after confirmation. Expect none after Back, skip, focus loss or backgrounding.

- [ ] Reproduce the delayed show after skipping Flush. Verify cancellation, late callbacks, expiry and recovery with an isolated Godot bridge.
- [ ] Verify missing dismissal recovery after the game window regains focus, including duplicate callbacks, no early release and unchanged frequency limits.
- [ ] Inspect the unsigned interstitial bundle with bundletool. Match the app ID, unit, native plugin, measurement flag and SDK components.
- [ ] Verify that the separately named test APK uses Google's sample app and sample interstitial and rewarded units. Check APK signature and alignment.
- [ ] On Android, verify the test ad label, back navigation, audio, focus changes, skip and close, repeated taps and offline play. Repeat with the approved store build on a registered test device.
- [ ] Check the actual UMP messages and privacy options, account status, target age, app-ads.txt and the Play ads declaration before serving ads.

## Room repairs

- [x] Compare repairs across all goal subsets, including partial placements and all eleven throne steps. Confirm the crest and mosaic colors on the actual room surfaces.
- [x] Check the trophy selector and throne assembly in English and Polish at 360×800 and 1280×800.
- [ ] Verify the lighting, mirror framing and touch controls on a physical Android device.

## Retention audit

- [x] Verify saved rolling limits, terminal dismissals, trigger counts, quiet states, import rejection and backup recovery. Render the offer and pace panels in Polish and English.
- [x] Exercise the opt-in boundary and the [offline metric report](RETENTION_PL.md) with synthetic data. Report insufficient follow-up separately.
- [ ] Verify on the signed test build that only the correct Play catalog is used. Check purchase and ad callbacks, season changes, Analytics opt-in and withdrawal on hardware. Review the updated privacy text against the published page, age settings and Data safety.
- [ ] Measure a cohort with real participants and complete observation windows. Compare 0, 1 and 2+ first-session interstitials while accounting for session duration and room progress.

## Economy 1.4 review

- [x] Compare the same offline and active reference players on the base commit and the proposed branch. Check early gates, critical hit share, the passive restart, the daily cap and new achievements.
- [x] Check v4 migration, current-round protection and v5 rejection tests. Verify duplicate grants, refund replay, season rollover and all six new product types with local test doubles.
- [x] Render the journal in Polish and English, compare room stages and check the purchase control after list updates.
- [ ] Repeat Android build verification for this revision and deploy the matching verifier catalog. Review the current-season purchase boundary and the first-purchase marker on a second device.
- [ ] Confirm real store prices, installation from the test track, refund delivery, consent, age settings, legacy key odds and the Data safety declaration. Check the GTP balance alert in the analytics project.
- [ ] Measure time to Flush 1/10/25, D1/D7/D30 retention, ad completion and payer conversion with real testers. Compare high room completion and two-minute sessions separately.

## Build and configuration

- [x] Compile the Android bridge and Google SDKs without credentials and validate the resulting bundle with bundletool.
- [x] Test offline signing with an ephemeral identity and reject a different upload certificate.
- [x] Verify local replay, failed writes, refunds, independent grants, legacy import, affected UI and economy with automated tests.
- [ ] Review the latest PR checks. Confirm the publisher identity, restricted WIF provider, protected environment and actual upload certificate.
- [ ] Check the deployed service, scheduled reconciliation, App Check provider, signed client restrictions and Firestore rules. An unauthenticated POST to /verify must return 403.
- [ ] Compare all 14 product IDs, including the legacy restore-only bundle, prices, territories and app ownership in the consoles. Review the published privacy page, UMP messages, app-ads.txt, age range and store declarations.
- [ ] Add license testers and register AdMob test devices before distributing an internal build. Confirm a test payment instrument and test ad labeling.

## Android upgrade and hardware

- [ ] Export the Capacitor JSON before updating. Keep an independent copy. Use the same Play application, upgrade without uninstalling, import and compare balances, milestones, room, inventory and preferences. Restore durable orders from Play. Check failed imports leave the previous save intact.
- [ ] Test a fresh install and upgrade on an entry-level phone, an API 36 phone and a tablet. Include gesture navigation, cutouts, small widths, both languages, large balances, repeated taps, Back, audio focus, vibration and screen lock.
- [ ] Run `python tools/play/device.py --samples 120 --delay 10` while playing on one USB-connected physical device. Retain the numeric report privately. Compare PSS and graphics usage across room swaps, shop navigation, rewarded ads and 30/60 FPS. Record crashes, shader issues, thermal throttling and latency separately.
- [ ] Kill the process during save and purchase, restart offline, change connectivity, reboot and resume. Check one offline claim and one settlement. On an isolated profile verify backup restore on both sides of Android 12. Confirm only the main save and backup transfer and Analytics requires new opt-in. Auto Backup is best effort.
- [ ] Check the ad consent form, rejection, later change, load failure, dismissal, earned callback, repeated callback, ad removal, session caps and removal refund. Confirm automatic Analytics collection stays off before opt-in. Inspect Firebase DebugView after opt-in and withdrawal.
- [ ] Test the 13 listed products and recovery of the legacy bundle with test instruments. Cover cancellation, pending approval, acknowledgement, consumption, repeat purchase, background delivery, account switch, restore on a second device and server rejection. Verify no second GTP grant on restore.
- [ ] Refund a test order and run the refund job. Resume the app, verify withdrawal once, verify the second sync is a no-op and retain independently earned Auto-Buy. Verify purchase after refund.
- [ ] Retain the anonymized results and build number. Record any unresolved case as open. Do not promote automatically.

## Economy and retention

- [ ] Compare a cohort with no ads or IAP and one with optional rewarded ads. Collect feedback after the first three rooms and at room 11. Record time to first Flush, first chest, first 2,000 GTP and the gap between room 11 objectives and room 12.
- [ ] For opt-in testers measure the percentage of distinct new installations returning on UTC days 1 and 7 after first open. Use the same build and segment, exclude developer accounts, report actual cohort size and include only installations with a complete observation window. Compare drop-off with feedback. Avoid inferring retention from bot sessions.
- [ ] Before production, complete the remaining device and service checks, review Data safety against actual network traffic and obtain explicit release approval.
