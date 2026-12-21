extends PurchaseService
## Installed only in the isolated store demo checkout.
func available() -> bool:
	return OS.is_debug_build()

func products(_at_ms: int = 0) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not available(): return result
	var state: Dictionary = _save.call()
	for item: Dictionary in _by_sku.values():
		var owned: bool = item.id in state.ownedIapProducts
		if item.id == "plumber_pass":
			owned = state.journey.paidPass > 0 and state.journey.paidPass == state.journey.season
		result.append({"id":item.id, "sku":item.storeId, "title":"TEST · " + str(item.title),
			"description":tr(item.description), "price":"OK" if owned else item.displayPrice, "owned":owned})
	return result

func purchase(id: String, at_ms: int = 0) -> bool:
	if _busy: return false
	for offer: Dictionary in products(at_ms):
		if offer.id != id or offer.owned: continue
		_busy = true
		var token := Crypto.new().generate_random_bytes(32).hex_encode()
		var status := _apply_verified({"digest":token,"sku":offer.sku,"credit":true})
		_busy = false
		if status != "saved": failed.emit(status)
		return status == "saved"
	return false
