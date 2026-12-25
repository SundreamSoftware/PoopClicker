class_name PersistenceSuite
extends RefCounted

const LEGACY_EXPORT: JSON = preload("res://tests/save_reference.json")
const NOW := 1_799_940_000_000
const HOUR := 3_600_000

static func run() -> Array[String]:
	var errors: Array[String] = []
	var path := "user://persistence-test-%d-%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	_legacy(errors)
	_split_reward_ads(path + ".ads", errors)
	_before_inspection(path + ".inspection", errors)
	_campaign_backup(path + ".campaign", errors)
	_local_files(path, errors)
	_settings_export(path, errors)
	_offline(path, errors)
	_store_import(path + ".play", errors)
	var dir := DirAccess.open("user://")
	for file: String in dir.get_files():
		if file.begins_with(path.get_file()):
			dir.remove(file)
	return errors


static func _expect(ok: bool, errors: Array[String], label: String) -> void:
	if not ok:
		errors.append("Persistence: " + label)


static func _legacy(errors: Array[String]) -> void:
	# Mirrors tests/save/migration.test.ts, including the old prestige model.
	var old := {
		"schemaVersion": 1, "pp": 12500, "gtp": 300, "tapCount": 999,
		"generators": {"plunger_intern": 7, "unknown": 10}, "upgrades": {"more_fiber": 2},
		"flushCount": 2, "ownedSkins": ["coffee_poop"], "equippedSkin": "coffee_poop",
		"lastSave": NOW - HOUR, "prestigeBonus": 40,
	}
	var save := SaveMigration.decode(old, NOW)
	_expect(save.schemaVersion == SaveSchema.VERSION and save.tapCount == 999, errors, "schema v1")
	_expect(save.generators == {"plunger_intern": 7} and save.purchasedRunUpgrades.more_fiber == 2,
		errors, "generator and upgrade migration")
	_expect(save.flushPower == 40 and save.gtp == 300, errors, "split prestige and currency")
	_expect(save.ownedSkins.has("classic_poop") and save.equippedAccessoryId == "coffee_poop",
		errors, "legacy skin ownership")
	_expect(save.currentPP == save.runPPEarned and save.currentPP == save.lifetimePPEarned
		and Big.of(save.currentPP).num() == 12500, errors, "legacy PP")
	old.erase("prestigeBonus")
	_expect(SaveMigration.decode(old, NOW).flushPower == 30, errors, "fallback prestige")
	var data := {
		"schemaVersion": 2, "gtp": 370, "flushCount": 15, "currentPP": {"m": 1.53, "e": 829},
		"paidProductionMultiplier": 2, "ownedIapProducts": ["convenience_pack", "unknown"],
		"autoBuySpeedLevel": 4, "royalFlushLevels": {"rf_autobuy_speed": 6, "unknown": 10},
		"claimedGeneratorMilestones": {"plunger_intern": [10, 25, 10, -3], "bad": [2]},
		"achievements": {"taps_100": {"progress": 100, "claimed": true, "completed": true}},
		"activeBoosts": [{"id": "income", "idleMultiplier": 2, "expiresAt": NOW + 100}],
		"sessionMissions": {"dailyClaimedGtp": 7, "missions": [{"id": "taps_50", "progress": 12}]},
		"dailyDumpState": {"activeRuntime": {"phase": "running", "score": 17, "endsAt": NOW + 2000}},
		"rewardedCooldowns": {"incomeBoostAt": NOW - 1000}, "settings": {"sfx": false},
		"activeEvent": {"type": "mega_clog", "taps": 12, "tapTarget": 120, "endsAt": NOW + 100},
	}
	save = SaveMigration.decode(JSON.parse_string(JSON.stringify(data)), NOW)
	_expect(save.currentPP.e == 829 and save.runPPEarned == save.currentPP, errors, "huge v2 PP")
	_expect(save.paidProductionMultiplier == 2 and save.paidBathroomChargeBonus == 1
		and save.paidOfflineCapHours == 4 and save.ownedIapProducts.size() == 1, errors, "legacy paid pack")
	_expect(save.autoBuySpeedLevel == 6 and save.royalFlushLevels == {"rf_autobuy_speed": 6},
		errors, "keep higher Royal Flush speed")
	_expect(save.claimedGeneratorMilestones == {"plunger_intern": [10, 25]}
		and save.achievements.taps_100.claimed, errors, "keep valid milestones and achievements")
	_expect(save.activeBoosts[0].idleMultiplier == 2 and save.activeEvent.taps == 12
		and save.dailyDumpState.activeRuntime.score == 17, errors, "runtime state migration")
	_expect(save.sessionMissions.dailyClaimedGtp == 7 and save.sessionMissions.missions[0].progress == 12
		and save.rewardedCooldowns.incomeBoostAt == NOW - 1000, errors, "cooldowns and daily cap")
	data.erase("paidProductionMultiplier")
	data.autoBuySpeedLevel = 9
	save = SaveMigration.decode(data, NOW)
	_expect(save.paidProductionMultiplier == 1 and save.royalFlushLevels.rf_autobuy_speed == 9,
		errors, "new pack and legacy speed")
	data.activeEvent = {"type": "toilet_quake"}
	data.eventCompletions = {"toilet_quake": 5}
	data.currentWorldId = "old_world"
	data.unlockedWorlds = ["old_world"]
	save = SaveMigration.decode(data, NOW)
	_expect(save.activeEvent == null and save.eventCompletions.toilet_quake == 5,
		errors, "retired event keeps historical counter only")
	_expect(save.currentWorldId == "home_bathroom" and save.unlockedWorlds.has("old_world"),
		errors, "unavailable backdrop preserves recorded ownership")


