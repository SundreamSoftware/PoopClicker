class_name SaveMigration
extends RefCounted
## Pure JSON boundary. An empty result rejects the document without touching a
## live session. Catalog IDs and persisted types are validated before gameplay.

# Historical builds listed these types. The reference v2 decoder already
# discards their live runtime. Keep historical counters without scheduling them.
const RETIRED_EVENTS := [
	"toilet_paper_storm", "clogged_toilet", "burrito_rush", "toilet_quake", "mystery_flush",
]
const PP_KEYS := ["currentPP", "runPPEarned", "lifetimePPEarned", "highestPPS"]
const DUMP_TIERS := ["none", "bronze", "silver", "gold", "diamond"]
const MAX_COUNTER := 9007199254740991 # largest consecutive integer in a JS Number

static func decode(raw: Dictionary, now_ms: int) -> Dictionary:
	var version: Variant = raw.get("schemaVersion", 1)
	if not _number(version) or version < 1 or version > SaveSchema.ERA_VERSION or version != int(version):
		return {}
	var fields := ["pp", "currentPP", "gtp", "tapCount", "flushCount", "runPPEarned"]
	if not fields.any(func(key: String) -> bool: return raw.has(key)):
		return {}
	var data := raw.duplicate(true)
	var save := SaveSchema.fresh(now_ms)
	if version == SaveSchema.ERA_VERSION:
		if not data.get("era") is Dictionary:
			return {}
		# Never truncate a malformed counter across a Flood or Prestige boundary.
		for key: String in ["flushCount", "flushPower"]:
			var value: Variant = data.get(key)
			if not _number(value) or value < 0 or value != floorf(value):
				return {}
		save.era = {}
	elif data.has("era"):
		return {}
	if version < 5:
		data.erase("journey")
		if version == 4 and data.get("vault") is Dictionary and data.vault.get("stars") is Array and data.vault.stars.size() == 12:
			data.vault.stars.append_array([0,0,0])
	elif not Expansion.valid(data.get("journey")):
		return {}
	if data.has("offers") and not ContextOffers.valid(data.offers): return {}
	if version >= 3:
		for key: String in save:
			if key in ["wardrobePurchases","wardrobe","lastInspectionMin","offers","cloudRevision","cloudPlayer","cloudEarned","cloudSpent"]: continue # Optional extension for existing v5 saves.
			if key == "journey" and version < 5: continue
			if key in SaveSchema.PERK_FIELDS or key in SaveSchema.STORE_FIELDS:
				continue # Optional extension of native v4.
			if not raw.has(key) and (version >= 4 or key not in SaveSchema.V4_FIELDS):
				return {}
	if version < 4:
		for key: String in SaveSchema.V4_FIELDS + SaveSchema.PERK_FIELDS + SaveSchema.STORE_FIELDS:
			data.erase(key)
	else:
		if not raw.vault is Dictionary or not ChestInventory.upgrade(data.vault):
			return {}
		if not raw.campaign is Dictionary or not RoomCampaign.valid(raw.campaign):
			return {}
		if not _number(raw.legacyFlushCount) or raw.legacyFlushCount < 0 or raw.legacyFlushCount != floorf(raw.legacyFlushCount):
			return {}
	if version == 1 and not raw.has("runPPEarned") and not raw.has("flushPower"):
		var prestige: Variant = raw.get("prestigeBonus", 0)
		var gtp: Variant = raw.get("gtp", 0)
		if not _number(prestige) or not _number(gtp):
			return {}
		data.flushPower = floorf(prestige if prestige > 0 else gtp * 0.1)
	data.schemaVersion = SaveSchema.ERA_VERSION if save.has("era") else SaveSchema.VERSION
	data.currentPP = raw.get("currentPP", raw.get("pp", 0))
	data.runPPEarned = raw.get("runPPEarned", data.currentPP)
	data.lifetimePPEarned = raw.get("lifetimePPEarned", data.runPPEarned)
	data.purchasedRunUpgrades = raw.get("purchasedRunUpgrades", raw.get("upgrades", {}))
	data.equippedSkinId = raw.get("equippedSkinId", raw.get("equippedSkin", "classic_poop"))
	data.lastSaveTimestamp = raw.get("lastSaveTimestamp", raw.get("lastSave", now_ms))
	data.lastActiveTimestamp = raw.get("lastActiveTimestamp", data.lastSaveTimestamp)
	for key: String in PP_KEYS:
		var amount := _amount(data.get(key, 0))
		if amount.is_empty():
			return {}
		save[key] = amount
		data.erase(key)
	# Only the native wallet is signed. Keep legacy and nested counters unsigned.
	if version >= 5 and _number(data.get("gtp")) and data.gtp < 0:
		if data.gtp < -MAX_COUNTER or data.gtp != floorf(data.gtp): return {}
		save.gtp = int(data.gtp)
		data.erase("gtp")
	if not _apply(save, data) or not _valid_dates(save):
		return {}
	# Each old ad awarded both items. The new timer is always saved, even
	# when no tap ad has been claimed today and its daily counter is absent.
	if version >= 5 and not data.rewardedCooldowns.get("stockReadyAt", {}).has("ad_tap"):
		var ready: Dictionary = save.rewardedCooldowns.stockReadyAt
		ready.ad_tap = ready.ad_x2
		if save.journey.limits.has("income_boost"):
			save.journey.limits.ad_tap = save.journey.limits.income_boost
	# Reject impossible multiplicative inputs instead of passing an overflow
	# to the production model or silently discarding the player's progression.
	if save.paidProductionMultiplier > 2 or save.permanentProductionBonus > 1:
		return {}
	if save.flushPower > IncomeModel.FP_LIMIT or save.saveRevision >= MAX_COUNTER:
		return {}
	# Validate against the matching catalog, including era-only generator IDs.
	var catalog := EraEconomy.catalog() if save.has("era") else GameCatalog.load_data()
	if version < 4:
		if not save.unlockedWorlds is Array:
			return {}
		# Pre-campaign builds granted every eligible room on the next sync.
		for room: Dictionary in preload("res://data/catalog.json").data.WORLDS:
			if save.flushCount >= room.unlockFlushCount and room.id not in save.unlockedWorlds:
				save.unlockedWorlds.append(room.id)
	if save.journey.previewTier != "":
		var tier: String = save.journey.previewTier
		var index: int = save.journey.previewRoll
		if not data.journey.has("previewVersion"):
			# An old index would identify a different reward. Refund the reroll,
			# leaving the unopened chest and key in the player's inventory.
			if index >= catalog.CHEST_ROLLS.get(tier, []).size(): return {}
			save.journey.previewTier = ""
			save.journey.previewRoll = 0
			save.journey.limits.erase("chest_repeat")
		else:
			var rows := ChestDrops.odds(tier, save)
			if index >= rows.size() or rows[index].weight <= 0: return {}
	if not _validate_inventories(save, catalog) or not _validate_progress(save, catalog):
		return {}
	# Validate against the normalized inventory. Drop only the cosmetic override
	# when a release build restores a debug look containing unavailable items.
	WardrobeCatalog.revalidate(save)
	if not SkinPerks.restore(save, not data.has("skinMaterialPurchases")):
		return {}
	if version < 4:
		save.legacyFlushCount = save.flushCount
		save.campaign = RoomCampaign.legacy(save)
		if save.activeEvent != null and save.activeEvent.get("type") == "golden_rain":
			save.activeEvent.legacyPayout = true
	if save.legacyFlushCount > save.flushCount or not ChestInventory.valid(save.vault) or not RoomCampaign.valid(save.campaign):
		return {}
	for id: String in save.roomVariants:
		var variant: Variant = save.roomVariants[id]
		if id not in RoomVariants.OPTIONS or not _number(variant) or (variant != 0 and variant != 1):
			return {}
		save.roomVariants[id] = int(variant)
	if version < SaveSchema.VERSION and save.activeEvent != null:
		if save.activeEvent.get("type") in RETIRED_EVENTS:
			save.activeEvent = null
	if not _validate_active(save, catalog):
		return {}
	var settings: Dictionary = save.settings
	# Older saves without mix controls inherit defaults from SaveSchema.
	settings.sfxVolume = clampi(settings.sfxVolume, 0, 100)
	settings.musicVolume = clampi(settings.musicVolume, 0, 100)
	settings.musicTrack = clampi(settings.musicTrack, 0, 2 if "aurora" in save.vault.owned else 1)
	settings.uiScale = clampf(settings.uiScale, 0.85, 1.25)
	if settings.language not in ["en", "pl"]:
		settings.language = "en"
	if settings.fps not in [30, 60]:
		settings.fps = 60
	save.buyMultiplierIndex = mini(save.buyMultiplierIndex, 4 if save.purchasedRunUpgrades.has("run_bulk") else catalog.ECONOMY.buyMultipliers.size())
	save.dailyStreakCycle = maxi(1, save.dailyStreakCycle)
	save.flushPower = floorf(save.flushPower)
	if version < 5:
		save.journey.bestFlush = save.flushCount
		save.journey.created = maxi(0, now_ms - 8 * Expansion.DAY)
		save.journey.auto = 2 if save.autoBuyEarned else 0
		save.journey.oldGoal = save.flushCount - save.legacyFlushCount >= 100
		save.journey.starter = now_ms if save.flushCount in [2,3] else 0
		save.journey.runStart = save.totalPlayTimeMs
		for product: String in save.purchaseLedger.values():
			if product.begins_with("gtp_"): save.journey.first[product.trim_suffix(":restored").trim_suffix("_v2")] = true
		if save.flushCount > 0 and save.generators.is_empty():
			save.generators = {"plunger_intern":1,"fiber_farmer":1}
	if save.has("era") and not EraRules.valid(save):
		return {}
	return save


