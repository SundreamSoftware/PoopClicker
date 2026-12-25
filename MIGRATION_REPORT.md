# Poop Clicker migration report

## Separate rewarded boosts (base 223004b, Play 100024)

In the original store, one simulated earned callback added a `timed0` pair and consumed one shared claim. The store now offers a 15-minute ad reward on each of the Double Tap and Double Production cards. The two quotas and minute timers are independent. Previous paired rewards count toward both quotas for the day they were earned. The save remains at schema 5.

Godot 4.7.2 on Linux passed 299 headless retention checks, 321 rendered retention checks and 86 rendered panel checks. An isolated touch test passed 102 checks across Polish and English at 320×568, 360×800 and 1280×800. The test bridge supplied the earned callbacks. Live AdMob delivery and a Play upgrade on a physical Android device remain unverified.

## One chest draw per tier (base 31f4713, Play 100023)

On the original build's source, a single simulated touch at 808 × 1680 produced no reel for any of the three room chests. Each of the three store chests had a 28-card reel. A second touch anywhere skipped either sequence. The Android smoke test previously stopped at the inventory tab.

The updated game uses the same table and receipt for both sources. The decoder preserves historical decoration data and the exact stock available before the upgrade. It handles a full old decoration pool once, without suppressing new milestone grants. Daily task completion still pays 20 GTP and is labelled as a bonus.

Verified in Godot 4.7.2 on Linux with isolated profiles.

- The vault suite passed 1,121 checks, including all 42 rows for both sources, v4/v5 imports, exhaustion of old pools, combined counts, touch and explicit skip.
- The reward and interaction suites passed 1,882 and 64 checks. Separate runs at 404 and 1280 pixels opened a chest during each of the four events. The remaining event time was unchanged after a seven-second interruption, and each saved profile retained its pending event.
- The Android smoke script now seeds an earned key and chest on a fresh emulator, captures the reel and result, and checks the reserved GTP payout. A physical phone and a Play upgrade still require verification.

## Chest rewards and collection access (base 642ef47)

