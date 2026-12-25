# Platform integrations

**Local operation verified on Linux with Godot 4.7.2. Live service verification is pending on every platform.** The normal project and build jobs include no store SDKs, accounts, API credentials or live product configuration. They can run offline. Installing an SDK, compiling a wrapper and completing a transaction on a real account are separate checks.

## Runtime boundaries

The application owns one `PlatformService` node for its lifetime. `GameSession` injects the current save accessor, the durable write function and the shared catalog. A failed initialization never grants an item or impersonates a successful sign-in. Controls are exposed by capability.

| Component | Responsibility |
| --- | --- |
| `AuthenticationService` | Steam initialization with the configured App ID, Play Games automatic check and explicit sign-in |
| `AchievementService` | Map completed local IDs to provider IDs, batch Steam integer stats, retry rejected submissions |
| `LeaderboardService` | Optional Play Games all-time Daily Dump best. The original weekly grade is calculated locally |
| `CloudSaveService` | Transport a bounded save envelope after explicit user action |
| `PurchaseService` | Play product discovery, buy, resume, restore, apply grants, deduplicate receipts and settle |
| `AdvertisementService` and `AdSlot` | UMP privacy flow, consent-dependent SDK initialization, full-screen ad callbacks and caps |
| `RewardRules` | Shared boost eligibility, effects and persistent cooldowns |
| `AnalyticsService` | Local event signal, tap aggregation and opt-in Firebase dispatch |
| `ReminderService` | Android permission timing and localized reminder scheduling |

Edit `godot/platform/policy.tres` in the Inspector for platform flags, public identifiers, achievement/stat mappings, ad timing and boost parameters. Defaults are declared in `common/platform_policy.gd`. Supply production configuration to an isolated build workspace. Keep keystores, service files and private keys outside git. The SHA-256 save checksum protects against corruption. It cannot establish purchase legitimacy.

## Internal Android build

The protected export compiles the [Java bridge](tools/play/native) directly against the installed 4.7.2 Godot template. It uses Play Billing 9.2.1, Google Mobile Ads 25.6.0, UMP 4.0.0 and Firebase BoM 35.3.0. The entry point is SundreamStore. A single event signal passes only public product metadata, verification decisions, token digests and SDK state to GDScript. The normal QA export remains independent. Use [the current instructions](PLAY_INTERNAL_PL.md).

## Historical plugin audit

Reviewed on 2026-12-14. These versions informed the adapters. Each listed wrapper has an MIT license. The linked upstream projects and their release histories distinguish maintained sources from archived mirrors. Google SDKs and Valve's SDK have their own terms. Retain the applicable notices and check redistribution requirements before adding binaries to a product.