static func _split_reward_ads(path: String, errors: Array[String]) -> void:
	var store := SaveStore.new(path)
	var old := SaveSchema.fresh(NOW)
	GtpBalance.roll(old, NOW)
	old.rewardedCooldowns.stockReadyAt.erase("ad_tap")
	old.rewardedCooldowns.stockReadyAt.ad_x2 = NOW + 12000
	old.journey.limits = {"income_boost": 3, "boost": 2, "tap_boost": 1}
	old.journey.stock = {"timed0": 2}
	_expect(store.write(old, NOW), errors, "pre-split v5 save")
	var migrated := store.restore(NOW)
	var limits: Dictionary = migrated.journey.limits
	_expect(limits.income_boost == 3 and limits.ad_tap == 3 and limits.boost == 2 and limits.tap_boost == 1
			and migrated.rewardedCooldowns.stockReadyAt.ad_tap == NOW + 12000
			and migrated.journey.stock.size() == 1 and migrated.journey.stock.timed0 == 2,
			errors, "old pairs count once for each placement")
	migrated.journey.limits.ad_tap += 1
	migrated.rewardedCooldowns.stockReadyAt.ad_tap = NOW + 72000
	_expect(store.write(migrated, NOW + 12000), errors, "write split quotas")
	var loaded := store.restore(NOW + 12000)
	_expect(loaded.journey.limits.ad_tap == 4 and loaded.journey.limits.income_boost == 3
			and loaded.rewardedCooldowns.stockReadyAt.ad_tap == NOW + 72000
			and loaded.rewardedCooldowns.stockReadyAt.ad_x2 == NOW + 12000, errors, "migration runs only once")
	var invalid := loaded.duplicate(true)
	invalid.rewardedCooldowns.stockReadyAt.ad_tap = "bad timer"
	_expect(store.import_json(store.export_json(invalid), NOW).is_empty() and store.restore(NOW).journey.limits.ad_tap == 4,
			errors, "reject malformed timer without changing live save")
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string("invalid")
	file.close()
	var backup := store.restore(NOW)
	_expect(store.recovered and backup.journey.limits.ad_tap == 3 and backup.journey.stock.timed0 == 2,
			errors, "pre-split backup keeps both quotas and original pairs")


static func _campaign_backup(path: String, errors: Array[String]) -> void:
	var old := SaveSchema.fresh(NOW)
	for key: String in SaveSchema.V4_FIELDS:
		old.erase(key)
	old.schemaVersion = 3
	old.flushCount = 25
	old.flushPower = 4000
	old.runPPEarned = Big.of(24999).data()
	var store := SaveStore.new(path)
	var original := store.export_json(old)
	var output := FileAccess.open(path, FileAccess.WRITE)
	output.store_string(original)
	output.close()
	var state := store.restore(NOW)
	_expect(state.schemaVersion == SaveSchema.VERSION and state.legacyFlushCount == 25 and state.flushPower == 4000
		and state.unlockedWorlds.size() == 12 and Big.of(state.runPPEarned).gte(24999),
		errors, "v3 player retains current run and every world")
	_expect(store.write(state, NOW) and store.write(state, NOW + 1), errors, "v4 autosaves")
	var source := path + ".before-campaign"
	_expect(FileAccess.file_exists(source) and FileAccess.get_file_as_string(source) == original,
		errors, "exact v3 recovery point survives backup rotation")
	_expect(store.preview_import(JSON.stringify(old), NOW).is_empty(), errors, "v3 digest required")
	_expect(not store.reset(state, NOW + 2).is_empty() and not FileAccess.file_exists(source),
		errors, "explicit reset removes v3 checkpoint")


