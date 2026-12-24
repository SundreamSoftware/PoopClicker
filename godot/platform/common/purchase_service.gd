class_name PurchaseService
extends RefCounted
## Only verified server deliveries reach the save writer. Play tokens stay in Java.

signal changed
signal fulfilled(product_id: String)
signal restored
signal failed(reason: String)

const PACKAGE := "pl.sundreamsoftware.poopclicker"
var _save: Callable
var _persist: Callable
var _by_sku: Dictionary[String, Dictionary] = {}
var _offers: Dictionary[String, Dictionary] = {}
var _client: Object
var _connected := false
var _busy := false
var cloud: CloudSaveService

func setup(get_save: Callable, persist: Callable, catalog: Array, plugin: Object) -> void:
	_save = get_save
	_persist = persist
	_client = plugin
	for item: Dictionary in catalog:
		_by_sku[item.storeId] = item

func start() -> void:
	if _client:
		_client.call("request", "start", JSON.stringify({"skus": _by_sku.keys()}))
		reconcile()

func available() -> bool:
	return _client != null and _connected and (not cloud or cloud.ready)

static func _bonus(base: int) -> int:
	return ceili(base * 15 / 100.0)

func products(at_ms: int = 0) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	if not available():
		return list
	var state: Dictionary = _save.call()
	var j: Dictionary = state.journey
	var now := maxi(at_ms,maxi(state.lastActiveTimestamp,j.lastTime))
	for item: Dictionary in _by_sku.values():
		if item.id=="convenience_pack": continue # Legacy restoration only.
		if item.id=="starter_pack" and (j.starter==0 or now>=ContextOffers.starter_end(state)): continue
		if item.id=="auto_buy_1" and Expansion.auto_level(state)>0: continue
		if item.id=="auto_buy_2" and Expansion.auto_level(state)!=1: continue
		if item.id=="plumber_pass" and (not j.season or j.paidPass==j.season or now>=ContextOffers.season_end(j.season)): continue
		if item.id=="plumber_premium" and Expansion.premium(state): continue
		if item.id=="remove_ads" and state.removeAds: continue
		if not _offers.has(item.id) or int(item.get("unlockFlushCount", 0)) > maxi(state.flushCount,j.bestFlush):
			continue
		if item.kind != "consumable" and item.id in state.ownedIapProducts:
			continue
		var offer: Dictionary = _offers[item.id].duplicate()
		if item.id.begins_with("gtp_"):
			var base := int(item.grants.gtp)
			offer.gtp_base = base
			offer.gtp_total = base if j.first.has(item.id) else base + _bonus(base)
		list.append(offer)
	return list

func purchase(id: String, at_ms: int = 0) -> bool:
	if not _busy:
		for offer: Dictionary in products(at_ms):
			if offer.id == id:
				_busy = true
				_client.call("request", "buy", JSON.stringify({"sku": offer.sku}))
				return true
	return false

func restore() -> bool:
	if not available() or _busy:
		return false
	_busy = true
	_client.call("request", "restore", "{}")
	reconcile()
	return true

func resume() -> void:
	if _client:
		_client.call("request", "resume", "{}")
		reconcile()

func reconcile() -> void:
	if _client:
		var state: Dictionary = _save.call()
		if not state.redeemedPurchaseHashes.is_empty():
			_client.call("request", "sync", JSON.stringify({"hashes": state.redeemedPurchaseHashes}))

func handle(event: String, data: Dictionary) -> void:
	match event:
		"catalog":
			_connected = true
			_offers.clear()
			for row: Dictionary in data.get("products", []):
				if _by_sku.has(row.get("sku")) and row.get("price") and row.has_all(["title", "description"]):
					var id := str(_by_sku[row.sku].id)
					row.id = id
					_offers[id] = row
			changed.emit()
		"verified":
			_busy = false
			if cloud and not cloud.ready:
				_client.call("request", "delivery_failed", JSON.stringify({"digest": data.digest}))
				return
			var result := _apply_verified(data)
			if result != "saved":
				if _client and data.has("digest"):
					_client.call("request", "delivery_failed", JSON.stringify({"digest": data.digest}))
				failed.emit(result)
				return
			if cloud:
				cloud.queue_settle(data.digest)
			else:
				_client.call("request", "settle", JSON.stringify({"digest": data.digest}))
			if data.get("manual", false):
				restored.emit()
		"refunds":
			for record: Dictionary in data.get("revoked", []):
				_revoke(record)
		"delivery_duplicate":
			_busy = false
		"restored":
			_busy = false
			restored.emit()
		"offline", "failure":
			_busy = false
			if event == "offline":
				_connected = false
				_offers.clear()
			failed.emit(data.get("reason", "unavailable"))
			changed.emit()

func _write(state: Dictionary, before: Dictionary) -> bool:
	if not _persist.call():
		state.clear()
		state.merge(before)
		return false
	changed.emit()
	return true

