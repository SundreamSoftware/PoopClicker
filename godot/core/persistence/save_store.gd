class_name SaveStore
extends RefCounted
## Single-writer local store. Export/import is also the boundary for a future
## cloud transport. No Variant deserialization or executable resources are used.

const MAX_BYTES := 512_000
const FORMAT := "poop-clicker"
var recovered := false
var _path: String
var _revision := 0
var _checkpoint := ""
var _invalid_primary := false
var _before_campaign := ""
var _before_era := ""
var _era_slot := false
var _unreadable := false
var _redeemed: Array = []


func _init(path: String = "user://poop-clicker.json") -> void:
	_path = ProjectSettings.globalize_path(path)


func restore(now_ms: int) -> Dictionary:
	recovered = false
	_checkpoint = _read(_path)
	_invalid_primary = false
	_unreadable = false
	var original := _checkpoint
	var state := _decode(original, now_ms)
	if state.is_empty():
		_invalid_primary = FileAccess.file_exists(_path)
		if _invalid_primary and _checkpoint.is_empty():
			# A truncated zero-byte file can be replaced. Leave oversized or
			# inaccessible files in place instead of silently overwriting.
			var file := FileAccess.open(_path, FileAccess.READ)
			_unreadable = file == null or file.get_length() > 0
		original = _read(_path + ".bak")
		state = _decode(original, now_ms)
		recovered = not state.is_empty()
	_before_campaign = ""
	_era_slot = state.has("era")
	_before_era = original if not state.is_empty() and not _era_slot else ""
	if state.is_empty():
		state = SaveSchema.fresh(now_ms)
	elif not FileAccess.file_exists(_path + ".before-campaign"):
		# The regular backup rotates after every autosave. Preserve one complete
		# verified native pre-campaign snapshot across subsequent launches.
		var envelope: Dictionary = JSON.parse_string(original)
		if envelope.has("payload"):
			var payload: Dictionary = JSON.parse_string(envelope.payload)
			if payload.get("schemaVersion") == 3:
				_before_campaign = original
	_revision = state.saveRevision
	_redeemed = state.redeemedPurchaseHashes.duplicate()
	return state


func write(state: Dictionary, now_ms: int) -> bool:
	return _commit(state, now_ms, true, false)


# JSON decimal parsing can move a binary64 value by one ULP. Keep the readable
# number for older v3 readers and a precise copy for the current decoder.
static func _stored_amount(amount: Dictionary) -> Dictionary:
	var bits := PackedByteArray()
	bits.resize(8)
	bits.encode_double(0, amount.m)
	return {"m": amount.m, "e": amount.e, "m64": bits.hex_encode()}


func export_json(state: Dictionary) -> String:
	# Hash the exact bytes stored, independent of dictionary order, serializer
	# changes or floating point reformatting on another device.
	var data := state.duplicate()
	for key: String in SaveMigration.PP_KEYS:
		if state.get(key) is Dictionary and state[key].has_all(["m","e"]):
			data[key] = _stored_amount(state[key])
	if state.get("offlineReward") is Dictionary and state.offlineReward.get("earned") is Dictionary:
		data.offlineReward = state.offlineReward.duplicate()
		data.offlineReward.earned = _stored_amount(state.offlineReward.earned)
	var payload := JSON.stringify(data, "", true, true)
	var encoded := JSON.stringify({
		"format": FORMAT, "payload": payload, "sha256": payload.sha256_text(),
	})
	return encoded if encoded.to_utf8_buffer().size() <= MAX_BYTES else ""


## Validate a prospective import without rotating backups, granting rewards or
## mutating the live session. Confirmation always revalidates the original bytes.
func preview_import(text: String, now_ms: int) -> Dictionary:
	return _decode(text, now_ms)


