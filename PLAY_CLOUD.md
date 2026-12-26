# PoopClicker cloud save – internal test

Keep PGS_WEB_CLIENT unset until the server is ready. This leaves the existing local Android purchase flow enabled. A cloud-enabled build needs Play Games authentication for purchases. Local gameplay remains available offline.

## Campaign pilot rollout

The pilot writes [schema 6](SAVE_SYSTEM.md#version-6-campaign-pilot). Roll out the compatible backend before distributing a pilot client. The previous server accepts only schema 5. Keep the existing collection and revision history.

1. Run `python3 -m unittest discover -s server/play` in the server dependency environment, then run `godot --headless --path godot --fixed-fps 60 --script tests/cloud_sync.gd` on an imported project. These tests use mocks and disposable saves.
2. Verify a v5 upload and a confirmed v5-to-v6 restore with a test player. Compare wallet debt, credited purchases, the last earned milestone, chest stock and progress. Check the first v6 write advances the same cloud revision. The server records `schemaVersion` alongside the existing receipt and balance fields.
3. Keep a second device on v5. A stale write should return the newer revision for comparison. An attempt to upload a v5 payload using the latest v6 revision must fail without changing the saved document or settling a receipt. A v5-only client must update before it can read v6.
4. On two v6 devices test a Flood, Prestige and a confirmed restore into R02. Check that the selected toilet, previous discoveries, active bonus timers and wallet survive a restart.
5. Before passing R02 F19 update both devices. The build from `d37b86c` also uses v6 but only understands the first era of R02. With a disposable profile, check that an older device receiving an F20+ save on conflict keeps its previous revision and cannot overwrite the newer progress.
6. Repeat with an R02 F90 save from `4234d9d8`. Check the F91 Flood, the Rocket Lavatory, then Prestige into R03. Compare the milestone wallet and the 50 archived discoveries after restore. Both builds use v6 but only the updated client understands R02 F91 and R03.
7. Upgrade both devices before the third Prestige. The build from `35cb0331` ends at R03 F100. Verify that reopening this save keeps its selected toilet, PP, purchases and wallet. Confirm Prestige once on one device. On the other, accept the newer cloud revision and restart. Expect R04 F0, 75 archived toilets, one active toilet, one GP grant and no duplicate GTP. Use a disposable profile for the stale-write check with the older build.
8. The build from `49a29715` (100029) ends at R04 F100. On two updated clients, confirm the fourth Prestige on the first and accept the newer revision on the second. After restart expect R05 F0, 100 archived toilets, Astronomer’s Shift selected, one GP grant and unchanged milestone rewards. On a disposable 100029 client, verify a stale write leaves the R05 cloud revision intact.

If rollout must stop, pause distribution and keep a v6-compatible backend and client reader. Reverting to a v5-only backend blocks future v6 writes. Do not automatically restore the pre-migration checkpoint over a newer cloud revision.

## Initial cloud setup

1. In Play Games project 98121133899 check Saved Games, the Android app-signing SHA-1 credential and the Game Server credential. Keep OAuth in external testing with the two QA accounts. Do not publish the game services yet.
2. Run `bash tools/play/pgs-setup.sh` in the trusted Cloud Shell checkout. Enter only the web client secret at the hidden prompt. This adds a Secret Manager version and a runtime binding for pc-orders only. Do not upload the JSON to GitHub. Verify Firestore denies client access to pc_saves_v1 and poopclicker_play_v1.
3. Deploy the reviewed backend with `bash tools/play/cloud-run.sh deploy-cloud`. Check Billing and refunds. The existing App Check token is required. Set GitHub Actions variable PGS_WEB_CLIENT to `98121133899-ilgn02qsv3udfvffob16jreadi473vam.apps.googleusercontent.com` before building the internal AAB.
4. Update 100013 in place on device A. Keep the existing install seed. Verify a manual upload succeeds. On device B sign into the same Play Games profile and confirm the comparison dialog. Check the exact balance, inventory, offline progress and bonus. Do not clear A until verified.
5. On a fresh QA profile buy 100 GTP, spend 30 and sync. Restore 70 on B and purchase another 50. Try uploading stale A, cancelling, reconnecting offline, switching accounts and requesting a refund. Inspect the Firestore revision, consumption and Saved Games snapshot independently.

## Boundaries

Cloud Run verifies the one-time authorization code and calls games applications.verify. Firestore is the restore source and commits progress, wallet counters and receipt ownership together. Saved Games holds a secondary copy after commit. Its offline cache cannot override the wallet. Do not fail over to a raw snapshot. A newer remote save requires explicit acceptance. Cancelling leaves local play available and uploads blocked until the player downloads again. No automatic merging of divergent gameplay or unrelated receipts.

Initial balance and gameplay rewards are client-reported. The server verifies subsequent balance arithmetic, purchase ownership and one-time bonus use, not every offline action. Existing paid saves must migrate on their original installation. Concurrent purchases on divergent branches need reconciliation before rollout. Manual file import is disabled on cloud builds. Review privacy, deletion and retention of progress and pseudonymous identifiers before public release.