static func _number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(value)


static func _amount(value: Variant) -> Dictionary:
	if value is Dictionary:
		if not _number(value.get("m")) or not _number(value.get("e")):
			return {}
		if absf(value.e) > Big.MAX_EXPONENT or value.m < 0:
			return {}
		if value.has("m64"):
			if not value.m64 is String or value.m64.length() != 16:
				return {}
			var bits: String = value.m64
			if not bits.is_valid_hex_number(false) or bits.left(1) in ["+","-"]:
				return {}
			var exact := bits.hex_decode().decode_double(0)
			if not is_finite(exact) or exact < 0 or absf(exact - value.m) > 1e-14:
				return {}
			return Big.new(exact, value.e).data()
	elif not _number(value) or value < 0:
		return {}
	return Big.of(value).data()


# Godot JSON decodes numbers as floats. Use defaults to restore integral types
# without recursively trusting arbitrary keys or coercing strings to zero.
static func _apply(target: Dictionary, raw: Dictionary) -> bool:
	for key: String in target:
		if not raw.has(key):
			continue
		var value: Variant = raw[key]
		match typeof(target[key]):
			TYPE_INT, TYPE_FLOAT:
				if not _number(value):
					return false
				if target[key] is int:
					target[key] = int(clampf(value, 0, MAX_COUNTER))
				else:
					target[key] = maxf(0.0, value)
			TYPE_DICTIONARY:
				if not value is Dictionary:
					return false
				if target[key].is_empty():
					target[key] = value
				elif not _apply(target[key], value):
					return false
			TYPE_NIL:
				if value == null:
					continue
				if key in ["activeEvent", "activeRuntime", "offlineReward"]:
					if not value is Dictionary:
						return false
				elif key == "completedAt":
					if not _number(value):
						return false
					value = int(value)
				elif not value is String:
					return false
				target[key] = value
			_:
				if typeof(target[key]) != typeof(value):
					return false
				target[key] = value
	return true


