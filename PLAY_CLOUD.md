# PoopClicker cloud save – internal test

Keep PGS_WEB_CLIENT unset until the server is ready. This leaves the existing local Android purchase flow enabled. A cloud-enabled build needs Play Games authentication for purchases. Local gameplay remains available offline.

1. In Play Games project 98121133899 check Saved Games, the Android app-signing SHA-1 credential and the Game Server credential. Keep OAuth in external testing with the two QA accounts. Do not publish the game services yet.
2. Run `bash tools/play/pgs-setup.sh` in the trusted Cloud Shell checkout. Enter only the web client secret at the hidden prompt. This adds a Secret Manager version and a runtime binding for pc-orders only. Do not upload the JSON to GitHub. Verify Firestore denies client access to pc_saves_v1 and poopclicker_play_v1.
3. Deploy the reviewed backend with `bash tools/play/cloud-run.sh deploy-cloud`. Check Billing and refunds. The existing App Check token is required. Set GitHub Actions variable PGS_WEB_CLIENT to `98121133899-ilgn02qsv3udfvffob16jreadi473vam.apps.googleusercontent.com` before building the internal AAB.
4. Update 100013 in place on device A. Keep the existing install seed. Verify a manual upload succeeds. On device B sign into the same Play Games profile and confirm the comparison dialog. Check the exact balance, inventory, offline progress and bonus. Do not clear A until verified.
5. On a fresh QA profile buy 100 GTP, spend 30 and sync. Restore 70 on B and purchase another 50. Try uploading stale A, cancelling, reconnecting offline, switching accounts and requesting a refund. Inspect the Firestore revision, consumption and Saved Games snapshot independently.

## Boundaries

Cloud Run verifies the one-time authorization code and calls games applications.verify. Firestore is the restore source and commits progress, wallet counters and receipt ownership together. Saved Games holds a secondary copy after commit. Its offline cache cannot override the wallet. Do not fail over to a raw snapshot. A newer remote save requires explicit acceptance. Cancelling leaves local play available and uploads blocked until the player downloads again. No automatic merging of divergent gameplay or unrelated receipts.

Initial balance and gameplay rewards are client-reported. The server verifies subsequent balance arithmetic, purchase ownership and one-time bonus use, not every offline action. Existing paid saves must migrate on their original installation. Concurrent purchases on divergent branches need reconciliation before rollout. Manual file import is disabled on cloud builds. Review privacy, deletion and retention of progress and pseudonymous identifiers before public release.
