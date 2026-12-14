class_name PurchaseService
extends RefCounted
## Mutate the existing shared save in place and require a durable write before
## acknowledging a purchase. Unconsumed deliveries can be retried after a crash.

signal changed
signal fulfilled(product_id: String)
signal restored
signal failed(reason: String)

const PACKAGE := "pl.sundreamsoftware.poopclicker"
const PURCHASED := 1
const PENDING := 2

var _save: Callable
var _persist: Callable
var _by_sku: Dictionary[String, Dictionary] = {}
var _offers: Dictionary[String, Dictionary] = {}
var _client: Object
var _busy := false
var _restoring := false
var _query_in_flight := false

func setup(get_save: Callable, persist: Callable, catalog: Array, plugin: Object) -> void:
	_save = get_save
	_persist = persist
	for item: Dictionary in catalog:
		_by_sku[item.storeId] = item
	if not plugin:
		return
	var callbacks := {
		"connected": _connected, "disconnected": _disconnected, "connect_error": _connection_error,
		"query_product_details_response": _details, "on_purchase_updated": _purchases,
		"query_purchases_response": _restored, "consume_purchase_response": _settled,
		"acknowledge_purchase_response": _settled,
	}
	for key: String in callbacks:
		if not plugin.has_signal(key):
			return
	_client = plugin
	for key: String in callbacks:
		_client.connect(key, callbacks[key], CONNECT_DEFERRED)
	_client.call("initPlugin")
	_client.call("startConnection")

func shutdown() -> void:
	if _client:
		_client.call("endConnection")

func available() -> bool:
	return _client != null and _client.call("isReady")

func _connected() -> void:
	_client.call("queryProductDetails", PackedStringArray(_by_sku.keys()), "inapp")
	resume()

func _connection_error(_code: int, _message: String) -> void:
	_disconnected()
	failed.emit("unavailable")

func _disconnected() -> void:
	_busy = false
	_restoring = false
	_query_in_flight = false
	_offers.clear()
	changed.emit()

func _details(response: Dictionary) -> void:
	_offers.clear()
	if response.get("response_code", -1) != 0:
		failed.emit("unavailable")
		return
	for entry: Dictionary in response.get("product_details", []):
		var sku := str(entry.get("product_id", ""))
		if not _by_sku.has(sku) or not entry.get("one_time_purchase_offer_details_list"):
			continue
		var offer: Dictionary = entry.one_time_purchase_offer_details_list[0]
		if not offer.get("formatted_price"):
			continue
		var id := str(_by_sku[sku].id)
		_offers[id] = {
			"id": id, "sku": sku, "title": entry.title, "description": entry.description,
			"price": offer.formatted_price, "option": offer.get("purchase_option_id") if offer.get("purchase_option_id") else "",
			"offer": offer.get("offer_id") if offer.get("offer_id") else "",
		}
	changed.emit()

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
	if _busy or _restoring:
		return false
	for offer: Dictionary in products():
		if offer.id == id:
			var response: Dictionary = _client.call("purchase", offer.sku, offer.option, offer.offer, false)
			_busy = response.get("response_code", -1) == 0
			return _busy
	return false

func restore() -> bool:
	if not available() or _busy or _query_in_flight:
		return false
	_restoring = true
	_query_in_flight = true
	_client.call("queryPurchases", "inapp", false)
	return true

func resume() -> void:
	if not _client or _query_in_flight:
		return
	if available():
		# A resumed pending purchase might have completed while the app was away.
		_query_in_flight = true
		_client.call("queryPurchases", "inapp", false)
	elif _client.call("getConnectionState") == 0:
		_client.call("startConnection")

func _restored(response: Dictionary) -> void:
	var manual := _restoring
	_restoring = false
	_query_in_flight = false
	if _process(response, manual) and manual:
		restored.emit()
	changed.emit()

func _purchases(response: Dictionary) -> void:
	_busy = false
	_process(response, false)

func _process(response: Dictionary, restore_only: bool) -> bool:
	if response.get("response_code", -1) != 0:
		failed.emit("cancelled" if response.get("response_code") == 1 else "unavailable")
		return false
	var success := true
	for receipt: Dictionary in response.get("purchases", []):
		var action := deliver(receipt, restore_only)
		match action:
			"consume":
				_client.call("consumePurchase", receipt.purchase_token)
			"acknowledge":
				_client.call("acknowledgePurchase", receipt.purchase_token)
			"save_error", "pending":
				failed.emit(action)
				success = false
	return success

func _settled(response: Dictionary) -> void:
	if response.get("response_code", -1) != 0:
		failed.emit("unavailable")

func deliver(receipt: Dictionary, restore_only: bool) -> String:
	# A native callback alone is not server-side receipt verification.
	if receipt.get("package_name") != PACKAGE or receipt.get("is_suspended", false):
		return "invalid"
	if receipt.get("purchase_state") == PENDING:
		return "pending"
	if receipt.get("purchase_state") != PURCHASED or not receipt.get("purchase_token") is String:
		return "invalid"
	var token: String = receipt.purchase_token
	var skus: Variant = receipt.get("product_ids")
	if not (skus is Array or skus is PackedStringArray) or skus.size() != 1 or token.is_empty():
		return "invalid"
	if not _by_sku.has(skus[0]):
		return "invalid"
	var item: Dictionary = _by_sku[skus[0]]
	var consumable: bool = item.kind == "consumable"
	var quantity := int(receipt.get("quantity", 1))
	if quantity != 1 or (consumable and restore_only):
		return "invalid"
	var state: Dictionary = _save.call()
	var digest := token.sha256_text()
	var known: bool = digest in state.redeemedPurchaseHashes
	var owned: bool = item.id in state.ownedIapProducts
	if not known or (not consumable and not owned):
		var before := state.duplicate(true)
		if not owned or consumable:
			_grant(state, item, known)
		if not known:
			state.redeemedPurchaseHashes.append(digest)
		if not _persist.call():
			state.clear()
			state.merge(before)
			return "save_error"
		changed.emit()
		if not restore_only and not known and not owned:
			fulfilled.emit(item.id)
	if consumable:
		return "consume"
	return "owned" if receipt.get("is_acknowledged", false) else "acknowledge"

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
