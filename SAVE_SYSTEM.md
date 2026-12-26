# Local saves and offline income

## Version 6 campaign pilot

The campaign session explicitly promotes fresh or validated legacy states through `EraRules.enable`. Legacy clients and fixtures can continue using schema 5. A v6 slot always retains v6 on write, confirmed import and account reset. Keep the [cloud rollout order](PLAY_CLOUD.md#campaign-pilot-rollout) when introducing a v6 client.

The `era` object records chapter, selected toilet, active rooms, all discovered toilets and generators, lifetime Flush count, issued milestone IDs and notation preference. The validator uses the campaign generator catalog. It checks active rooms against the chapter and local Flush count. Legacy chest rewards retain their original fifteen indices. R01 through R05 each end at F100. A valid R03 save includes the 50 earlier discoveries and at least two completed cycles. R04 requires 75 earlier discoveries and at least three completed cycles. R05 requires all 100 earlier discoveries and at least four completed cycles.

The lifetime counter starts at the greater of the best observed Flush and the minimum implied by completed cycles plus the current run. A newly promoted v5 save with completed cycles enters R02 with its local Flush count capped at F100. Existing v6 players stay in their saved chapter even when their cycle count includes older runs. At F100 in each of R01 through R04, confirming Prestige unlocks the next chapter. R05 F100 keeps the final room available. Past account milestones never advance the local run or pay out a second time.

The extension keeps schema 6. An R02 save at F19 or F90 retains its PP, selected toilet and purchases until the player performs the corresponding F20 or F91 Flood. Saves at R03 F100 and R04 F100 keep the active room, PP, generators and PP upgrades until the player confirms Prestige. The next chapter starts at F0 without incrementing lifetime Flushes. The fourth Prestige starts in the Observatory at room 101 and keeps the existing GTP and milestone history. Update all devices before passing the old client's limit. On Play a stale upload returns the server revision and its save. An older client cannot validate a later chapter, so it cannot adopt that revision or continue uploading. Local downgrades are unsupported.

The loader keeps the original verified local envelope before migration. On a new installation accepting an older remote save, it keeps the accepted legacy source instead. A failed checkpoint write aborts conversion on disk. Checkpoints do not rotate on subsequent autosaves. An explicit account reset clears them. Flush, Flood and Prestige are gameplay actions and never invoke account reset.

Run `godot --headless --path godot --script tests/era_save.gd` for migration, invalid candidates, interrupted backup, recovery, imports, negative balances and large PP amounts. Run `godot --headless --path godot --script tests/cloud_sync.gd` for cloud conflicts. Both use synthetic fixtures in `godot/tests`. The F19 export comes from `d37b86c`. The F90 export comes from `4234d9d8` and includes the grant for 150 lifetime Flushes, a selected earlier room and enough PP for the next Flood. The R03 F100 export from `35cb0331` has the Charon toilet selected, a purchased Kuiper Probe, 10 GP and all six lifetime rewards through 250. The R04 F100 export from `49a29715` has Beacon in the Void selected, 10 Galactic Relays, 15 GP and 477 GTP.

## Version 5 and economy 1.4

The schema 5 journey object stores the calendar watermarks, limits, contracts, currencies, album, team, seasonal rewards, GP lifetime total and wallet, pipe levels, timed grants and Auto-Buy tier. A saved reward keeps its existing quote. Unknown or invalid new fields cannot issue an entitlement. The validator rejects negative counters, invalid helper and pipe ranks, duplicate cards, invalid card IDs and impossible chest previews.

The optional `journey.stock` map stores tap0–2 and production0–2 beside legacy timed0–2 and skip0–4. Indices 0, 1 and 2 for timed effects correspond to 15, 30 and 60 minutes. New timers use the existing `activeBoosts` array with labels `double_tap` and `double_production`. The decoder rejects duplicate stock timers and mismatched multiplier pairs. The existing `boost` counter tracks production. Legacy `timedN` entries and 15-minute `passBoosts` each supply both independent items. The first use consumes the pair and saves the opposite unit in its existing slot. Opening the inventory or reloading never credits an item. The `tap_boost` counter defaults to zero. A Starter Pack shifts the expiry of a running stock timer by the time it is paused, including on an entitlement restore or refund.

Double Production keeps the original `rewardedCooldowns.stockReadyAt.ad_x2` timer and `journey.limits.income_boost` count. Double Tap uses `ad_tap` in both maps. Each previous ad paid for both items. On loading a v5 save without the new timer, copy the previous cooldown and daily count to Double Tap once. Saving the timer even at zero prevents a production claim from consuming a tap claim on the next load. Stock and activation counts stay unchanged.

The optional `wardrobe` array contains six cosmetic IDs in slot order (skin, costume, eyewear, neck, pin, treat). Empty strings clear slots. A missing field or an unknown, misplaced or incomplete selection falls back to collection gear. A non-array violates the save format. Release builds allow previewing any item and wearing owned items from both collections. A debug build can apply an unowned item for testing. A release build rechecks ownership on restore, import and refund, clearing a look if it contains an unavailable piece. The override leaves perk-bearing equipment and event snapshots unchanged.

The optional `wardrobePurchases` list records direct purchases and the 45 [chest-exclusive items](ECONOMY.md#chest-rewards). The loader preserves these IDs even when they were bought for GTP before the change. A draw adds one missing ID without applying the look. A completed rarity adds a Double Production item to `journey.stock`. Cosmetic grants leave store receipts and premium entitlements unchanged.

A reserved draw applies to the next opening of that tier from either source. It stores `journey.previewTier`, `previewRoll` and `previewVersion` (currently 1). The roll is a row index. A current reservation must identify a positive-weight row in the selected tier. An unknown table version is rejected. A v5 save without the marker uses the archived row order. For a valid old reservation the loader clears the preview, restores the daily reroll allowance and keeps the chest and key. Previously earned `vault.bankMinutes` and `vault.bankBoost` remain claimable after production starts.

Room stock for each tier is the number of milestones earned from `vault.stars` minus `vault.spent[tier]`. Opening a chest increments that spent count first if room stock remains. Otherwise it decrements `inventoryChests[tier]`. A successful grant costs one matching key. Reloading never replays a grant.

The decoder sets `vault.rewardVersion` to 1 on a private copy of older v4 and v5 saves. For each tier it raises the spent count as needed to preserve exactly the stock that was available under the old decoration limit. Completing a decoration set cannot grant backdated chests. Future room milestones grant chests normally. The decoder preserves `vault.owned`, `vault.declined` and `vault.equipped` as inactive history.

The optional v5 extension stores bounded local counters, a UTC day, three exposure timestamps, one-shot flags, a season number and a post-loss deadline in "offers". Older files default to an empty history. New offline quotes preserve "atCap" at staging time. A legacy quote with no marker pays normally without advancing the cap counter. Loading a file cannot clear a local opt-out, reopen a seen card, move back recent exposure timestamps or extend an existing starter deadline. Reset keeps offer history and the preference. These fields grant no paid entitlements. Their clock is local. Clearing app data removes local suppression.

Room synchronization adds missing destinations through max(flushCount, journey.bestFlush). Already unlocked rooms, active selections, vault scores and trophy indices survive the changed display order.

A v4 save keeps its active round and balances. Expand the twelve-entry vault to fifteen, retain earned Auto-Buy as tier II and preserve the old post-100 gate for one round. The next Flush switches to the revised gate. Imports that predate room objectives keep the original catalog's room unlocks. A pre-existing player does not restart the first-week bonus. A returning save at Flush 2 or 3 receives the starter window during migration. The old production floor is repaired on import if the player has already reset and has no generators.

At a breakthrough, clear current PP, run PP, FP, the current Flush count, legacy offset, generators, run upgrades and temporary combo state. Keep collection progress, GP, permanent rewards, purchases, goals and time limits. Both regular resets and breakthroughs install one starter pair. A pipe rank can also grant initial FP.

## Play delivery and migration

The optional version 4 extension adds a SHA-256 keyed purchase ledger and a flag for independently earned Auto-Buy. Old v4 files without those fields still load. The local checksum detects corruption, not fraud. The Android import boundary preserves the current installation’s store fields. It imports gameplay from the original Settings JSON and queries Play separately for durable purchases. A migrated file cannot opt in to Analytics. An Android update alone cannot move WebView storage.

Only the protected Android export enables selective backup of the primary file and .bak. Both live under the Android files directory. Preferences holding the installation binding, the analytics consent marker, caches, exports, quarantine and pre-import checkpoints are outside the allowlist. Restoring to a new device requires Analytics opt-in again. Verify backup transport on hardware. Maintain a manual export for recovery.

## Compatible UX additions

Version 4 introduced the campaign fields. A validated pre-campaign save keeps its PP, FP, inventory, unlocked rooms, active run and preferences. The previous Flush count becomes the offset for the growing threshold, so the current target stays at 25,000 PP. Older unlocks credit two objectives in each preceding room. Optional trophies remain available. A rain event in progress retains its previous final payout rule.

The campaign fields are `legacyFlushCount`, `campaign` (room counters and unique event types), `roomVariants` and `vault`. These survive a Flush. Missing `settings.musicVolume` and `settings.sfxVolume` default to 100. `settings.musicTrack` defaults to 0. A legacy Aurora selection remains in the save while playback and the selector use track 0. Existing on/off preferences still apply. The loader bounds both levels and the track index.

An active event may record `fieldCoveredAt` and `caughtPP` to preserve covered time and display the sum already credited. Opening a chest keeps the covered event paused until the playfield returns. The receipt cannot grant that sum again.

The import dialog validates a text, file or cloud snapshot before offering a comparison with the current game. Confirming applies the import through the existing backup path. Returning from a two-option offline dialog requires an explicit payout decision.

## Moving from the previous app

1. Before replacing the Capacitor installation, open Settings and choose Export save. Keep the downloaded `poop-clicker-save.json` or copy the JSON into a UTF-8 file. Keep an independent copy until the migrated game has been checked.
2. In the Godot build, select the JSON import in Settings. Confirm the replacement only for a trusted export. Check the balances, collection, generators and Royal Flush levels after opening it.
3. Export the migrated game again for a portable native backup. Do not import this native backup into the old app. Its parser does not understand the checksum envelope.

The old app stored its data in WebView localStorage under `poop_clicker_save_v2` and `poop_clicker_save_v2_bak`. Godot has no direct access to those values. An in-place Android package update alone does not transfer a save. Test a signed upgrade with an existing user profile before rollout. The project does not include an automated Android WebView data extractor.

## Data contract

`SaveSchema.fresh` defines schema 5. The TypeScript camelCase keys remain stable. PP values use decimal mantissa and exponent objects such as `{"m":1.25,"e":4}`. New exports include an optional `m64` field on PP values, the 16 hexadecimal digits of the little-endian binary64 mantissa. This avoids one-ULP drift during Godot JSON parsing. The decoder requires a finite, nonnegative value within 10⁻¹⁴ of the decimal mantissa. It still accepts old values without this field. UTC timestamps use Unix milliseconds. The native format adds a pending offline award, receipt hashes and display/language preferences. Purchases require independent verification by the platform. Receipt hashes reduce duplicate grants on one device.

| Input | Treatment |
| --- | --- |
| Legacy v1 or unversioned save | Copy pp into current, run and lifetime PP. Keep GTP. Use positive prestigeBonus or floor(0.1 × GTP) as permanent Flush Power. Map upgrades, equippedSkin and lastSave. |
| Original v2 export | Restore balances, content, settings, timed boosts, purchases, missions, active event and Daily Dump. Keep the greater Turbo Servo level, including old autoBuySpeedLevel. Preserve legacy 2× production and apply the Convenience Pack charge and offline time benefits. |
| Native v3 through v6 export | Verify the SHA-256 digest of the exact payload string and validate the schema and runtime types. Native saves without the envelope are rejected. |
| Unknown schema, invalid data or input larger than 512,000 bytes | Reject the import before swapping sessions. A failed import leaves the live game in place. |

The decoder fills omitted legacy fields from defaults. Importing a file leaves analytics disabled until the player opts in on the destination. Legacy challenge descriptions with embedded numbers are remapped to translatable template text, preserving the original numeric goals. Unknown upgrade, generator, achievement, event-counter and product IDs are excluded. The five events retired before this migration retain historical counters but no active timers. Unknown equipped skins or backgrounds fall back to the starter visuals without dropping ownership. Content synchronization expands legacy skins into material aliases. Session missions reconcile with the current session ID and retain the current day's claim cap. A checksum detects accidental damage. Someone who can edit a file can recalculate it. Local files cannot authenticate store purchases or competitive scores.

### Compatible 1.3 additions

The wardrobe stores the base material in `equippedSkinId` and optional layers in `equippedCostumeId` and `equippedAccessoryId`. Older single-costume saves recover the matching material from the catalog. Unknown or unowned overlays are cleared. Existing mugs, watches and pins move into the accessory slot on load. The optional `activeEvent.costume` and `activeEvent.accessory` preserve both layers at spawn.

Schema 4 accepts optional `skinPerk` (empty means off), `skinMaterialPurchases` (direct material purchases) and `activeEvent.skinPerk` (profile at spawn). The material profile is recalculated from equipped gear and purchase history. Manual overrides are retired. For older inventories the decoder uses original acquisition order. A GTP material listed before any costume of its kind counts as a purchase. An automatically appended material grants appearance only. Sorting an old inventory outside the game can lose that distinction.

Existing PP, FP, GTP, purchased grants and the mission quota keep their units. An unclaimed finished Daily Dump retains a valid old quote for its score. It can be collected once even after the UTC day changes. The run end time determines its leaderboard week. Other new free payouts use [the current conversion](ECONOMY.md#free-gtp).

## Persistence and recovery

`GameSession` writes on installation, at two-second gameplay intervals, on significant progress and claims, and during suspension. A successful write advances saveRevision and lastSaveTimestamp. Foregrounding recalculates the offline offer before persisting. A paused session skips further writes.

| File under user:// | Purpose |
| --- | --- |
| poop-clicker.json | Live JSON envelope containing format, payload and sha256. |
| poop-clicker.json.bak | Previous validated live snapshot. |
| poop-clicker.json.before-campaign | Exact verified v3 primary or recovered backup retained during the first local v4 upgrade. Does not rotate with autosaves. |
| poop-clicker.json.before-era | Verified pre-v6 input, kept across automatic saves. |
| poop-clicker.json.before-import | Last valid primary before a confirmed import. Kept across automatic saves. |
| *.tmp | Same-directory staging file, flushed, closed and compared with the submitted text before renaming. |
| *.damaged-* | Quarantined invalid primary, identified by a digest prefix, on the next successful repair. |

Startup validates the live file first and tries the backup if that fails. A recovery save avoids rotating the damaged primary into the backup. If both copies fail, the game starts with defaults. Oversized or inaccessible primary files block overwriting. A writer also refuses an unexpected change to the primary since its last read. An account reset removes the backup and checkpoints, clears local progress, and preserves preferences and the consumed transaction hashes. It does not grant store products again.

The store assumes one active writer. Renaming a verified file on the same filesystem protects against partial writes. There is no cross-process locking or guarantee against power loss below the filesystem layer. For future cloud transport use the same envelope and compare the remote and local revisions, timestamps and progress before asking the player to choose between divergent branches. Revision counters alone cannot resolve concurrent edits.

## Offline calculation

Legacy effects use the PPS at return. For the independent Double Production timer add one base production rate for the overlap between the capped absence and the active timer, excluding any Starter Pack pause. This also covers a boost that expires before the player returns. Double Tap gives no offline award. The rules come from `ECONOMY` and `OFFLINE_POLICY` in the catalog.

- Clamp the elapsed UTC time since lastActiveTimestamp to 0–48 hours for absence achievements. A timezone or daylight-saving change has no effect on a Unix timestamp.
- Only a gap strictly longer than five seconds and a positive PPS can generate an offer. The cap is min(24, 8 + production.offlineCapHoursBonus) hours, including paid hours.
- Multiply PPS before online skin perks by the capped gap in seconds and offline efficiency, then apply the saved offline perk once. Efficiency starts at 50%, reaches 75% through Royal, and caps at 100% including other effects. Premium and a valid paid pass grant 100%. Perk changes are blocked while an offline offer is pending. There is no per-second catch-up loop. Keep an existing pending offer unchanged on repeated resumes.
- Advance the activity watermark without moving it backwards. A negative clock adjustment yields no award. A legitimate long absence and a forward clock jump cannot be distinguished without trusted time. The cap applies to both.
- Store the pending amount and activity watermark together. A claim clears the offer and credits the current, run and lifetime balances in one snapshot. A second claim does nothing. Only an authorized reward path requests a double claim.

`godot/tests/persistence_suite.gd` covers both legacy formats, corruption, stale writes, imports, reset, interrupted claims, rollback, the five-second threshold and gaps of 1, 24, 168 and 720 hours. Filesystem tests use a unique test slot. These tests do not establish device-specific Android lifecycle behavior.

To verify the reference fixture with Node 24, run `node --experimental-transform-types scripts/godot-save-reference.mjs --check` from the repository root. This replays 120 taps, a Flush, purchases, a streak, the existing simulated entitlement grant, a running Daily Dump and Golden Rain in the TypeScript engine. The fixture contains the serialized export and the expected award after a 24-hour absence. The native suite imports it, verifies the retained state and compares the resulting 12-hour capped offer of 151,200 PP. Node is unnecessary to run the committed fixture or play the game.

## Local timing

After importing the project, run `godot --headless --path godot --script tests/profile_persistence.gd` from the repository root. The script changes the tap counter in a disposable slot, warms up with 10 writes, then records 100 writes including validation, previous-save rotation, file flush, read-back and rename. It reports nearest-rank percentiles.

Godot 4.7.2 on Linux x86-64 with a memory-backed user directory and a 14,803-byte snapshot measured 1.573 ms at p50, 1.767 ms at p95, 1.876 ms at p99 and a maximum of 1.906 ms. These measurements cover the synchronous save path. They do not predict flash storage latency, mobile battery usage or frame pacing on hardware.