static func _local_files(path: String, errors: Array[String]) -> void:
	var store := SaveStore.new(path)
	var state := store.restore(NOW)
	_expect(state.gtp == 0 and state.offlineReward == null, errors, "fresh defaults")
	state.settings.language = "pl"
	state.settings.music = false
	state.currentPP = {"m": 3.9696784881743876, "e": 1478}
	state.gtp = 80
	state.redeemedPurchaseHashes.append("transaction".sha256_text())
	_expect(store.write(state, NOW) and state.saveRevision == 1, errors, "first write")
	var second := SaveStore.new(path)
	var restored := second.restore(NOW + 1)
	_expect(restored.currentPP.e == 1478 and restored.currentPP.m == state.currentPP.m,
		errors, "full precision round trip")
	_expect(restored.settings.language == "pl" and not restored.settings.music,
		errors, "settings round trip")
	state.gtp = 90
	_expect(store.write(state, NOW + 1) and state.saveRevision == 2, errors, "revision advances")
	_expect(not second.write(restored, NOW + 2), errors, "stale writer cannot overwrite")
	var text := store.export_json(state)
	var corrupt := text.replace("1478", "1479")
	var invalid: Array[String] = [
		"{}", "[1]", "{", '{"foo": 2}', '{"schemaVersion": 4, "gtp": 20}',
		'{"schemaVersion":2, "gtp": "failed"}', '{"gtp":1, "currentPP":{"m":1}}',
		'{"gtp":1, "dailyChallenges":[null]}', '{"gtp":1, "lastDailyClaim":"2026-02-29"}',
		'{"gtp":1, "activeEvent":{"type":"mega_clog","targets":[{}]}}',
		'{"gtp":1, "dailyDumpState":{"activeRuntime":{"phase":"broken"}}}',
		'{"schemaVersion":2,"gtp":10,"paidProductionMultiplier":1e97}',
		'{"schemaVersion":2,"gtp":10,"flushPower":1e250}',
		'{"gtp":10,"activeBoosts":[{"id":"a","idleMultiplier":5}]}',
		'{"gtp":1, "currentPP":{"m":1,"e":2,"m64":"0000000000000000"}}',
		'{"gtp":1, "currentPP":{"m":1,"e":2,"m64":"000000000000f87f"}}',
		'{"gtp":1, "currentPP":{"m":1,"e":2,"m64":"no"}}',
		JSON.stringify(state), corrupt, " ".repeat(SaveStore.MAX_BYTES + 1),
	]
	for i: int in invalid.size():
		_expect(store.import_json(invalid[i], NOW + 10).is_empty(), errors, "invalid import %d" % i)
	_expect(FileAccess.get_file_as_string(path) == text, errors, "invalid imports leave disk untouched")
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(corrupt)
	file.close()
	restored = store.restore(NOW + 100)
	_expect(store.recovered and restored.gtp == 80, errors, "checksum failure restores backup")
	restored.gtp += 30
	_expect(store.write(restored, NOW + 100), errors, "resume from recovered save")
	_expect(SaveStore.new(path + ".bak").restore(NOW).gtp == 80, errors, "corruption never rotates")
	file = FileAccess.open(path, FileAccess.WRITE)
	file.close()
	restored = store.restore(NOW + 101)
	_expect(store.recovered and restored.gtp == 80 and store.write(restored, NOW + 101),
		errors, "recover after truncation")
	restored = store.import_json('{"schemaVersion":1,"gtp":10,"lastSave":123456}', NOW + 102)
	_expect(restored.gtp == 10 and restored.lastActiveTimestamp == 123456,
		errors, "import preserves original last activity")
	_expect(restored.redeemedPurchaseHashes.size() == 1, errors, "import retains receipt hashes")
	_expect(SaveStore.new(path + ".before-import").restore(NOW).gtp == 80, errors, "pre-import copy")
	restored = store.import_json(text, NOW + 103)
	_expect(restored.gtp == 90 and restored.saveRevision > 2, errors, "native export reimport")
	var reset := store.reset(restored, NOW + 104)
	_expect(reset.gtp == 0 and reset.currentPP.m == 0 and reset.settings.language == "pl"
		and reset.redeemedPurchaseHashes.size() == 1, errors, "reset retains settings and receipt hashes")
	_expect(not FileAccess.file_exists(path + ".bak") and not FileAccess.file_exists(path + ".before-import")
		and store.restore(NOW + 105).gtp == 0,
		errors, "reset cannot resurrect a backup")