static func _valid_dates(save: Dictionary) -> bool:
	for value: Variant in [save.lastDailyClaim, save.lastStreakSaverEarnDate, save.dailyChallengeDate,
			save.firstFlushOfDayClaimedDate, save.dailyDumpState.lastPlayedDate, save.sessionMissions.dateKey]:
		if value == null:
			continue
		var parts: PackedStringArray = value.split("-")
		if parts.size() != 3 or parts[0].length() != 4 or parts[1].length() != 2 or parts[2].length() != 2:
			return false
		var month := int(parts[1])
		var day := int(parts[2])
		if month < 1 or month > 12 or day < 1 or day > 31 or not parts[0].is_valid_int():
			return false
		var start := Time.get_unix_time_from_datetime_string("%04d-%02d-01T00:00:00" % [int(parts[0]), month])
		if Time.get_date_string_from_unix_time(start + (day - 1) * 86400) != value:
			return false
	return true


static func _indexed(entries: Array) -> Dictionary:
	var out: Dictionary = {}
	for item: Dictionary in entries:
		out[item.id] = item
	return out


static func _validate_inventories(save: Dictionary, catalog: Dictionary) -> bool:
	var generators := _indexed(catalog.GENERATORS)
	var royal := _indexed(catalog.ROYAL_FLUSH_NODES)
	var products := _indexed(catalog.IAP_PRODUCTS)
	var events := _indexed(catalog.EVENTS)
	for id: String in RETIRED_EVENTS:
		events[id] = {}
	var maps := {
		"generators": generators, "purchasedRunUpgrades": _indexed(catalog.UPGRADES),
		"royalFlushLevels": royal, "eventCompletions": events,
		"lastEventEndedAt": events,
	}
	for key: String in maps:
		var entries: Dictionary = save[key]
		var definitions: Dictionary = maps[key]
		for id: String in entries.keys():
			var level: Variant = entries[id]
			if not _number(level):
				return false
			if not definitions.has(id) or level < 1:
				entries.erase(id)
			else:
				entries[id] = int(minf(MAX_COUNTER, level))
	for id: String in save.claimedGeneratorMilestones.keys():
		var levels: Variant = save.claimedGeneratorMilestones[id]
		if not levels is Array:
			return false
		if not generators.has(id):
			save.claimedGeneratorMilestones.erase(id)
			continue
		var unique: Array = []
		for value: Variant in levels:
			if not _number(value):
				return false
			if value >= 1 and not unique.has(int(value)):
				unique.append(int(value))
		save.claimedGeneratorMilestones[id] = unique
	for key: String in ["wardrobePurchases", "ownedSkins", "unlockedWorlds", "ownedIapProducts", "redeemedPurchaseHashes"]:
		var ids: Dictionary = {}
		for id: Variant in save[key]:
			if not id is String:
				return false
			if key == "wardrobePurchases" and WardrobeCatalog.price(id) == 0 and not WardrobeCatalog.chest_only(id):
				continue
			if key == "ownedIapProducts" and not products.has(id):
				continue
			if key == "redeemedPurchaseHashes" and (id.length() != 64 or not id.is_valid_hex_number()):
				return false
			ids[id] = true
		save[key] = ids.keys()
	for digest: Variant in save.purchaseLedger:
		var id: Variant = save.purchaseLedger[digest]
		if digest not in save.redeemedPurchaseHashes or not id is String:
			return false
		var product: String = id.trim_suffix(":restored")
		if product.begins_with("gtp_"):
			product = product.trim_suffix("_v2")
		if id != "revoked" and not products.has(product):
			return false
	if save.autoBuyUnlocked and Expansion.paid_auto(save) == 0:
		save.autoBuyEarned = true
	if not save.ownedSkins.has("classic_poop"):
		save.ownedSkins.push_front("classic_poop")
	if not save.unlockedWorlds.has("home_bathroom"):
		save.unlockedWorlds.push_front("home_bathroom")
	# A legacy installation may reference a costume or backdrop that has
	# since been withdrawn. Retain ownership, display a supported asset.
	if not save.ownedSkins.has(save.equippedSkinId) or not catalog.MATERIAL_BY_SKIN.has(save.equippedSkinId):
		save.equippedSkinId = "classic_poop"
	# Older saves persisted the costume alone. Recover its original material.
	if save.equippedSkinId not in catalog.P4_COLLECTION_SKIN_IDS:
		save.equippedCostumeId = save.equippedSkinId
		var material := GameCatalog.material(save.equippedSkinId)
		save.equippedSkinId = "classic_poop"
		for base: String in catalog.P4_COLLECTION_SKIN_IDS:
			if GameCatalog.material(base) == material:
				save.equippedSkinId = base
				if base not in save.ownedSkins:
					save.ownedSkins.append(base)
				break
	if save.equippedCostumeId in SkinPerks.ACCESSORIES:
		save.equippedAccessoryId = save.equippedCostumeId
	if save.equippedAccessoryId not in SkinPerks.ACCESSORIES or save.equippedAccessoryId not in save.ownedSkins:
		save.equippedAccessoryId = ""
	if not SkinPerks.valid_costume(save, save.equippedCostumeId):
		save.equippedCostumeId = ""
	if not save.unlockedWorlds.has(save.currentWorldId) or not catalog.BACKDROPS.has(save.currentWorldId):
		save.currentWorldId = "home_bathroom"
	if save.autoBuyStrategy not in catalog.AUTO_BUY_STRATEGIES:
		save.autoBuyStrategy = "balanced"
	var servo: String = catalog.AUTO_BUY_SPEED_NODE_ID
	var speed := maxi(save.autoBuySpeedLevel, save.royalFlushLevels.get(servo, 0))
	save.autoBuySpeedLevel = mini(speed, royal[servo].maxLevel)
	if speed > 0:
		save.royalFlushLevels[servo] = save.autoBuySpeedLevel
	save.paidProductionMultiplier = maxf(1, save.paidProductionMultiplier)
	if save.ownedIapProducts.has("convenience_pack"):
		var grants: Dictionary = products.convenience_pack.grants
		save.paidOfflineCapHours = maxi(save.paidOfflineCapHours, grants.offlineCapHours)
		save.paidBathroomChargeBonus = maxi(save.paidBathroomChargeBonus, grants.bathroomChargeBonus)
	return true


