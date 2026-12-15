# Godot Android • Internal Testing

Use [the configuration guide](../PLAY_INTERNAL_PL.md) and a test-only device or profile. This checklist covers the existing Play package. Never paste receipts, raw device identifiers, player saves or payment details into public issues.

## Build and configuration

- [x] Compile the Android bridge and Google SDKs without credentials and validate the resulting bundle with bundletool.
- [x] Test offline signing with an ephemeral identity and reject a different upload certificate.
- [x] Verify local replay, failed writes, refunds, independent grants, legacy import, affected UI and economy with automated tests.
- [ ] Review the latest PR checks. Confirm the publisher identity, restricted WIF provider, protected environment and actual upload certificate.
- [ ] Check the deployed service, scheduled reconciliation, App Check provider, signed client restrictions and Firestore rules. An unauthenticated POST to /verify must return 403.
- [ ] Compare the eight products, prices, territories and app ownership in the consoles. Review the published privacy page, UMP messages, app-ads.txt, age range and store declarations.
- [ ] Add license testers and register AdMob test devices before distributing an internal build. Confirm a test payment instrument and test ad labeling.

## Android upgrade and hardware

- [ ] Export the Capacitor JSON before updating. Keep an independent copy. Use the same Play application, upgrade without uninstalling, import and compare balances, milestones, room, inventory and preferences. Restore durable orders from Play. Check failed imports leave the previous save intact.
- [ ] Test a fresh install and upgrade on an entry-level phone, an API 36 phone and a tablet. Include gesture navigation, cutouts, small widths, both languages, large balances, repeated taps, Back, audio focus, vibration and screen lock.
- [ ] Run `python tools/play/device.py --samples 120 --delay 10` while playing on one USB-connected physical device. Retain the numeric report privately. Compare PSS and graphics usage across room swaps, shop navigation, rewarded ads and 30/60 FPS. Record crashes, shader issues, thermal throttling and latency separately.
- [ ] Kill the process during save and purchase, restart offline, change connectivity, reboot and resume. Check one offline claim and one settlement. On an isolated profile verify backup restore on both sides of Android 12. Confirm only the main save and backup transfer and Analytics requires new opt-in. Auto Backup is best effort.
- [ ] Check the ad consent form, rejection, later change, load failure, dismissal, earned callback, repeated callback, ad removal, session caps and removal refund. Confirm automatic Analytics collection stays off before opt-in. Inspect Firebase DebugView after opt-in and withdrawal.
- [ ] Test all eight products with test instruments. Cover cancellation, pending approval, acknowledgement, consumption, repeat purchase, background delivery, account switch, restore on a second device and server rejection. Verify no second GTP grant on restore.
- [ ] Refund a test order and run the refund job. Resume the app, verify withdrawal once, verify the second sync is a no-op and retain independently earned Auto-Buy. Verify purchase after refund.
- [ ] Retain the anonymized results and build number. Record any unresolved case as open. Do not promote automatically.

## Economy and retention

- [ ] Compare a cohort with no ads or IAP and one with optional rewarded ads. Collect feedback after the first three rooms and at room 11. Record time to first Flush, first chest, first 2,000 GTP and the gap between room 11 objectives and room 12.
- [ ] For opt-in testers measure the percentage of distinct new installations returning on UTC days 1 and 7 after first open. Use the same build and segment, exclude developer accounts, report actual cohort size and include only installations with a complete observation window. Compare drop-off with feedback. Avoid inferring retention from bot sessions.
- [ ] Before production, complete the remaining device and service checks, review Data safety against actual network traffic and obtain explicit release approval.