static func _settings_export(path: String, errors: Array[String]) -> void:
	# The original engine generated this JSON using the Settings export path.
	var fixture: Dictionary = LEGACY_EXPORT.data
	var raw: Dictionary = JSON.parse_string(fixture.exported)
	var store := SaveStore.new(path)
	store.restore(fixture.now)
	var state := store.import_json(fixture.exported, fixture.now)
	_expect(not state.is_empty(), errors, "original TypeScript Settings export")
	if state.is_empty():
		return
	for key: String in ["gtp", "tapCount", "flushCount", "flushPower", "highestCPS", "lastActiveTimestamp"]:
		_expect(is_equal_approx(state[key], raw[key]), errors, "original export " + key)
	for key: String in ["currentPP", "runPPEarned", "lifetimePPEarned", "highestPPS"]:
		_expect(is_equal_approx(state[key].m, raw[key].m) and state[key].e == raw[key].e,
			errors, "original export " + key)
	_expect(state.generators.plunger_intern == 10 and state.claimedGeneratorMilestones.plunger_intern.has(10)
		and state.purchasedRunUpgrades.more_fiber == 1, errors, "exported purchases")
	_expect(state.achievements.size() == raw.achievements.size() and state.achievements.taps_100.completed,
		errors, "exported achievements")
	_expect(state.settings.reducedMotion and not state.settings.haptics and state.ownedIapProducts.has("convenience_pack"),
		errors, "exported preferences and pack")
	_expect(state.dailyDumpState.activeRuntime.taps == 20 and state.activeEvent.type == "golden_rain",
		errors, "exported timed activities")
	_expect(state.dailyChallenges[0].description == "Reach combo" and state.dailyChallenges[0].target == 10,
		errors, "restore localized challenge text without losing target")
	# The original client used the selected home bonus. Reproduce its inputs
	# separately before verifying the new best-unlocked-world rule.
	var reference := state.duplicate(true)
	reference.unlockedWorlds = [reference.currentWorldId]
	var original := Economy.new(reference, GameCatalog.load_data())
	OfflineRewards.stage(reference, fixture.now, original.production(fixture.now))
	_expect(reference.offlineReward != null and reference.offlineReward.awayMs == fixture.awayMs
		and is_equal_approx(Big.of(reference.offlineReward.earned).num(),
			Big.of(fixture.earned).num()*Expansion.rate(reference,fixture.now)*0.5), errors, "TS vs native offline offer")
	var economy := Economy.new(state, GameCatalog.load_data())
	OfflineRewards.stage(state, fixture.now, economy.production(fixture.now))
	_expect(state.offlineReward != null and state.offlineReward.awayMs == fixture.awayMs
		and is_equal_approx(Big.of(state.offlineReward.earned).num(),
			Big.of(fixture.earned).num()*Expansion.rate(state,fixture.now)*0.525), errors, "unselected Castle adds 5 percent offline")
	_expect(store.write(state, fixture.now) and store.restore(fixture.now).activeEvent.spawnedCount == 3,
		errors, "reopen imported save as native snapshot")


static func _offline(path: String, errors: Array[String]) -> void:
	var prod := {"pps": Big.of(2), "offlineCapHoursBonus": 0}
	for hours: int in [1, 24, 168, 720]:
		var sample := SaveSchema.fresh(NOW)
		var away := OfflineRewards.stage(sample, NOW + hours * HOUR, prod)
		_expect(away == mini(hours, 48) * HOUR, errors, "absence %dh" % hours)
		_expect(sample.offlineReward.awayMs == mini(hours, 8) * HOUR, errors, "base cap %dh" % hours)
		_expect(OfflineRewards.claim(sample) and is_equal_approx(Big.of(sample.currentPP).num(),
			mini(hours, 8) * 3600.0), errors, "analytical reward %dh" % hours)
	var state := SaveSchema.fresh(NOW)
	OfflineRewards.stage(state, NOW + 5000, prod)
	_expect(state.offlineReward == null, errors, "strict five-second threshold")
	OfflineRewards.stage(state, NOW + 10001, prod)
	_expect(state.offlineReward.awayMs == 5001, errors, "just above threshold")
	state = SaveSchema.fresh(NOW)
	OfflineRewards.stage(state, NOW + HOUR, {"pps": Big.of(0), "offlineCapHoursBonus": 0})
	_expect(state.offlineReward == null, errors, "zero income")
	prod.offlineCapHoursBonus = 4
	OfflineRewards.stage(state, NOW + 20 * HOUR, prod)
	_expect(state.offlineReward.awayMs == 12 * HOUR, errors, "paid extra hours")
	prod.offlineCapHoursBonus = 30
	state = SaveSchema.fresh(NOW)
	var later := NOW + 72 * HOUR
	OfflineRewards.stage(state, later, prod)
	_expect(state.offlineReward.awayMs == 24 * HOUR, errors, "hard 24-hour limit")
	var store := SaveStore.new(path)
	store.restore(later)
	_expect(store.write(state, later), errors, "persist unclaimed reward")
	state = store.restore(later)
	OfflineRewards.stage(state, later + HOUR, prod)
	_expect(OfflineRewards.claim(state, true) and not OfflineRewards.claim(state),
		errors, "one double claim despite reopen and repeated resume")
	_expect(is_equal_approx(Big.of(state.currentPP).num(), 172800.0)
		and state.currentPP == state.runPPEarned and state.currentPP == state.lifetimePPEarned,
		errors, "claim updates all PP balances exactly once")
	_expect(store.write(state, later + HOUR), errors, "persist claim")
	state = store.restore(later + HOUR)
	OfflineRewards.stage(state, later + HOUR, prod)
	OfflineRewards.stage(state, later - HOUR, prod)
	_expect(store.write(state, later - HOUR), errors, "rollback save")
	state = store.restore(later + HOUR)
	OfflineRewards.stage(state, later + HOUR, prod)
	_expect(state.offlineReward == null and not OfflineRewards.claim(state),
		errors, "clock rollback and restoration do not pay twice")

