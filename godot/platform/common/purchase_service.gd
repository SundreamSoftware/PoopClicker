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
	return _client != null and _connected

func products() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	if not available():
		return list
	var state: Dictionary = _save.call()
	for item: Dictionary in _by_sku.values():
		if not _offers.has(item.id) or int(item.get("unlockFlushCount", 0)) > int(state.flushCount):
			continue
		if item.kind != "consumable" and item.id in state.ownedIapProducts:
			continue
		list.append(_offers[item.id].duplicate())
	return list

func purchase(id: String) -> bool:
	if not _busy:
		for offer: Dictionary in products():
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
			var result := _apply_verified(data)
			if result != "saved":
				failed.emit(result)
				return
			_client.call("request", "settle", JSON.stringify({"digest": data.digest}))
			if data.get("manual", false):
				restored.emit()
		"refunds":
			for record: Dictionary in data.get("revoked", []):
				_revoke(record)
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
	if previous.trim_suffix(":restored") != item.id:
		return "invalid"
	var durable: bool = item.kind != "consumable"
	var owned: bool = item.id in state.ownedIapProducts
	if not durable and not record.credit and not known:
		return "invalid"
	if known and (not durable or owned) and digest in state.purchaseLedger:
		return "saved"
	var before := state.duplicate(true)
	if not known:
		state.redeemedPurchaseHashes.append(digest)
	# A second device restores the durable perks, never the consumable bonus.
	var credited: bool = not known and record.credit and not owned
	state.purchaseLedger[digest] = item.id if credited else str(item.id) + ":restored"
	if not owned:
		_grant(state, item, known or not record.credit)
	if not _write(state, before):
		return "save_error"
	if not known and not owned and not record.get("manual", false):
		fulfilled.emit(item.id)
	return "saved"

func _revoke(record: Dictionary) -> void:
	var state: Dictionary = _save.call()
	var digest := str(record.get("digest", ""))
	if digest not in state.redeemedPurchaseHashes or not _by_sku.has(record.get("sku")):
		return
	var item: Dictionary = _by_sku[record.sku]
	var previous: String = state.purchaseLedger.get(digest, item.id)
	if previous.trim_suffix(":restored") != item.id:
		return
	var before := state.duplicate(true)
	state.purchaseLedger[digest] = "revoked"
	if previous == item.id:
		state.gtp = maxi(0, state.gtp - int(item.grants.get("gtp", 0)))
	var active: Array = state.purchaseLedger.values()
	if item.id not in active and str(item.id) + ":restored" not in active:
		state.ownedIapProducts.erase(item.id)
		if item.id == "convenience_pack":
			state.paidOfflineCapHours = 0
			state.paidBathroomChargeBonus = 0
			state.paidProductionMultiplier = 1.0
			state.autoBuyUnlocked = state.autoBuyEarned
			if not state.autoBuyUnlocked:
				state.autoBuyEnabled = false
		if item.id == "toilet_tycoon_pack":
			state.ownedSkins.erase("toilet_tycoon")
			if state.equippedSkinId == "toilet_tycoon":
				state.equippedSkinId = "classic_poop"
			SkinPerks.restore(state, false)
		if item.grants.get("removeAds", false):
			state.removeAds = not state.ownedIapProducts.is_empty()
	if not _write(state, before):
		failed.emit("save_error")

static func _grant(state: Dictionary, item: Dictionary, known: bool) -> void:
	var grants: Dictionary = item.grants
	state.removeAds = state.removeAds or grants.get("removeAds", false)
	state.autoBuyUnlocked = state.autoBuyUnlocked or grants.get("autoBuy", false)
	state.paidProductionMultiplier = maxf(state.paidProductionMultiplier, grants.get("productionMultiplier", 1))
	state.paidOfflineCapHours = maxi(state.paidOfflineCapHours, grants.get("offlineCapHours", 0))
	state.paidBathroomChargeBonus = maxi(state.paidBathroomChargeBonus, grants.get("bathroomChargeBonus", 0))
	if not known:
		state.gtp += int(grants.get("gtp", 0))
	for id: String in grants.get("skinIds", []):
		if id not in state.ownedSkins:
			state.ownedSkins.append(id)
	if item.kind != "consumable":
		state.ownedIapProducts.append(item.id)