The [inventory table](godot/data/balance/chest_drops.json) keeps the 42 rows and 45 unique cosmetic IDs from the prototype. The approved rebalance after `a8e233a` changes the first three GTP payouts in each tier and swaps the first two weights. Row order is unchanged, so existing preview indices remain valid. See [the economic rules](ECONOMY.md#chest-rewards) for quantities and compensation.

The three rooms, key tracks and hinged lids in [assets/vault](godot/assets/vault) are WebP renders from the supplied mockup. The key track uses 49 cells of 264 × 248 and the lid uses 25 cells of 408 × 402 per tier. [ChestStage](godot/motion/chest_stage.gd) composites these layers with localized labels, the live reward strip and the receipt in Godot. Reduced motion skips the two animation sheets. The three boost medallions also come from the supplied artwork. The game has no HTML runtime dependency.

Verified with Godot 4.7.2 on Linux using isolated player profiles.

- The native runner passed six GUT suites and 29 standalone scripts. The progression suite enumerates every position in all three 10,000-point distributions. The wardrobe tests reject direct purchases of the 45 pieces and restore earlier purchases of those IDs.
- The Linux release export started offline. The release wardrobe policy and UI suites passed 1,351 and 4,214 checks. After the rebalance a disposable release copy on Xorg with Mesa llvmpipe passed 58 presentation, 1,881 reward motion and 1,347 vault checks including captures. The vault suite verifies the nine revised payouts in the shop in Polish and English at 320 and 1280 pixels.
- Exhaustive rolls pay 217,000 / 545,500 / 1,318,000 direct GTP per 10,000 openings of each tier. Exactly 1,700 positions per tier exceed the combined shop price of a chest and key. All boost, key and cosmetic rows match `a8e233a`.
- Inspected all three inventory openings in a 540 × 960 capture at 30 fps. The capture used seeded draws for a production item, GTP and a legendary skin. No capture controls ship in the game.

Physical Android performance, upgrades through Play and live account sync were not tested in this run.

## Flush-only toilet progression and boost inventory (base 06a3f3d)

The native game previously overrode three archived gates, required two repairs and kept three more destinations behind a breakthrough. The route now reads the 15 thresholds from [expansion.json](godot/data/balance/expansion.json). Sorting leaves the original vault and album indices intact. Previously unlocked destinations remain accessible even below the revised thresholds. Room repairs still award cosmetics, parts and chests. The best unlocked bonus continues to apply. Golden Delta grants 120% at 85 and the Royal Bathroom has a 75% room bonus at 100. The separate permanent milestone at 100 still applies.

The store and inventory group Double Tap and Double Production by effect and display independent counters and timers. A stored pair from a reward, coupon or earlier save retains its unused half. The player can use either effect first. The original ad placement and its quota are shared across the pair. Already running global bonuses keep their original deadline.

Godot 4.7.2 on Linux passed 1,035 room checks, 2,078 Flush curve checks and 1,226 rendered campaign UI checks. A separate local fixture exercised a rewarded pair across six PL/EN viewport combinations with 588 checks. After starting Double Tap, the second item stayed available. Starting Double Production 65 seconds later left 13m55s and 15m on the two timers. Rendering used Mesa llvmpipe. These checks used private saves and a local reward path. Physical Android upgrades and live reward delivery remain unverified.

## Preserve skin detail at classic collars (base aa0239e)

The classic costume shader sampled the paint using the same compressed coordinates as the silhouette. At the bottom of the face it spread one row of rock texture across roughly five rows. The new skin atlas also sampled a short range of rows at the chin. Both skin families now use their bare portrait coordinates for the central texture. Only the projected edges and mask adapt to the collar. The shader clips the hat without shifting the portrait. The collection and wardrobe render at the same integer art coordinates before scaling.

On Godot 4.7.2 with Mesa llvmpipe the 32 new comparisons failed before the fix and passed afterward. On full-size Lava with Taco Poop, mean absolute RGB error against the bare skin fell from 0.1504 to 0.0021 on the left cheek and from 0.0840 to 0.0016 on the right. The full portrait test passed 6,994 checks.

A separate diagnostic compared both cheeks on all 72 skins × 39 classic garments. With shadows, three right cheeks under Holographic Poop exceeded 0.02 (Milk Foam, Cow and Hologram, maximum 0.0230). Isolating the painted texture by suppressing the contact shadow in the diagnostic brought all 5,616 readings below 0.02. The game retains the collar shadow. The HTML fitting room passed all 2,808 pairs with shadows enabled.

The six GUT tests, 29 headless scripts, display tests for wardrobe, facial motion and UI, and Linux release checks passed. The cadence run covered 1–20 CPS, 6,048 rendered pairs and all four accessory slots. I verified the rebuilt table byte for byte. I did not test a physical Android device.

## Mixing both wardrobe collections (base e5dea9c)

The Godot fitting room only listed 145 new pieces. The original equipment screen supported one accessory. The v14 HTML reference combines both collections in six slots. Collection → Wardrobe now offers 72 skins, 84 costumes and 48 accessories. Glasses, neckwear, pins and held items have independent slots. Changing one part starts from the active look and preserves the other five parts.

Debug can wear all 204 pieces. Release can preview them all and wear owned classic items together. The 145 new items remain preview-only in release. The six-slot appearance leaves perk-bearing equipment, purchases and currency unchanged. Save v5 requires no format change. Invalid or unavailable looks fall back to the player's collection gear, including after imports and refunds.

Mixed outfits use the target costume's cut and a scanline table for mapping the source skin. Rebuilding the table produced the same bytes. In 60 comparisons with v14 (20 sets without a face, at rest and at peak expression), I corrected horizontal banding and both classic pin positions. Small differences remain in antialiasing and facial details. All 177 original collection reference renders matched the previous revision.

Godot 4.7.2 on Linux with Mesa llvmpipe passed the following checks.

- Six GUT tests, 29 headless scripts and the display runs for wardrobe, facial motion, skin UI and portrait edges.
- 6,048 rendered skin and costume pairs with 37 coverage samples per facial pose across six poses. The accessory test checked the layout of all 48 accessories with all 84 outfits and with no costume. These automated checks do not constitute a manual visual review of every combination.
- 1,260 playfield taps at 1–20 CPS across three looks, including two mixed outfits with four accessories. The combined cadence, capture and layout run passed 54,832 checks.
- Debug and Linux release each passed 905 access and save checks. The PL/EN UI runs at 320×568, 360×800 and 1280×800 passed 3,716 debug checks and 3,096 release checks with release captures enabled.

I did not test a physical Android device.

## Corn kernels on the full skin (base 886f05d)

Corny Poop now adds 13 pieces of corn to the selected skin. The transparent overlay replaces the cob and leaves in the same atlas cell. Equipping it preserves the full swirl and face geometry. The costume slot, achievement and bonus stay the same. The sheet uses lossless compression to preserve neighbouring tiles.

On Godot 4.7.2 with Mesa llvmpipe the updated Pearl test detected eight issues with the old cob. The new layer passed 535/535 checks on Pearl and 6,962/6,962 across the collection. All 15 skins kept their silhouette and face bounds at both texture sizes. Only the three Corny Poop renders changed in a comparison of 177 images. The playfield passed 420 taps at 1–20 CPS, rotating the skins and four accessories.

The six GUT suites, 29 headless scripts and display runs for wardrobe, facial motion, CPS, skin UI and wardrobe UI passed. The Linux release passed 632 policy checks and 2,376 UI checks. I did not run the build on a physical Android device.

## New Multiverse and Toilet Tycoon collars (base f4ec9c6)

The previous shoulder adjustments left a flat band beneath the cheeks. Both outfits now have new painted lower halves with raised sides, a visible inner fold and a lower front edge. The two replacement frames use the original headgear. Only these two inventory IDs use the new two-cell sheet. The body samples each new neckline directly for its contact shadow. I removed the obsolete suit mask and the two shoulder offsets.

On Godot 4.7.2 with Mesa llvmpipe the updated Pearl test failed 36 checks on f4ec9c6 and passed 533/533 on this revision. The full display run passed 6,932 checks on 600 skin and outfit pairs at both texture sizes. Of 177 collection renders at 480 × 480, only the six renders of these two outfits changed. I inspected both at rest, on Pearl and at peak expression with an accessory.

Both outfits passed playfield runs at every integer rate from 1 to 20 CPS (840 taps total). Six GUT suites, 29 headless scripts and the wardrobe, facial motion, CPS, skin UI and wardrobe UI display tests passed. The Linux release passed 632 policy checks and 2,376 UI checks. I did not test a physical Android device.

## Shoulder fit on seven collection outfits (base 089bb5d)

The Void, CEO, Gamer, Holographic, Multiverse, Schrödinger and Toilet Tycoon outfits now wrap around the sides of the cheeks. Each uses its own shoulder width and rise. The hood, box and green suit have separate front edges that hide the lining behind the skin. The shoulder transform also positions the contact shadow. It leaves the headgear, mouth position, centre fastenings and hem in place.

On Godot 4.7.2 with Mesa llvmpipe the expanded Pearl test failed 86 assertions on the base commit and passed all 525 after the fix. The full `portrait_edges.gd -- --all-skins` run passed 6,812 assertions covering 600 pairs at both texture sizes. I compared 21 pairs of 480 × 480 renders at rest, on Pearl and with an accessory at peak expression. The remaining 156 renders were pixel-identical to the base commit.

Each of the seven outfits passed a playfield run at every integer rate from 1 to 20 CPS (2,940 taps in total). All six GUT suites, 29 headless scripts and the five display tests for wardrobe, facial motion, CPS, skin UI and wardrobe UI passed. The Linux release passed 632 policy checks and 2,376 UI checks. I did not test a physical Android device.

## Cheek contour on the original 40 outfits (base a610b1f)

The previous mask cut into the painted outline at eye level and exposed the background above some collars. The shader now follows the skin's own transparent edge. It bends only the outer cheeks and trims the lower tier behind the shoulders. The face centre, costume art and v12 rendering path are unchanged.

On Godot 4.7.2 with Mesa llvmpipe the updated display test on Pearl reproduced 80 cheek-width failures and 18 neckline failures on the base commit. After the fix, `portrait_edges.gd -- --all-skins` passed 5,342 assertions across 15 skins and 40 outfits in both texture sizes. Visual inspection covered 120 pairs of 480 × 480 renders at rest, on Pearl and with a peak expression plus an accessory. A pixel comparison confirmed that the 57 other renders of bare skins and standalone accessories were unchanged.

The king, chef, samurai, vampire and nuclear suit passed separate playfield runs at 1–20 CPS, 420 taps each. All six GUT suites and 29 headless scripts passed. Display checks passed for wardrobe (3,382), facial motion (33), wardrobe CPS (5,350), skin UI (618) and wardrobe UI (2,988). The exported Linux release passed 632 policy checks and 2,376 UI checks. No physical Android device was tested.

## Vampire cape and nuclear suit neck seal (base 65452bb)

The front edge and its shadow follow the same curve. The vampire's lining now sits behind the cheeks and the clasp sits lower. The nuclear suit closes around the neck without changing the belt. The other outfits use their existing geometry. No atlas, catalog or inventory changes were needed.

On Godot 4.7.2 with Mesa llvmpipe, the added checks failed at all 28 collar samples on 65452bb and passed after the fix. The full `portrait_edges.gd -- --all-skins` run passed 4,142 assertions. A pixel comparison of three 480 px renders for each of the 59 original appearances found changes only in the six targeted images.

Separate playfield runs passed at every integer rate from 1 to 20 CPS with 420 taps per outfit. The display tests passed for wardrobe (3,382), facial motion (33), wardrobe CPS (5,350), skin UI (618) and wardrobe UI (2,988). The exported Linux release passed 632 policy checks and 2,376 UI checks. Physical Android performance was not measured.

## Collection collar fit and deep-sea diver (base 6662df5)

The original wardrobe now fits the lower cheeks to the garment, keeps the bottom tier inside the shoulders and shades the contact with the brim and collar. The wizard, devil, vampire and nuclear outfits have new lower layers. Santa and Multiverse have adjusted headgear. The diver replaces the original astronaut artwork and display text. Existing saves still use `astronaut_poop` with its 450 GTP unlock and offline perk. The v12 astronaut remains `c26`.

Godot 4.7.2 on Linux with the Mesa llvmpipe compatibility renderer passed the following checks.

| Test | Result |
| --- | --- |
| Portrait edges with `--all-skins` | 3,707 assertions including 600 combinations at both texture sizes, checking the rendered body alone and with the collar |
| Collection | 3,382 assertions including 600 headgear checks and 2,400 accessory combinations |
| Facial motion and wardrobe CPS | 33 and 5,350 assertions, including 37 points per expression for 3,600 legacy poses |
| Additional local playfield run | 420 taps at 1–20 CPS, rotating the five redesigned outfits, 15 materials and four accessories |
| Collection and wardrobe UI | 618 and 2,988 assertions across PL and EN |
| Exported Linux release | 632 access policy checks and 2,376 wardrobe UI checks |

The neckline tests sample the sides of the body and check opacity across the chin and the central join. They do not measure artistic quality. Physical Android performance and real purchases remain unverified in this pass.

## Original collection and independent boost activation (base 4f88c60)

The original collection now uses 15 faceless textures at 320 px with matching 192 px previews. Five WebP atlases replace the procedural costumes and seven unused prop images. Each of the 40 outfits and four accessories has its own 400 px cell with an eight-pixel gutter on each side. Both catalogs share a stage origin and face rig. The original items still use their existing unlock and perk rules. The 145 v12 items remain preview-only in release.

Godot 4.7.2 stable on Linux, using the compatibility renderer with Mesa llvmpipe for display runs. The final run of `tools/godot/test.sh` passed all six GUT suites and 29 standalone scripts. All checks below passed.

| Test | Result |
| --- | --- |
| Collection on a display | 3,382 assertions including 59 distinct appearances, 2,400 layer combinations and 600 cut lines |
| Portrait edges and facial motion | 76 and 33 checks respectively |
| Wardrobe CPS with captures | 5,371 checks, including 3,600 original collection poses with 37 samples each |
| Additional local cadence run | 420 taps at 1–20 CPS, rotating five original outfits, four accessories and 15 materials |
| Collection and wardrobe UI | 606 and 3,036 checks respectively, PL and EN |
| Exported Linux release | 632 access policy checks and 2,376 wardrobe UI checks |
| Independent timers and rewards | 210 expansion checks and 204 panel checks, including existing cases |
| Additional local inventory walkthrough | 690 layout and interaction checks across two languages and three window sizes |

The coverage test samples the actual imported textures. It cannot certify every edge or every frame of an animation. I reviewed stills for all 59 original appearances and selected in-game captures. Device performance, real Play purchases and Android restore remain outside these desktop tests.

## Wardrobe v12 (base 16c9bef)

The v12 fitting room supplies 57 faceless skins, 44 costumes and 44 accessories. The 400 px costume frame uses separate rear and front artwork, a body mask and a per-costume face anchor. For mask atlases the channels store cheek shading, backing coverage, liner type and silhouette alpha in RGBA order. Rear layers for c41, c42 and c44 overlap the foreground by three source pixels to prevent filtering gaps. Only the eyewear and c37 visor follow the eyes. Existing collection gear continues to supply all perks.

On Godot 4.7.2 stable, all six GUT suites and 29 standalone tests in `tools/godot/test.sh` passed. Additional X11 OpenGL compatibility checks used Mesa llvmpipe on Linux.

| Run | Checks passed | Coverage |
| --- | ---: | --- |
| Debug cadence with captures | 1,765 | Royal Jade and Celestial Guardian at 1–20 CPS, peak switch, reduced motion, six poses × 44 mask and front layer checks |
| Debug wardrobe UI | 3,036 | PL/EN at three sizes, preview, commit, save, reset and navigation |
| Linux release wardrobe UI | 2,376 | Same languages and sizes, preview only in exported binary |
| Policy in debug and release | 632 per build | All 145 items, slot validation, v5 restore, debug import, inventory, wallet and bonuses |
| Rendered legacy checks | 606 / 219 / 33 / 61 | Skin UI, wardrobe, facial motion and portrait edges |

The cadence fixture sends two seconds of evenly spaced taps per rate. It checks all pose transitions and the direct return to rest after 600 ms below 6 CPS or 350 ms otherwise. Pose ranges are 1, 2–5, 6–9, 10–12, 13–16 and 17–20 CPS. The face excludes taps exactly one second old to avoid crossing thresholds one tap early. The HUD still shows the smoothed economic rate, which may differ from the input rate in capture filenames. Reward thresholds, prices and payouts are unchanged.

Coverage is deterministic engine input and selected rendered combinations. Physical Android performance and a visual review of every possible loadout in the exported game remain unverified. No new store products are enabled.

## Android ad placement checks (base 897820c)

Godot 4.7.2 headless with an isolated SDK double passed the retention suite (247 checks) and the Flush interstitial suite. The tests cover three independent inventory timers, 15 daily grants, cancellation, delayed loading, duplicate callbacks, persisted cooldowns and a fourth blocked interstitial. Confirm actual inventory availability and gestures with a registered Android test device. A timer only gates eligibility and cannot guarantee AdMob fill.

## Historical Android checks before the change to explicit confirmation (base 5117fb7)

On the base revision the SDK double received a show request 1.2 seconds after Flush even when the reward dialog had already closed. With the new guard the same reproduction records no show. A loaded interstitial still reaches the SDK during a qualifying uninterrupted Flush.

- Godot 4.7.2 passed all 6 GUT suites and 25 standalone scripts. The new interstitial suite also passed on X11 with Mesa llvmpipe. Reward motion passed 1,337 checks and presentation passed 50 with the display enabled.
- All 11 Play tooling tests passed. The unsigned Android bundle passed bundletool validation. The merged manifest includes the expected app ID, plugin, AdActivity and delayed measurement. Reading the packaged Godot resource confirmed the expected interstitial ID with billing, analytics and rewarded ads disabled for this inspection.
- The [sample APK](PLAY_INTERNAL_PL.md#weryfikacja-reklamy-po-spłukaniu) passed signature, alignment, package and unit checks. The test APK contains Google sample IDs only. Neither artifact is a Play release.
- No physical Android device was attached. Real UMP messages, ad delivery, audio interruptions, Play declarations, account status and the protected release environment still need verification. No live ad requests were made.

## Room visuals in PR #16

Compared with 5f1ccb1, the renderer now follows [campaign progress](CAMPAIGN.md#visible-repairs). The comparison covered the haunted mirror, an early combo, the two rooms with side lights, vault segments and throne parts. All six pairs previously produced identical frames. Each pair now differs on the 360×432 playfield. Completing the first Neon Sprawl goal with either the second or the third gives identical shading.

Godot 4.7.2 on X11 with Mesa llvmpipe passed 1,383 room art checks including 29 intermediate views, 64 room and variant views, 31 rewards and 8 Flush results. The campaign UI passed 502 checks with captures in Polish and English at 360×800 and 1280×800. The mirror was checked at playfield sizes 360×432, 384×546 and 628×534. These were seeded desktop tests. Android hardware verification remains open.

## Retention audit on c8b3ca0

The new offer rules and [telemetry report](docs/RETENTION_PL.md) extend version 1.4.0. [Economy measurements](ECONOMY.md#retention-audit-of-c8b3ca0) isolate the room unlock and generator ordering effects.

- Godot 4.7.2 passed all 6 GUT suites and 24 standalone scripts. The new isolated regression passed 167 checks headless and 187 with 20 image captures in Polish and English, 320×568, 360×800 and 1280×800. The X11 software renderer had no disk shader cache.
- All 9 Play tooling and 8 verifier tests passed locally. Fake store responses and synthetic telemetry stay in the tests.
- Open checks include signed Android builds, real ad and payment callbacks, Play Console settings, privacy publication, physical performance and human retention. The closed test has no observed player cohort in this report.

## Economy branch 1.4.0 • 2026-12-15

The reference is master 34b2d726. [Economy and measurements](ECONOMY.md#economy-140), [save migration](SAVE_SYSTEM.md), [Play catalog](PLAY_INTERNAL_PL.md) and [acceptance checklist](docs/RELEASE_CHECKLIST.md) describe this branch.

| Check | Local result |
|---|---|
| Engine and TypeScript | Godot 4.7.2, GUT 9.7.1, all 6 suites and 24 standalone scripts passed. 323 TS vectors with 3,336 assertions, native deltas in production_140.json and 95 additional expansion checks. All three Node reference checks passed and regenerated catalog was identical. |
| Store logic | 8 server tests, 6 release-tool tests, test doubles for grants, replay, rollback, restore and revocation. No account IDs, live ads, credentials or purchases were used. |
| Rendered UI | 320×568, 404×840 and 1280×800 journal checks in both languages plus a portrait tour at 540×960. 102 purchases in six layouts. 715 room art assertions, 64 distinct room states, 31 equipped rewards and 8 Flush results. |
| Software rendering | Mesa llvmpipe under Xvfb, 120 frames per scenario. Portrait tapping 60.00 FPS, frame p95 16.88 ms. Desktop tapping 47.15 FPS, p95 25.43 ms, maximum 109.78 ms. Static engine memory peaked at 47.88 MiB among scenario-end samples. The shader disk cache was unavailable. |
| CPU and storage | Late production p50/p95 523/912 µs. Late refreshed shop advice 11,537/13,258 µs. Save 16,319 bytes, write p50/p95 2,856/4,209 µs for 100 samples. |

The 40-hour reference is sensitive to early room acquisition. Three short sessions daily can miss the six-week target. Prioritize a device test of shop frame times and a real-player distribution of time to F1, F10 and F25. Android compilation, Play license transactions, consent, backup, publishing, remote experiments, monetization KPIs and retention still require external verification. The conditional phase-three features are outside this build.

## Android release engineering • 2026-12-15

The release work starts from master 108ee8c. The following evidence supersedes the older store readiness description. No live release was sent.

| Check | Evidence |
| --- | --- |
| Native tests | Godot 4.7.2, GUT 9.7.1, all 6 suites and all standalone scripts in tools/godot/test.sh passed. The economy comparison passed 3,332 assertions. |
| Store compilation | SDK build-check AAB 96,914,091 bytes before signing. API 36, arm64, Billing 9.2.1, selective backup and ETC2 verified with bundletool 1.18.3 and archive inspection. Source animation sets were absent. This measures the bundle, not per-device download or runtime GPU memory. |
| Release rehearsal | Local throwaway key signed a non-publishable test archive. Per-entry certificate verification accepted the matching fingerprint and rejected a different one. A separate offline probe verified manifest, plugin registration and packaged resources with deliberately invalid, non-account strings. No credential was retained. |
| Billing and workflow | 7 backend and 6 tooling tests passed with offline doubles. The reference npm suite passed 264 tests and 10 asset checks. |
| Campaign | Three deterministic 4 taps/s routes, offsets 0–2, no absences or spending. At 1 h the runs had 607, 594 and 646 GTP and 9 Flushes each. Median arrival at room 12 was 7:00:11. Room 11 took 4:53:40, 4:49:10 and 4:52:35 before reaching room 12. Median arrival balance was 1,869 GTP. No balance change. |
| Outstanding | No attached physical device. Local X11 rendering was unavailable. [CI run 49597696496](https://github.com/SundreamSoftware/PoopClicker/actions/runs/49597696496) passed seven jobs including the Windows and Android emulator smoke tests and credential-free SDK build. Server deployment, App Check, real config, signing identity, Play install and upgrade, billing, ads, privacy form, human D1/D7 and hardware performance remain unverified. |

See the [acceptance checklist](docs/RELEASE_CHECKLIST.md) and [configuration guide](PLAY_INTERNAL_PL.md).

## Release 1.3.0

Compared with 1.2.1 at `7ce885b`, new free GTP credits use 65% after source bonuses and caps, FP growth tapers on extreme runs and each player can activate one independently unlocked [skin perk](ECONOMY.md#skin-perks). Prices, owned currency, verified store grants and key refunds keep their original units. The [v4 additions](SAVE_SYSTEM.md#compatible-13-additions) are optional.

| Local verification on Godot 4.7.2 | Outcome |
| --- | --- |
| Import, first-party parser, GUT 9.7.1 and separate regression scripts | Passed all six GUT suites and all standalone checks |
| Economy and prestige | 323 TypeScript cases with 3,332 assertions, 2,077 curve checks and 2,400 independent decimal comparisons passed |
| Free GTP and perks | 158 reward checks, 401 entitlement and save checks, 119 source and timing checks passed |
| PL and EN collection at 1280 × 800, 360 × 800 and 320 × 568 | 630 headless and 666 rendered checks passed after shortening duplicate labels to prevent a 23 px shift |
| Scripted progression | 49 runs passed. All 577 positive credits in ten paired first hours matched rounding. All six full campaigns reached 36 objectives, 12 trophies and four golden openings. |

The [pacing comparison](CAMPAIGN.md#pacing-in-130) covers distinct purchasing strategies. Median first-hour income fell 34.84%. Room 11 still accounts for over half the scripted campaign. In bulk runs 247 very small orders fell below the existing decimal precision cutoff when subtracted from very large balances. This is a known [numeric limitation](ECONOMY.md#numeric-domain). No extra rebalance was applied. Rendered windows used Linux X11 and software OpenGL. The tests do not certify physical mobile performance, real store accounts or human pacing.

## First bathroom in 1.2.1

The initial image is L1. The clean and emerald paintings are new full-frame edits of L1, each 941 × 1672. Godot selects the artwork from the room objective count, preserves the same framing at each stage and skips the transition when reduced motion is enabled. No imagery is composited over the character.

All six GUT suites and the additional headless scripts passed. The graphical room test passed 643 checks on X11 with software rendering. An isolated QA harness captured the running main scene at 1280 × 800 and 404 × 840 using isolated PL fixtures. The disposable comparison package used F1, F2 and F3 to load snapshots. The 1.2.1 game uses only normal campaign progress and includes no preview shortcuts. Its map, renovation panel and decoration receipts now reflect the active finish. Physical mobile hardware still needs a separate check.

## Campaign in the 1.2 development build

The [campaign record](CAMPAIGN.md) and [economy](ECONOMY.md) describe the approved departures from the historical reference. Three active runs reached the throne room after a median 7 h 00 min and built the throne after a median 7 h 40 min. A mixed active and offline run built it after 21 h 25 min elapsed. The first golden key remained affordable in all three optional chapter runs. Human pacing, natural progression to 100 Flushes and physical devices remain unverified.

Local Godot 4.7.2 checks passed all six GUT suites. The new headless scripts passed 2,041 curve, 486 room, 1,041 vault, 479 room art, 33 facial motion and 406 campaign UI checks. X11 rendering passed 478 campaign UI checks with seeded states. The older tables and file hashes below belong to the initial migration.

## Post-migration UX and sound

[Audit changes and verification](docs/godot/UX_FIXES.md) cover input safety, reward timing, localization, appearance variants, live reward animation and the measured audio mix following PR #12. A subsequent [desktop revision](docs/godot/UX_FIXES.md#desktop-follow-up-after-build-11015) addresses white edges, rapid tapping, purchase stability and the Windows layout. The results and asset descriptions below are the original migration baseline.

## Original migration results

**48 of 55 checks passed (87.3%).** The native game is suitable for internal playtesting. Neither Google Play nor Steam is ready for commercial release. Seven open checks include hardware and live store dependencies. The completion percentage is an equal count of the [original checklist](MIGRATION_PLAN.md), rounded to one decimal place. Partial items receive zero credit. It is not a forecast of the remaining effort.

| Area | Passed | Total | Evidence |
| --- | ---: | ---: | --- |
| Source audit | 4 | 4 | Code, original documentation, original binary assets and live web run |
| Data and production | 11 | 11 | Generated catalog, reference calculations, new game through prestige |
| Progression | 8 | 8 | Deterministic reference cases and targeted progression tests |
| Persistence and time | 5 | 5 | Save migration, recovery, offline claims and a simulated month |
| Presentation | 10 | 12 | Entry scene and six viewport sizes. Physical input, sound and haptics remain open |
| Platforms and delivery | 10 | 15 | Platform boundary tests, CI and exports. Four live integrations and physical Android testing remain open |

[PR #12](https://github.com/SundreamSoftware/PoopClicker/pull/12) was [merged](https://github.com/SundreamSoftware/PoopClicker/commit/2c8f40b99ab6738394c6ad2b41df4c6166d881fb) into `main` before the default branch was renamed to `master`. The [original TypeScript project](https://github.com/SundreamSoftware/PoopClicker/tree/bdfac90c1b0c4616f3f38dd66c76a6ce944e957e) remains in place. The [runtime used for the QA files](https://github.com/SundreamSoftware/PoopClicker/commit/57d6bd6ea8a56c8924de5627c7eb20cebbd57efe) lives in `godot/`. No store upload or production signing was performed.

**Data migration requires an export.** Before replacing the old installation, export a JSON file in Settings and keep a separate copy. Godot cannot read the original WebView localStorage directly. The new APK uses the same package ID and a debug key. Use a clean test profile. Uninstalling the old app before exporting may destroy the only copy of the player's progress. A signed upgrade rehearsal is required before rollout. See [SAVE_SYSTEM.md](SAVE_SYSTEM.md).

## Compatibility with the reference

| Feature | Native implementation | Evidence and limits |
| --- | --- | --- |
| Startup and core loop | Offline Godot 4.7.2, statically typed GDScript, Compatibility renderer | No web runtime or mandatory login. A normal run reached Flush, reset run levels and reloaded permanent progress |
| Income | Taps, combos, crits, chains, splash, CPS, Frenzy, milestones, idle, boosts and offline production | 323 TypeScript economy vectors and additional edge cases. No finite source PP ceiling. [Numeric limits](ECONOMY.md) apply to extreme values |
| Shop and prestige | 22 generators, 53 run upgrades, batch sizes 1/10/25/MAX, advisor, Auto-Buy, Flush and 31 Royal nodes | Costs, thresholds, order of effects, availability and insufficient funds tested |
| Calendar and rewards | Daily tasks, reroll, chest, Bathroom Break, streak saver, missions, Daily Dump, weekly grade and result sharing | UTC boundaries, trial restore, scoring, claim and abandonment. Weekly grade remains local |
| Events | Golden Poop, Golden Rain, Mega Clog, Plumber Inspection | All four executable definitions, including timed restoration and reward tests. Five retired types retain their historical counters |
| Unlocks | 86 achievements, 59 skin IDs on 15 materials, 12 worlds on 10 backdrops, Poopdex, chest/key shop and odds | Conditions, claims, aliases, collection completion and every chest outcome exercised |
| Native save | Local v3 envelope, SHA-256, staged write, backup, previous-import checkpoint, reset and recovery | Legacy v1/v2 JSON and v3 import tested. No automatic WebView extraction or cloud merge |
| UI and input | Shared native Controls, portrait and wide layouts, safe rectangle, mouse, touch, shortcuts, fullscreen, scale and reduced motion | 10 routes in two languages at six sizes. Physical screens, cutouts, gesture navigation and haptic response still need testing |
| Visual and audio assets | P4 backgrounds and layered face/body, chest and Flush frames, original MP3s, synthesized cues and reactive layers | [461-path media inventory](docs/godot/ASSETS.md). The Web Audio mix was recreated procedurally. Audible output on real speakers remains unverified |
| Android F2P | Original eight Play products, entitlements, consent, rewarded and interstitial rules, reminders, optional Firebase, Play Games and manual cloud adapters | Local callback and failure tests only. SDKs and private service configuration are absent from QA builds. Unavailable actions are hidden |
| Desktop premium | No mobile advertising or IAP. Existing optional grants are available directly with their existing amounts and cooldowns | Progression works offline. Removing ad time can increase reward usage. Review frequency before setting commercial balance |
| Steam and iOS | Capability-gated Steam achievements, stats and manual storage. Extension points for Game Center, StoreKit and iCloud | No live App ID, Steamworks runtime or service test. No Apple bindings, build or provisioning. No server leaderboard was required by the original weekly grade |

## Architecture and corrections

- A single scene composes the platform node, session, clock, panels, dialogs and audio. Domain objects own income and progression. Signals carry changes to native Controls. No mandatory autoload or runtime Node.js dependency remains.
- A custom Resource loads committed data generated from the reference. The original camelCase schema survives behind a validated dictionary boundary. Production uses elapsed monotonic time and separates suspend/resume from the active clock. Offline calculations use UTC, capped in one operation.
- Large PP values use decimal mantissa/exponent arithmetic. A 30-session replay exposed a one-unit change in the last binary place of a mantissa after JSON parsing on day 19. An extra exact copy in v3 preserves the mantissa. The same replay now checks equality without tolerance. A separate Linux executable test retained the same 64-bit mantissa after a cold launch.
- Pending offline rewards now survive restart. Claims clear the offer and credit balances together. Repeated resume cannot duplicate a claim. Save recovery preserves the last valid backup, and invalid imports leave the active player in place.
- The collection achievement no longer depends on itself. Collection aliases are accessible. MAX selection no longer overrides a one-level Auto-Buy. Excess Bathroom Break intervals cannot bypass capacity. A running foreground trial can finish across midnight.
- The UI limits panel refreshes and pools frequent effects. A deferred scroll callback cannot operate on an obsolete page. Native taps reject emulated mouse duplicates. Both Android exports request vibration permission and Daily Dump supplies tap feedback.
- The original scheduler ignores the Royal `goldenChanceBonus` value. The port retains that behavior to avoid changing spawn rates without a balance decision. See [GAME_DESIGN.md](GAME_DESIGN.md), [ARCHITECTURE.md](ARCHITECTURE.md) and [CHANGELOG.md](CHANGELOG.md).

## Test results

| Check | Result |
| --- | --- |
| Original npm CI | 38 files, 264 tests passed. 84.44% statement and 75.27% branch coverage on the web source. Existing lint and Vite import warnings remained non-blocking |
| Browser journeys | 5 passed under a Pixel 7 Chromium profile and 5 under desktop Chromium using a local executable override |
| Reference generation | Content matched the committed catalog. 323 economy and 116 progression cases matched the original implementation. Settings export fixture regenerated successfully |
| Godot 4.7.2 and GUT 9.7.1 | Resource import and first-party script parsing passed. Six suite entry points passed with 13 wrapper assertions, including 1,282 internal economy assertions and 84 panel checks |
| Native UI | 604 headless checks and 620 rendered checks passed. The second count includes 16 image writes. Another 51 checks passed for keyboard, two touch indices, feedback, FPS, streams, effects and animation frames |
| Time and load | 500 rapid taps, 1,100 simultaneous boosts and the same session at simulated 1, 15, 30, 60 and 120 FPS passed. The original 24-hour return with a 12-hour cap yielded 151,200 PP in both engines |
| Month replay | 30 disk-backed sessions with one simulated hour of active play in total, 18,000 taps, 360 purchases, 25 offline claims and 4 Flushes. Exact lifetime balances survived each reload |

The constant-profile vectors below compare active production independently of the 30-session test. They simulate economic time. Neither test represents a 30-day wall-clock soak.

| Horizon | TypeScript PP | Godot PP |
| --- | ---: | ---: |
| 1 hour | 67,284 | 67,284 |
| 24 hours | 1,614,816 | 1,614,816 |
| 7 days | 11,303,712 | 11,303,712 |
| 30 days | 48,444,480 | 48,444,480 |

## Measurements

Godot 4.7.2 on Linux x86-64, AMD EPYC 9V45, 1280 × 800 X11, Compatibility, Mesa 25.0.7 llvmpipe with LLVM 19.1.7 and dummy audio. The driver reported that VSync could not be changed. The game used its 60 FPS cap. The profiler warmed up for 35 frames and collected 120 frame intervals per scenario. Memory is the engine's static memory monitor, excluding total process and graphics memory.

| Live scene | FPS | Median ms | p95 ms | Maximum ms | Static MiB |
| --- | ---: | ---: | ---: | ---: | ---: |
| Idle with shop | 59.27 | 16.66 | 16.89 | 47.68 | 41.16 |
| About ten taps per second | 59.53 | 16.65 | 16.93 | 40.49 | 41.55 |
| Golden Rain and taps | 60.01 | 16.65 | 17.03 | 24.23 | 41.72 |

Individual frames exceeded the 16.67 ms target. These short software-rendered samples cannot certify 60 FPS, battery life or thermal behavior on a phone. An isolated 100-write test with a 14,803-byte snapshot on memory-backed storage measured 1.573 ms median and 1.767 ms p95. Late-game shop recommendations at unchanged levels improved from 32.077 ms median to 5.095 ms through shared projections. [TESTING.md](TESTING.md) provides the reproduction commands.

## Builds and evidence

| Local package | Bytes | Verification |
| --- | ---: | --- |
| PoopClicker-Linux.zip | 33,902,344 | Extracted x86-64 executable and PCK. Headless launch and X11 mouse run, 24 taps, one Plunger Intern, Polish UI, quit and restart. PP grew from 36.13258 to 36.38938 with production. F11 toggled 1280 × 800 to 1364 × 1024 fullscreen and back |
| PoopClicker-Windows.zip | 43,582,707 | PE32+, icon and version metadata, ZIP integrity. Headless launch of the CI equivalent on Windows Server 2025. The local ZIP did not receive a Windows graphical user test |
| PoopClicker-Android.apk | 251,629,086 | Debug signature, manifest, 16 KiB alignment and ZIP integrity. This is a QA install for a clean test profile |
| PoopClicker-Android.aab | 83,753,608 | Unsigned release export. Bundletool 1.18.3 validation, manifest and native library checks. No Play installation or signing |
| PoopClicker-Screenshots.zip | 5,447,673 | Sixteen native viewport captures and one original browser capture |

The Android exports use API 24 minimum, API 36 target, version 1.1.0, local code 1 and three ABIs (arm64-v8a, armeabi-v7a and x86_64). Both manifests contain the vibration permission. No testing add-on is packaged. The [build workflow](.github/workflows/godot.yml) stamps CI versions independently. The [first successful cross-platform export run](https://github.com/SundreamSoftware/PoopClicker/actions/runs/49196658260) verified all four targets and Windows startup. Check [the current PR jobs and downloadable artifacts](https://github.com/SundreamSoftware/PoopClicker/pull/12/checks) for the exact revision under review.

The [first emulator run](https://github.com/SundreamSoftware/PoopClicker/actions/runs/49197378657) installed the APK on API 35 but recorded zero taps. An Android first-use prompt intercepted input and the emulator's legacy SwiftShader ES 3.0 driver failed shader linking at its fragment uniform limit. The current [smoke test](tools/godot/android_smoke.sh) uses ANGLE, handles the system prompt and requires three taps, a valid checksum and a higher session count after a forced restart. [All six jobs passed on the merged PR revision](https://github.com/SundreamSoftware/PoopClicker/actions/runs/49198271966), including the API 35 emulator restart with all three taps retained. Hardware with low shader limits needs separate validation.

### SHA-256 of local QA files

The following hashes apply to the separately supplied files. CI artifacts differ due to version stamping, signing and archive metadata.

```text
e803ddef32cdf604b17ea8bfac4fee40cc719a2dc481c38d1a339040152aa599  PoopClicker-Android.aab
8758c7a53b4d5f4e9da391af51191dddc48b6527f8c1eb2ee6f54cd49a62db88  PoopClicker-Android.apk
debffa2dd90e790c272df579e263b02e53b24c71bea3ebb1990389f748b03fe0  PoopClicker-Linux.zip
0b27ce262b7ffd842ef70576bc158bcc802040983cfb07859ad6fc691f53f9f1  PoopClicker-Screenshots.zip
e6af1b9d4628e5ba667c67f3096b007416e87a68760a4dfc430a2f2e3801753d  PoopClicker-Windows.zip
```

## Visual comparison

The original portrait layout puts the character between the resource bar and daily goal, with quick actions and a six-item dock. The native layout keeps this order, reuses the bathroom and character artwork, and gives the three balances persistent positions. Desktop keeps the shop open beside the playfield. The native gallery uses actual rendered Controls. Some event and reward states were selected by the test runner to capture them reliably.

| Original web build | Godot portrait | Godot shop |
| --- | --- | --- |
| ![Original browser game](docs/godot/reference.png) | ![Polish portrait game](docs/godot/mobile-play.webp) | ![Portrait shop](docs/godot/mobile-shop.webp) |

![Godot desktop game](docs/godot/desktop.webp)

[Daily missions](docs/godot/mobile-daily.webp) · [Golden Rain](docs/godot/event.webp) · [Offline claim](docs/godot/offline.webp)

## Release gates

1. **Android hardware** needs small and tablet screens, cutouts, gestures, repeated background and kill cycles, reboot, audible audio, vibration, low-end performance and storage latency. Verify the signed package upgrade path, existing save export and restoration. Review the stock Gradle template warning about compile SDK 36.
2. **Google Play** needs production identities and SDK packaging, license-tester purchases and restores, pending, consume and cancellation cases, server-side transaction validation, revocation and refund behavior. Validate AdMob consent, privacy settings, rewards, reminder permissions and Firebase event mapping on hardware. Check Play Games authentication, achievements, cloud conflicts and reconnect with two devices.
3. **Steam** needs a real App ID, approved SDK and redistributables, achievement and integer stat mappings, cloud quota and conflict tests, offline/reconnection behavior and a graphics and input pass on Windows. The desktop packages currently operate as standalone games.
4. **Shared risks** include a local clock that cannot authenticate forward jumps, a checksum that proves integrity only, receipt deduplication scoped to a save and the need for a platform reward-frequency review. See [PLATFORM_INTEGRATIONS.md](PLATFORM_INTEGRATIONS.md) for audited plugin revisions, licenses and verification boundaries.


## Launcher and store icon refresh

Based on merged master `d81cf6cfee7b0d626befb03b5d57490341cb357e`. The selected mascot artwork replaces the native Godot launcher images, including an independently composited adaptive foreground and background. Both APK and AAB presets reference the new layers; the Windows preset uses the multi-resolution ICO. The Play listing PNG is at `public/assets/P2_store/png/ic_launcher_512.png` and Steam's 256 px shortcut PNG and 184 px app JPG are in `public/assets/P2_store/steam/`. Store PNG densities and the legacy Android copies were synchronized. Historical SVG reference artwork and gameplay graphics were not replaced.

Local icon format, synchronization and preset tests: 2 passed (`python3 -m unittest tools.play.test_icons`). Pillow verified image decodability and the adaptive alpha footprint (128.6 px radius against the 132 px safe radius on the 432 px layer). Device/Steam listing verification and publication remain pending.

### Native field events following 2f4ebb8

Godot 4.7.2 headless. All six GUT suites passed. After updating the interaction fixture to force a winning roll with a producing generator, the interaction test and remaining display and gameplay suites passed. Final event suite passed 2,977 checks including the boss boundary, inspection restore, rain positions and one-time pickup credits. Seeded bonus hits in 20,000 draws each were 414 single, 414 rain, 803 inspection and 1,021 boss. Boss rewards split into 260 GTP awards, 272 keys, 260 chests and 229 timed boosts. The test resets the daily budget between draws. Actual touch difficulty at 500 taps per minute and rain visibility still need Android device validation.

### Daily rewards and existing Play pack IDs

The final same-SKU pass covered six Godot 4.7.2 GUT suites, 125 expansion checks, 247 retention checks, cloud sync and 22 Python tests. Two seven-day cycles paid exactly 1,374 GTP from tasks and streaks with the event budget already exhausted. Fourteen separate new saves at four taps per second for five minutes completed every daily set for 1,120 GTP in total. Android Billing and live prices require on-device and Play Console verification. Deploy the new verifier before the client.

### Standard Collection (1.4.1)
The optional v5 wardrobePurchases list stores individual IDs and one abyssal_lord marker. Old saves default to an empty list. Phoenix uses existing streak evidence. Cosmic Lord follows the verified durable entitlement. Classic bonuses and achievement thresholds remain unchanged.
Godot 4.7.2 headless wardrobe policy and UI passed in debug. Server unittest discovery passed 22 tests. Real Play billing, signed build version and release-device verification remain open.