func import_json(text: String, now_ms: int, paid_source: Dictionary = {}, local: Dictionary = {}) -> Dictionary:
	var state := _decode(text, now_ms)
	if state.is_empty():
		return {}
	# A file from another installation cannot opt this player into analytics.
	state.settings.analytics = false
	# Loading an older file must not re-enable or replay dismissed cards.
	var previous := local if not local.is_empty() else paid_source
	if not previous.is_empty():
		state.settings.hideOffers = state.settings.hideOffers or previous.settings.hideOffers
		var start: int = previous.journey.starter
		if start>0 and (state.journey.starter==0 or start<state.journey.starter):
			state.journey.starter = start
		for key: String in ["latest","previous","oldest","passSeason","quietUntil"]:
			state.offers[key] = maxi(state.offers[key],previous.offers[key])
		for id: String in ContextOffers.PRODUCTS:
			if id!="plumber_pass": state.offers[id] = state.offers[id] or previous.offers[id]
	# Android restores store ownership through Play, never from user-supplied JSON.
	if not paid_source.is_empty():
		for key: String in ["ownedIapProducts", "paidProductionMultiplier", "paidOfflineCapHours",
				"paidBathroomChargeBonus", "removeAds", "redeemedPurchaseHashes", "purchaseLedger"]:
			state[key] = paid_source[key].duplicate(true) if paid_source[key] is Array or paid_source[key] is Dictionary else paid_source[key]
		Expansion.set_starter_boost(state, now_ms, paid_source.journey.starterBoost)
		for key: String in ["paidPass","first","extras","noAdsUntil"]:
			var v: Variant = paid_source.journey[key]
			state.journey[key] = v.duplicate(true) if v is Dictionary else v
		state.autoBuyUnlocked = state.autoBuyEarned or Expansion.paid_auto(state) > 0
		if not state.autoBuyUnlocked:
			state.autoBuyEnabled = false
		state.ownedSkins.erase("toilet_tycoon")
		if "toilet_tycoon_pack" in state.ownedIapProducts or Expansion.pages(state.journey)==12:
			state.ownedSkins.append("toilet_tycoon")
		elif state.equippedCostumeId == "toilet_tycoon":
			state.equippedSkinId = "classic_poop"
			state.equippedCostumeId = ""
		SkinPerks.restore(state, false)
		WardrobeCatalog.revalidate(state)
	# Do not replay a previously redeemed consumable by importing an old file.
	for digest: String in _redeemed:
		if digest not in state.redeemedPurchaseHashes:
			state.redeemedPurchaseHashes.append(digest)
	# Explicit import can replace progress, but cannot downgrade a v6 slot.
	var promote := (_era_slot or previous.has("era")) and not state.has("era")
	if promote:
		EraRules.enable(state)
	# The immediate post-bootstrap autosave will rotate .bak. Keep a separate
	# pre-import checkpoint until the next confirmed replacement or reset.
	if not _invalid_primary and not _checkpoint.is_empty():
		if not _replace(_path + ".before-import", _checkpoint):
			return {}
	# Preserve lastActiveTimestamp until the caller stages the imported absence.
	# A fresh installation can encounter its first v5 save in the cloud.
	return state if _commit(state, now_ms, false, false, text if promote else "") else {}


func reset(state: Dictionary, now_ms: int) -> Dictionary:
	var fresh := SaveSchema.fresh(now_ms)
	fresh.cloudPlayer = state.cloudPlayer
	fresh.cloudRevision = state.cloudRevision
	fresh.cloudEarned = state.cloudEarned
	fresh.gtp = mini(state.gtp, 0)
	fresh.cloudSpent = state.cloudSpent + maxi(state.gtp, 0)
	fresh.settings = state.settings.duplicate(true)
	fresh.offers = state.offers.duplicate()
	for key: String in ["first","extras","paidPass","starter","created"]:
		fresh.journey[key] = state.journey[key]
	if fresh.settings.musicTrack == 2:
		fresh.settings.musicTrack = 0
	fresh.redeemedPurchaseHashes = state.redeemedPurchaseHashes.duplicate()
	for digest: String in state.purchaseLedger:
		var old: String = state.purchaseLedger[digest]
		fresh.purchaseLedger[digest] = "revoked" if old == "revoked" else old.trim_suffix(":restored") + ":restored"
	if _era_slot or state.has("era"):
		EraRules.enable(fresh)
		if state.has("era"):
			fresh.era.scientific = state.era.scientific
	return fresh if _commit(fresh, now_ms, true, true) else {}