static func _store_import(path: String, errors: Array[String]) -> void:
	var store := SaveStore.new(path)
	var state := store.restore(NOW)
	var forged := SaveSchema.fresh(NOW)
	forged.ownedIapProducts = ["toilet_tycoon_pack", "remove_ads"]
	forged.removeAds = true
	forged.ownedSkins.append("toilet_tycoon")
	forged.equippedSkinId = "toilet_tycoon"
	forged.settings.analytics = true
	forged.tapCount = 42
	var imported := store.import_json(store.export_json(forged), NOW + 1, state)
	_expect(imported.tapCount == 42 and not imported.removeAds and imported.ownedIapProducts.is_empty()
		and not imported.settings.analytics and imported.equippedSkinId == "classic_poop",
		errors, "Android import separates progression, receipts and consent")
	var digest := "purchase".sha256_text()
	imported.redeemedPurchaseHashes.append(digest)
	imported.purchaseLedger[digest] = "toilet_tycoon_pack:restored"
	_expect(store.write(imported, NOW + 2) and store.restore(NOW + 3).purchaseLedger == imported.purchaseLedger,
		errors, "restored bonus survives disk roundtrip")
	imported.purchaseLedger[digest] = "unlisted_sku"
	_expect(not store.write(imported, NOW + 4), errors, "unknown ledger identifiers rejected")


static func _before_inspection(path: String, errors: Array[String]) -> void:
	var store := SaveStore.new(path)
	var old := SaveSchema.fresh(NOW)
	old.erase("lastInspectionMin")
	old.journey.erase("previewVersion")
	old.wardrobePurchases = ["s02", "c01", "a01"]
	old.gtp = 52
	old.tapCount = 74
	old.cloudRevision = 7
	old.cloudPlayer = "a".repeat(64)
	var blob := store.export_json(old)
	var preview := store.preview_import(blob, NOW)
	_expect(preview.get("lastInspectionMin") == 0 and preview.get("cloudRevision") == 7 and preview.get("cloudPlayer") == old.cloudPlayer, errors, "pre-inspection cloud preview")
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(blob)
	file.close()
	var restored := store.restore(NOW)
	_expect(restored.gtp == 52 and restored.tapCount == 74, errors, "pre-inspection local save")
	var backup := FileAccess.open(path + ".bak", FileAccess.WRITE)
	backup.store_string(blob)
	backup.close()
	file = FileAccess.open(path, FileAccess.WRITE)
	file.store_string("{}")
	file.close()
	restored = store.restore(NOW)
	_expect(store.recovered and restored.gtp == 52, errors, "pre-inspection backup")
	_expect(restored.wardrobePurchases == old.wardrobePurchases, errors, "keep retired shop offers from backup")
	var invalid := restored.duplicate(true)
	invalid.journey.previewVersion = 2
	_expect(store.import_json(store.export_json(invalid), NOW).is_empty()
		and restored.journey.previewVersion == ChestDrops.VERSION and restored.wardrobePurchases == old.wardrobePurchases,
		errors, "reject unknown chest table without mutating restored save")
	old.erase("tapCount")
	_expect(store.preview_import(store.export_json(old), NOW).is_empty() and restored.tapCount == 74, errors, "still reject missing required fields without mutation")