static func _validate_progress(save: Dictionary, catalog: Dictionary) -> bool:
	var achievements := _indexed(catalog.ACHIEVEMENTS)
	for id: String in save.achievements.keys():
		var value: Variant = save.achievements[id]
		if not achievements.has(id):
			save.achievements.erase(id)
			continue
		var row := {"progress": 0.0, "claimed": false, "completed": false,
			"discovered": false, "completedAt": null}
		if not value is Dictionary or not _apply(row, value):
			return false
		save.achievements[id] = row
	for value: Variant in save.sessionMissions.missions:
		var row := {"id": "", "progress": 0.0, "claimed": false, "target": 0, "reward": 0}
		if not value is Dictionary or not _apply(row, value) or row.id.is_empty():
			return false
		value.merge(row, true)
	var templates := _indexed(catalog.CHALLENGE_TEMPLATES)
	for value: Variant in save.dailyChallenges:
		var row := {"templateId": "", "category": "", "metric": "", "name": "", "description": "",
			"target": 0, "progress": 0.0, "completed": false, "claimed": false,
			"rewardGtp": 0, "rewardBoostMinutes": 0}
		if not value is Dictionary or not _apply(row, value) or row.target < 1:
			return false
		if not templates.has(row.templateId):
			return false
		# Legacy descriptions had a formatted target appended. Native panels
		# translate the base phrase and display the saved target separately.
		var template: Dictionary = templates[row.templateId]
		for key: String in ["category", "metric", "name", "description"]:
			row[key] = template[key]
		value.merge(row, true)
	var stock_boosts := {}
	for value: Variant in save.activeBoosts:
		var row := {"id": "", "label": "", "expiresAt": 0, "tapMultiplier": 1.0, "idleMultiplier": 1.0}
		if not value is Dictionary or not _apply(row, value) or row.id.is_empty():
			return false
		if row.tapMultiplier > 2 or row.idleMultiplier > 2:
			return false
		if row.label in [Expansion.DOUBLE_TAP, Expansion.DOUBLE_PRODUCTION]:
			if stock_boosts.has(row.label): return false
			var tap: bool = row.label == Expansion.DOUBLE_TAP
			if row.tapMultiplier != (2 if tap else 1) or row.idleMultiplier != (1 if tap else 2):
				return false
			stock_boosts[row.label] = true
		value.merge(row, true)
	return true