func _commit(state: Dictionary, now_ms: int, touch_active: bool, reset_backup: bool, legacy_import: String = "") -> bool:
	if _unreadable or (_era_slot and not state.has("era")):
		return false
	var candidate := state.duplicate()
	candidate.saveRevision = maxi(_revision, state.saveRevision) + 1
	candidate.lastSaveTimestamp = now_ms
	if touch_active:
		candidate.lastActiveTimestamp = maxi(state.lastActiveTimestamp, now_ms)
	var encoded := export_json(candidate)
	if encoded.is_empty() or _decode(encoded, now_ms).is_empty():
		return false
	# Another process may have written since restore. Avoid overwriting a valid
	# newer save or copying post-load corruption over the recovery point.
	if _read(_path) != _checkpoint:
		return false
	if not reset_backup and not _before_campaign.is_empty():
		if not _replace(_path + ".before-campaign", _before_campaign):
			return false
	# The normal backup rotates on autosave. Preserve the last verified v5 (or
	# older) input once, using the recovered bytes if the primary was damaged.
	var legacy := _before_era if not _before_era.is_empty() else legacy_import
	if not reset_backup and state.has("era") and not legacy.is_empty():
		if not FileAccess.file_exists(_path + ".before-era") and not _replace(_path + ".before-era", legacy):
			return false
	if _invalid_primary:
		var quarantine := _path + ".damaged-" + _checkpoint.sha256_text().left(16)
		if not _replace(quarantine, _checkpoint):
			return false
	elif not _checkpoint.is_empty() and not reset_backup:
		if not _replace(_path + ".bak", _checkpoint):
			return false
	if reset_backup:
		for suffix: String in [".bak", ".before-import", ".before-campaign", ".before-era"]:
			if FileAccess.file_exists(_path + suffix) and DirAccess.remove_absolute(_path + suffix) != OK:
				return false
	if not _replace(_path, encoded):
		return false
	_checkpoint = encoded
	_before_campaign = ""
	_era_slot = state.has("era")
	_before_era = "" if _era_slot else encoded
	_invalid_primary = false
	_revision = candidate.saveRevision
	_redeemed = state.redeemedPurchaseHashes.duplicate()
	state.saveRevision = _revision
	state.lastSaveTimestamp = now_ms
	state.lastActiveTimestamp = candidate.lastActiveTimestamp
	return true


static func _decode(text: String, now_ms: int) -> Dictionary:
	if text.is_empty() or text.to_utf8_buffer().size() > MAX_BYTES:
		return {}
	var json := JSON.new()
	if json.parse(text) != OK or not json.data is Dictionary:
		return {}
	var raw: Dictionary = json.data
	if raw.has("format") or raw.has("sha256") or raw.has("payload"):
		if raw.get("format") != FORMAT or not raw.get("payload") is String:
			return {}
		var payload: String = raw.payload
		if not raw.get("sha256") is String or payload.sha256_text() != raw.sha256:
			return {}
		if json.parse(payload) != OK or not json.data is Dictionary:
			return {}
		raw = json.data
	else:
		# JSON numbers arrive as floats. Match legacy versions numerically.
		var version: Variant = raw.get("schemaVersion", 1)
		if version != 1 and version != 2:
			return {} # Native saves always carry the digest.
	return SaveMigration.decode(raw, now_ms)


static func _read(path: String) -> String:
	if not FileAccess.file_exists(path):
		return ""
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > MAX_BYTES:
		return ""
	return file.get_as_text()


static func _replace(path: String, text: String) -> bool:
	# Keep the temp file and its destination on one filesystem. Never unlink
	# the live slot first. A failed/interrupted write leaves it loadable.
	var staging := path + ".tmp"
	var file := FileAccess.open(staging, FileAccess.WRITE)
	if file == null:
		return false
	var ok := file.store_string(text)
	file.flush()
	ok = ok and file.get_error() == OK
	file.close()
	if ok and _read(staging) == text and DirAccess.rename_absolute(staging, path) == OK:
		return true
	if FileAccess.file_exists(staging):
		DirAccess.remove_absolute(staging)
	return false