func _apply_verified(record: Dictionary) -> String:
	var digest := str(record.get("digest", ""))
	if not _by_sku.has(record.get("sku")) or not record.get("credit") is bool:
		return "invalid"
	if digest.length() != 64 or not digest.is_valid_hex_number(false) or digest.left(1) in ["+", "-"]:
		return "invalid"
	var item: Dictionary = _by_sku[record.sku]
	var state: Dictionary = _save.call()
	var known: bool = digest in state.redeemedPurchaseHashes
	var previous: String = state.purchaseLedger.get(digest, item.id)
	if previous.trim_suffix(":restored").trim_suffix("_v2") != item.id:
		return "invalid"
	var durable: bool = item.kind != "consumable"
	var owned: bool = item.id in state.ownedIapProducts
	if not durable and not record.credit and not known:
		return "invalid"
	if known and (not durable or owned) and digest in state.purchaseLedger:
		return "saved"
	var version: int = record.get("packVersion", 1)
	if item.has("legacyGtp") and version not in [1,2]:
		return "invalid"
	var current_pack := item.has("legacyGtp") and version == 2
	var before := state.duplicate(true)
	if not known:
		state.redeemedPurchaseHashes.append(digest)
	# A second device restores the durable perks, never the consumable bonus.
	var credited: bool = not known and record.credit and not owned
	var ledger_id := str(item.id) + ("_v2" if current_pack else "")
	state.purchaseLedger[digest] = ledger_id if credited else ledger_id + ":restored"
	if not owned:
		_grant(state, item, known or not record.credit, digest, current_pack)
	if not _write(state, before):
		return "save_error"
	if credited and not record.get("manual", false):
		fulfilled.emit(item.id)
	return "saved"

func _revoke(record: Dictionary) -> void:
	var state: Dictionary = _save.call()
	var digest := str(record.get("digest", ""))
	if digest not in state.redeemedPurchaseHashes or not _by_sku.has(record.get("sku")):
		return
	var item: Dictionary = _by_sku[record.sku]
	var previous: String = state.purchaseLedger.get(digest, item.id)
	if previous.trim_suffix(":restored").trim_suffix("_v2") != item.id:
		return
	var before := state.duplicate(true)
	state.purchaseLedger[digest] = "revoked"
	if not previous.ends_with(":restored"):
		var amount := int(item.grants.get("gtp",0))
		if item.has("legacyGtp") and not previous.ends_with("_v2"):
			amount = int(item.legacyGtp)
		if item.id.begins_with("gtp_"):
			amount += int(state.journey.extras.get(digest,0))
		GtpBalance.spend(state,amount,"refund")
		if item.id=="plumber_pass" and state.journey.paidPass == state.journey.extras.get(digest,0):
			state.journey.paidPass = 0
		state.journey.extras.erase(digest)
	var active: Array = state.purchaseLedger.values()
	if item.id not in active and str(item.id) + ":restored" not in active:
		state.ownedIapProducts.erase(item.id)
		if item.id=="starter_pack":
			state.journey.noAdsUntil = 0
			Expansion.set_starter_boost(state, maxi(state.lastActiveTimestamp, state.journey.lastTime), 0)
			if state.journey.bestFlush<10: state.ownedSkins.erase("king_poop")
		if item.id=="toilet_tycoon_pack" and state.journey.cards.size()<36:
			state.ownedSkins.erase("toilet_tycoon")
		if state.equippedSkinId not in state.ownedSkins:
			state.equippedSkinId = "classic_poop"
		if state.equippedCostumeId not in state.ownedSkins:
			state.equippedCostumeId = ""
		SkinPerks.restore(state,false)
		WardrobeCatalog.revalidate(state)
		_rebuild(state)
	if not _write(state, before):
		failed.emit("save_error")


static func _rebuild(state: Dictionary) -> void:
	var premium := Expansion.premium(state)
	var legacy: bool = "convenience_pack" in state.ownedIapProducts
	state.removeAds = premium or legacy or "remove_ads" in state.ownedIapProducts or "toilet_tycoon_pack" in state.ownedIapProducts
	state.paidOfflineCapHours = 4 if legacy or premium else 0
	state.paidProductionMultiplier = 1.25 if premium else 1.0
	state.paidBathroomChargeBonus = int(legacy)
	state.autoBuyUnlocked = state.autoBuyEarned or Expansion.auto_level(state)>0
	if not state.autoBuyUnlocked: state.autoBuyEnabled = false


static func _grant(state: Dictionary, item: Dictionary, known: bool, digest: String="", current_pack := false) -> void:
	var grants: Dictionary = item.grants
	var j: Dictionary = state.journey
	var now := maxi(state.lastActiveTimestamp,j.lastTime)
	if not known:
		var amount := int(grants.get("gtp",0))
		if item.has("legacyGtp") and not current_pack:
			amount = int(item.legacyGtp)
		if item.id.begins_with("gtp_") and not j.first.has(item.id):
			j.first[item.id] = true
			j.extras[digest] = _bonus(amount) if current_pack else amount
			amount += int(j.extras[digest])
		if amount: GtpBalance.add(state,amount,"iap",false)
		for slot: String in grants.get("shopItems", []):
			Journey.grant_item(state, slot)
		if item.id == "cosmic_lord":
			for counts: Dictionary in [state.inventoryChests, state.inventoryKeys]:
				counts.golden = mini(ChestInventory.MAX_COUNTER, counts.golden + 2)
		if item.id == "starter_pack":
			j.noAdsUntil = now + Expansion.DAY
			Expansion.set_starter_boost(state, now, now + 7_200_000)
		if item.id == "plumber_pass":
			j.paidPass = floori(now/(Expansion.DAY*Expansion.RULES.data.seasonDays))+1
			j.extras[digest] = j.paidPass
	for id: String in grants.get("skinIds", []):
		if id not in state.ownedSkins:
			state.ownedSkins.append(id)
	if item.kind != "consumable":
		state.ownedIapProducts.append(item.id)
		_rebuild(state)