static func _validate_active(save: Dictionary, catalog: Dictionary) -> bool:
	if save.offlineReward != null:
		var pending: Dictionary = save.offlineReward
		var amount := _amount(pending.get("earned"))
		if amount.is_empty() or not _number(pending.get("awayMs")) or pending.awayMs <= 0:
			return false
		if not pending.get("atCap",false) is bool: return false
		save.offlineReward = {"awayMs": int(pending.awayMs), "earned": amount}
		if pending.has("atCap"): save.offlineReward.atCap = pending.atCap
	var dump: Dictionary = save.dailyDumpState
	if dump.lastTier not in DUMP_TIERS:
		dump.lastTier = "none"
	if dump.activeRuntime != null:
		var row := {"phase": "", "startedAt": 0, "endsAt": 0, "countdownEndsAt": 0,
			"score": 0, "taps": 0, "combo": 0.0, "peakCombo": 0.0, "rewardTier": "none",
			"gtpReward": 0, "rollingCps": 0, "tapTimestamps": []}
		if not _apply(row, dump.activeRuntime) or row.rewardTier not in DUMP_TIERS:
			return false
		if row.phase not in ["countdown", "running", "finished"]:
			return false
		for timestamp: Variant in row.tapTimestamps:
			if not _number(timestamp):
				return false
		dump.activeRuntime.merge(row, true)
	if save.activeEvent != null:
		var event: Dictionary = save.activeEvent
		var row := {"defId": "", "type": "", "skinPerk": "", "costume": "", "accessory": "", "startedAt": 0, "endsAt": 0, "taps": 0, "tapTarget": 0,
			"completed": false, "failed": false, "rewardClaimed": false, "caughtCount": 0,
			"spawnedCount": 0, "caughtGtp": 0, "inspectionMin": 4, "inBandMs": 0, "bandScore": 0.0}
		if not _apply(row, event) or not _indexed(catalog.EVENTS).has(row.type):
			return false
		if float(row.inspectionMin) not in Progression.RULES.data.plumber.starts or row.caughtGtp < 0 or row.caughtGtp > 150:
			return false
		if row.defId.is_empty():
			row.defId = row.type
		if row.defId != row.type:
			return false
		event.merge(row, true)
		if event.costume in SkinPerks.ACCESSORIES:
			event.accessory = event.costume
		if event.accessory not in SkinPerks.ACCESSORIES or event.accessory not in save.ownedSkins:
			event.accessory = ""
		if not SkinPerks.valid_costume(save, event.costume):
			event.costume = ""
		if not SkinPerks.can_use(save, event.skinPerk):
			event.skinPerk = ""
		if event.has("legacyPayout") and (row.type != "golden_rain" or not event.legacyPayout is bool):
			return false
		if event.has("caughtPP"):
			event.caughtPP = _amount(event.caughtPP)
			if event.caughtPP.is_empty():
				return false
		if event.has("fieldCoveredAt"):
			if not _number(event.fieldCoveredAt) or event.fieldCoveredAt < row.startedAt or event.fieldCoveredAt > MAX_COUNTER:
				return false
			event.fieldCoveredAt = int(event.fieldCoveredAt)
		for key: String in ["phase", "phaseTapTarget", "lastCpsSampleAt"]:
			if event.has(key) and not _number(event[key]):
				return false
		if row.type == "mega_clog" and event.get("phaseTapTarget", 1) < 1:
			event.erase("phaseTapTarget") # LiveEvents.restore derives it from the definition.
		if not event.get("targets", []) is Array:
			return false
		for target: Variant in event.get("targets", []):
			if not target is Dictionary or not target.get("id") is String:
				return false
			if not target.get("caught", false) is bool:
				return false
			target.caught = target.get("caught", false)
			if target.has("expiresAt") and not _number(target.expiresAt):
				return false
			for key: String in ["x", "y", "originX", "originY", "vx", "vy", "bornAt", "frame"]:
				if not _number(target.get(key)):
					return false
			if row.type == "golden_rain" and target.vy <= 0:
				return false
	return true