| Target and upstream | Version or inspected commit | Compatibility and evidence |
| --- | --- | --- |
| [Godot Google Play Billing](https://github.com/godot-sdk-integrations/godot-google-play-billing/releases/tag/3.3.0) | 3.3.0, `e494f37`, July 2026 | Godot 4.2+ according to the plugin, compiled against 4.5.1. Play Billing 9.1.0. Checked native response dictionaries, purchase options and signal names |
| [Godot Play Game Services](https://github.com/godot-sdk-integrations/godot-play-game-services/tree/0563b5499c12cbd391ba0af94dde0031f534998b) | 3.4.0 metadata, `0563b54`, November 2026 | Godot 4.3+, built against 4.5.1. Latest inspected source includes a newer Android export path fix. The editor plugin must register its autoload |
| [Poing Studios AdMob](https://github.com/poingstudios/godot-admob-plugin/releases/tag/v5.1.0) | 5.1.0, `615974e`, September 2026 | Release reports tests through Godot 4.7.2. Inspected full-screen events, UMP and privacy form callbacks in the current monorepo |
| [Godotx Firebase](https://github.com/godot-x/firebase/tree/4cbe0806510024617b096893060ddea5ddc077fe) | 3.1.0 metadata, `4cbe080`, July 2026 | Targets Godot 4.7 and Android API 24+. Checked Analytics and Core methods. Shorter maintenance history warrants a device trial |
| [Notification Scheduler](https://github.com/godot-mobile-plugins/godot-notification-scheduler/releases) | 6.0 metadata, [source](https://github.com/godot-mobile-plugins/godot-notification-scheduler/tree/ad3b8b42fcd0440b75e3f1659192e9730da8a246) `ad3b8b4`, November 2026 | Upstream reports Godot 4.7 testing. Checked second-based delay, channel, callback and Android permission APIs |
| [GodotSteam GDExtension](https://godotengine.org/asset-library/asset/2445) | 4.24, Steamworks SDK 1.65, November 2026 | Listed for Godot 4.4+. [Active distribution](https://codeberg.org/godotsteam/godotsteam/releases). No native load or Steam client test here |

An isolated 4.7.2 scene loaded nine upstream scripts, including BillingClient, the Play sign-in, achievements and snapshots clients, the Firebase export script, AdMob rewarded loader, interstitial and UMP scripts, and NotificationScheduler. The standalone `--check-only` command cannot resolve the Play Games autoload in its client scripts. A scene run with the plugin autoload registered loaded those scripts successfully. These checks cover script loading only. Android AAR linking, actual JNI callbacks, account states, retailer prices, permissions, overlays, network delivery and device behavior remain unverified.

## Android free-to-play

The staged manifest registers the application-specific bridge. Missing credentials block a release build. Do not add a second Billing, UMP, Firebase or AdMob plugin.

### Billing

Register one-time single-quantity products by appending the IDs below to pl.sundreamsoftware.poopclicker with a period. Only one eligible option is supported per product. The price and text come from Play.

| Local ID | Type | Grant |
| --- | --- | --- |
| `remove_ads` | Durable | Disable interstitials |
| `gtp_small`, `gtp_medium`, `gtp_large`, `gtp_huge`, `gtp_mega` | Consumable | 30, 80, 180, 380 and 800 GTP. The first grant per size adds 15% rounded up. Previous orders use their original amounts. |
| `toilet_tycoon_pack` | Durable bundle | Remove interstitials, 250 GTP and the `toilet_tycoon` skin |
| `convenience_pack` | Durable bundle | Available after one Flush. Auto-Buy, remove interstitials, four extra offline hours within the existing cap and one extra Bathroom Break slot. A previous 2× multiplier survives. New grants leave production unchanged |

The app checks the Play response, package, SKU and quantity. The [server](server/play) checks App Check, the application and the purchase through productsv2. It binds a first delivery to an obfuscated installation identifier. Firestore atomically reserves the token digest. A local save must succeed before the server may consume or acknowledge. Outstanding Play purchases are queried at startup and resume. A confirmed durable order may be restored on a new installation without repeating the currency grant. If storage is lost before settlement, a pending grant can require support or a refund. Keep that case in hardware tests.

A scheduled Cloud Run job reconciles Voided Purchases. The app checks recorded digests on startup, restore and resume. Revocation removes paid perks, preserves independent Auto-Buy and subtracts the delivered currency up to the available balance. Spent currency is not converted into debt. It does not roll back downstream purchases or provide a server-authoritative game economy. Manual saves, clocks and existing offline balances remain locally editable. No purchase token is stored in the ledger.

### Advertising and analytics

Use the approved AdMob publisher, two real units and registered test devices. The app ID is in the manifest and the unit IDs in the packaged policy. The privacy policy is accessible independently of UMP.

- UMP must complete and allow ad requests through canRequestAds(). Errors leave advertising disabled. A required privacy options form is reachable from Settings.
- Only a matching earned callback authorizes a reward. Dismissal, failed load, stale IDs and duplicate callbacks cannot grant progress. Earned callbacks received during suspension resume after the game state is active.
- The rewarded AdMob unit serves four placements. Each view grants one inventory item. Double Tap (ad_tap), Double Production (ad_x2) and the production skip (ad_skip) each last or cover 15 minutes. A regular chest (ad_regular) comes without a key. Each placement has its own 60-second timer and five grants per UTC day. Premium claims bypass the ad SDK and timer while retaining the daily caps.
- Interstitials require a preloaded ad and explicit confirmation of the Flush result. Skip, Back and reduced motion suppress the attempt. Start at the first Flush and count up to three impressions per session. Active events, Frenzy and Remove Ads suppress them.
- Firebase App Check protects the purchase API. Analytics collection defaults to disabled and requires a separate user opt-in and the UMP gate. Ad-related analytics permissions remain denied. A manual import resets opt-in. Verify cold starts, revocation and DebugView on device.

### Play Games and reminders

Configure `godot_play_game_services/game_id` on both Android presets and enable `android_game_services`. Map local achievement IDs to published standard Play achievement IDs. Enable Saved Games in the service console and `android_cloud` in policy for manual transfers. Only configure `android_leaderboard` if an all-time high-score board is provisioned. The weekly grade requires no account.

The optional Notification Scheduler plugin uses a localized channel from API 26 onward and requests notification permission only after three sessions and a Bathroom Break claim. Reminders use IDs 1001 through 1004. Targets are the next Bathroom Break, incomplete daily challenges and unclaimed streak at 22:00 UTC, and eight hours away with a positive historical PPS. Foreground resume and opt-out cancel scheduled reminders. Verify permission denial, reboot delivery, OEM battery policies and channel re-entry on hardware.

## Steam premium and offline play

The desktop policy loads no ad provider or Play billing. `desktop_premium` makes the original optional reward actions directly available without an ad. Grant values and use limits remain unchanged. Review their frequency and effective progression speed separately before choosing commercial balance. No paid-only bundle or currency pack is silently granted. Auto-Buy remains obtainable for GTP. The weekly Daily Dump grade stays local, with no fabricated online ranks.

| Optional action | Rule on Android after an earned callback and desktop on use |
| --- | --- |
| Double offline | Apply the staged award twice in one claim |
| Daily reroll | One per UTC day under the original challenge rules |
| Income boost | 2× idle for five minutes |
| Instant income | Current PPS times 60 |
| Golden Shower | Spawn the original Golden Rain event when free |
| Event retry | Advance the next random deadline while respecting the one-minute activity floor |

The last four actions each have a separate persistent ten-minute cooldown. A new Steam microtransaction provider would need its own product policy, backend and purchase flow. Desktop microtransactions are disabled.

Install the GDExtension matching the export architecture with licensed Steamworks redistributables. Leave automatic Steam initialization off because the service calls `steamInitEx` with embedded callbacks. Set the assigned `steam_app_id`, map `steam_achievements` to published API names and `steam_stats` to increasing integer counters. Validate the stat definitions before enabling them. A missing plugin, zero App ID or offline account leaves local gameplay intact. Configure quota and files in Steamworks and set `steam_cloud` for manual [Remote Storage](https://partner.steamgames.com/doc/api/ISteamRemoteStorage). Verify enabled and disabled cloud, offline mode, overlay, reconnect, stats and achievements on both Windows and Linux.

## Save conflicts and iOS

The `poop-clicker` cloud slot carries the same JSON envelope as [local export](SAVE_SYSTEM.md). The UI asks before overwriting cloud data and again before replacing local progress from a download. The transport limits size to 512,000 bytes. Snapshot conflicts fail closed and need explicit reconciliation. No provider automatically merges progress or currencies. Validate conflict resolution, cross-device ownership and rollback with two real devices before enabling cloud.

For iOS, attach Game Center authentication and achievement callbacks to the same service composition, route StoreKit transactions through a dedicated validated purchase adapter and transfer the save envelope through iCloud. Apple-specific SDK bindings, signing, privacy settings and tests have not been implemented. No Apple capability is advertised in the current UI.

## Local verification

`godot/tests/platform_suite.gd` runs without external accounts and covers absent services, receipt replay, paid grants, save rollback, notification schedules, analytics opt-in, ad limits, earned versus dismissed callbacks, premium boosts and cloud transfer using test-only provider doubles. See [TESTING.md](TESTING.md) for the suite command. A separate local GameSession exercise delivered a fixture for 180 GTP through the real save writer and confirmed 180 GTP after reopening. No purchase, ad impression, cloud upload or store publication was performed against a live provider.
