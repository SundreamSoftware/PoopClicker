class_name CollectionProgress
extends RefCounted
## Canonical IDs, including legacy costumes, are durable. P4 material aliases
## provide a shared appearance without erasing which costume the player wore.

signal unlocked(id: String)

var absence_ms := 0
var _save: Dictionary
var _catalog: Dictionary
var _skins: Dictionary = {}
var _achievements: Dictionary = {}
var _worlds: Dictionary = {}
var _material_to_skin: Dictionary = {}
var _tap_rows: Array[Dictionary] = []
var _idle_rows: Array[Dictionary] = []

func _init(state: Dictionary, catalog: Dictionary) -> void:
	_save = state
	_catalog = catalog
	for skin: Dictionary in catalog.SKINS:
		_skins[skin.id] = skin
	for world: Dictionary in catalog.WORLDS:
		_worlds[world.id] = world
	for skin: Dictionary in catalog.COLLECTION_SKINS:
		_material_to_skin[catalog.MATERIAL_BY_SKIN[skin.id]] = skin.id
	for row: Dictionary in catalog.ACHIEVEMENTS:
		_achievements[row.id] = row
		if row.metric in ["tapCount", "sessionTapCount", "highestCPS", "lifetimePPEarned", "highestPPS"]:
			_tap_rows.append(row)
		if row.metric in ["lifetimePPEarned", "highestPPS", "officeSessionMs"]:
			_idle_rows.append(row)
		if not state.achievements.has(row.id):
			state.achievements[row.id] = {
				"progress": 0.0, "claimed": false, "completed": false,
				"completedAt": null, "discovered": not row.hidden,
			}

func _completed() -> int:
	var total := 0
	for entry: Dictionary in _save.achievements.values():
		if entry.completed:
			total += 1
	return total

func _owned_count(ids: Array, definitions: Dictionary) -> int:
	var total := 0
	for id: String in ids:
		if definitions.has(id):
			total += 1
	return total

func percent() -> int:
	var events := 0
	var generators := 0
	for row: Dictionary in _catalog.EVENTS:
		if _save.eventCompletions.get(row.id, 0) > 0:
			events += 1
	for row: Dictionary in _catalog.GENERATORS:
		if _save.generators.get(row.id, 0) > 0 or (_save.has("era") and row.id in _save.era.generators):
			generators += 1
	var skins := _owned_count(_save.ownedSkins, _skins)
	var worlds := _owned_count(_save.unlockedWorlds, _worlds)
	var world_count := _worlds.size()
	if _save.has("era"):
		worlds = _save.era.discovered.size()
		world_count = EraRules.ROUTE.data.size()
	var completed := _completed()
	# Museum of Swirl cannot be a prerequisite for its own completion.
	# Preserve the original denominator and all partial progress values.
	if completed == _achievements.size() - 1 and not _save.achievements.collection_100.completed:
		if skins == _skins.size() and worlds == world_count and events == _catalog.EVENTS.size() and generators == _catalog.GENERATORS.size():
			return 100
	var sum := float(skins) / _skins.size() + float(worlds) / world_count
	sum += float(events) / _catalog.EVENTS.size() + float(generators) / _catalog.GENERATORS.size()
	sum += float(completed) / _achievements.size()
	return mini(100, floori(sum / 5.0 * 100))

func _tap_values() -> Dictionary:
	return {
		"tapCount": _save.tapCount, "sessionTapCount": _save.sessionTapCount,
		"highestCPS": _save.highestCPS, "highestPPS": Big.of(_save.highestPPS).num(),
		"lifetimePPEarned": Big.of(_save.lifetimePPEarned).num(),
	}

func _advance(row: Dictionary, value: float, now: int) -> bool:
	var state: Dictionary = _save.achievements[row.id]
	state.progress = maxf(state.progress, value)
	if state.completed or state.progress < row.target:
		return false
	state.completed = true
	state.discovered = true
	state.completedAt = now
	if row.has("rewardSkinId"):
		_grant(row.rewardSkinId)
	unlocked.emit(row.id)
	return true

func tap(now: int) -> bool:
	var values := _tap_values()
	var changed := false
	for row: Dictionary in _tap_rows:
		if _advance(row, values[row.metric], now):
			changed = true
	return changed

func idle(now: int) -> bool:
	# While the player is idle, only these three metrics can change without
	# a transaction, auto-purchase, completed event or calendar transition.
	var values := {
		"highestPPS": Big.of(_save.highestPPS).num(),
		"lifetimePPEarned": Big.of(_save.lifetimePPEarned).num(),
		"officeSessionMs": _save.officeSessionMs,
	}
	var changed := false
	for row: Dictionary in _idle_rows:
		if _advance(row, values[row.metric], now):
			changed = true
	return changed

func sync(now: int, golden_in_session: int, flush_with_corny: int) -> bool:
	var owned_before: int = _save.ownedSkins.size()
	var changed := false
	var metrics := _tap_values()
	metrics.merge(Journey.stats(_save.journey))
	var highest := 0
	var levels := 0
	for level: int in _save.generators.values():
		levels += level
		highest = maxi(level, highest)
	metrics.merge({
		"totalGeneratorLevels": levels, "highestGeneratorLevel": highest,
		"ownedSkins": _save.ownedSkins.size(), "unlockedWorlds": _save.unlockedWorlds.size(),
		"achievementsCompleted": _completed(), "goldenInSession": golden_in_session,
		"dailyChallengesCompleted": _save.dailyChallengesCompletedTotal,
		"collectionPercent": percent(), "absenceMs": absence_ms, "flushWithSkin": flush_with_corny,
	})
	if _save.has("era"):
		metrics.unlockedWorlds = _save.era.discovered.size()
		metrics.flushCount = _save.era.total
	for row: Dictionary in _catalog.ACHIEVEMENTS:
		if _advance(row, metrics.get(row.metric, _save.get(row.metric, 0)), now):
			changed = true
	_grant_aliases()
	for skin: Dictionary in _catalog.SKINS:
		if not _save.ownedSkins.has(skin.id) and _eligible(skin.unlock):
			_grant(skin.id)
	_grant_aliases()
	SkinPerks.sync_material(_save)
	# A new skin or badge can change a dependent achievement next tick.
	return changed or owned_before != _save.ownedSkins.size()

func claim(id: String) -> bool:
	if not _achievements.has(id):
		return false
	var state: Dictionary = _save.achievements[id]
	if not state.completed or state.claimed:
		return false
	var row: Dictionary = _achievements[id]
	state.claimed = true
	state.discovered = true
	GtpBalance.add(_save,GtpBalance.quote(_save,row.rewardGtp),"achievement",false)
	if row.has("rewardSkinId"):
		_grant(row.rewardSkinId)
	return true

func _eligible(unlock: Dictionary) -> bool:
	match unlock.type:
		"default": return true
		"achievement": return _save.achievements[unlock.achievementId].completed
		"flush": return _save.flushCount >= unlock.count
		"milestone": return _save.flushCount >= unlock.flushCount
		"daily": return _save.dailyChallengesCompletedTotal >= unlock.count
		"streak": return _save.dailyStreak >= unlock.day or _save.dailyStreakCycle > 1
		"world": return _save.unlockedWorlds.has(unlock.worldId)
		"collection": return percent() >= unlock.percent
		"event": return _save.eventCompletions.get(unlock.eventId, 0) >= unlock.count
	return false

func _grant(id: String) -> void:
	if not _save.ownedSkins.has(id):
		_save.ownedSkins.append(id)

func _grant_aliases() -> void:
	for index: int in _save.ownedSkins.size():
		var material: String = _catalog.MATERIAL_BY_SKIN.get(_save.ownedSkins[index], "")
		if _material_to_skin.has(material):
			_grant(_material_to_skin[material])

func skin_status(id: String) -> String:
	if not _skins.has(id):
		return "locked"
	if _save.equippedSkinId == id or _save.equippedCostumeId == id or _save.equippedAccessoryId == id:
		return "equipped"
	if _save.ownedSkins.has(id):
		return "owned"
	var unlock: Dictionary = _skins[id].unlock
	if unlock.type == "gtp":
		return "purchasable"
	if _eligible(unlock):
		return "owned"
	return "achievement_locked" if unlock.type == "achievement" else "locked"

func buy(id: String) -> bool:
	if not _skins.has(id):
		return false
	# A costume can grant a look before the material itself is purchased.
	if id in _save.ownedSkins and (id not in _catalog.P4_COLLECTION_SKIN_IDS or id in _save.skinMaterialPurchases):
		return false
	var unlock: Dictionary = _skins[id].unlock
	if unlock.type != "gtp" or _save.gtp < unlock.amount:
		return false
	GtpBalance.spend(_save,unlock.amount,"skin")
	_grant(id)
	SkinPerks.purchased(_save, id)
	SkinPerks.sync_material(_save)
	_grant_aliases()
	_save.tutorialFlags.collection = true
	return true

func equip(id: String) -> bool:
	if not _skins.has(id) or not _save.ownedSkins.has(id):
		return false
	if _save.offlineReward != null:
		return false
	if _save.wardrobe[0]:
		_save.wardrobe = WardrobeCatalog.select_item(_save.wardrobe, id)
	if id in _catalog.P4_COLLECTION_SKIN_IDS:
		_save.equippedSkinId = id
		SkinPerks.sync_material(_save)
	elif id in SkinPerks.ACCESSORIES:
		_save.equippedAccessoryId = "" if _save.equippedAccessoryId == id else id
	else:
		_save.equippedCostumeId = "" if _save.equippedCostumeId == id else id
	return true

func enter(id: String) -> bool:
	if not _worlds.has(id) or not _save.unlockedWorlds.has(id):
		return false
	_save.currentWorldId = id
	return true
