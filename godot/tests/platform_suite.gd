class_name PlatformSuite
extends RefCounted

const NOW := 1767225600000

# Deliberately only test doubles. No SDK or free test purchase is included in
# the production service. IDs and prices are taken from the actual catalog.
class TestBridge:
	extends RefCounted
	var displayed := 0
	var settled := 0
	var last := ""
	func request(op: String, payload: String) -> void:
		last = op
		if op == "show":
			displayed = int(JSON.parse_string(payload).id)
		if op == "settle":
			settled += 1

class TestCloud:
	extends RefCounted
	var content: PackedByteArray
	func isCloudEnabledForAccount() -> bool:
		return true
	func isCloudEnabledForApp() -> bool:
		return true
	func getFileSize(_slot: String) -> int:
		return content.size()
	func fileWrite(_slot: String, data: PackedByteArray) -> bool:
		content = data
		return true
	func fileRead(_slot: String, count: int) -> Dictionary:
		return {"buffer": content.slice(0, count)}

var failures: Array[String] = []
var state := SaveSchema.fresh(NOW)
var catalog := GameCatalog.load_data()
var writable := true
var delivered := 0
var received := ""

static func run() -> Array[String]:
	var suite := PlatformSuite.new()
	suite._billing()
	suite._ads()
	suite._reminders()
	suite._cloud()
	suite._desktop()
	return suite.failures

func _check(condition: bool, label: String) -> void:
	if not condition:
		failures.append(label)

func _get_save() -> Dictionary:
	return state

func _persist() -> bool:
	return writable

func _authorize() -> bool:
	delivered += 1
	return true

func _verified(id: String, credit := true) -> Dictionary:
	return {"digest": ("fixture-" + id).sha256_text(), "sku": PurchaseService.PACKAGE + "." + id, "credit": credit}

func _billing() -> void:
	var service := PurchaseService.new()
	service.setup(_get_save, _persist, catalog.IAP_PRODUCTS, null)
	_check(not service.restore() and not service.purchase("remove_ads"), "missing Play plugin")
	var bridge := TestBridge.new()
	service.setup(_get_save, _persist, catalog.IAP_PRODUCTS, bridge)
	service.start()
	service.handle("catalog", {"products": [{"sku": PurchaseService.PACKAGE + ".gtp_small",
		"price": "4,99 zł", "title": "GTP", "description": "50"}]})
	_check(service.products().size() == 1 and service.products()[0].price == "4,99 zł", "live price only")
	_check(service.purchase("gtp_small") and not service.purchase("gtp_small"), "one concurrent flow")
	service.handle("failure", {"reason": "pending"})
	service.handle("verified", _verified("unknown"))
	service.handle("verified", _verified("gtp_small", false))
	_check(state.gtp == 0 and bridge.settled == 0, "pending or invalid must never grant")
	writable = false
	service.handle("verified", _verified("gtp_small"))
	_check(bridge.last == "delivery_failed" and service.products()[0].gtp_total == 100, "retry with bonus after failed save")
	_check(state.gtp == 0 and state.purchaseLedger.is_empty() and bridge.settled == 0, "write before settlement")
	writable = true
	var amounts := {"gtp_small": 50, "gtp_medium": 180, "gtp_large": 350, "gtp_huge": 800, "gtp_mega": 2000}
	for id: String in amounts:
		var before := int(state.gtp)
		service.handle("verified", _verified(id))
		service.handle("verified", _verified(id))
		_check(state.gtp == before + 2*amounts[id], "one grant " + id)
	_check(service.products()[0].gtp_total == 50, "repeat price grants base amount")
	_check(bridge.settled == 10 and state.ownedIapProducts.is_empty(), "settlement retry")
	_check(not str(state).contains("fixture-"), "no plaintext tokens")
	service.handle("verified", _verified("remove_ads"))
	var gtp := int(state.gtp)
	service.handle("verified", _verified("toilet_tycoon_pack"))
	service.handle("verified", _verified("toilet_tycoon_pack"))
	_check(state.gtp == gtp + 250 and "toilet_tycoon" in state.ownedSkins, "idempotent bundle")
	service.handle("verified", _verified("convenience_pack"))
	_check(state.paidProductionMultiplier == 1 and state.autoBuyUnlocked, "new convenience has no production bonus")
	_check(state.paidOfflineCapHours == 4 and state.paidBathroomChargeBonus == 1, "convenience capacity")
	var refunds := {"revoked": [_verified("toilet_tycoon_pack"), _verified("gtp_small")]}
	writable = false
	service.handle("refunds", refunds)
	_check(state.gtp == gtp + 250, "refund write rollback")
	writable = true
	service.handle("refunds", refunds)
	service.handle("refunds", refunds)
	service.handle("verified", _verified("gtp_small"))
	_check(state.gtp == gtp - 100 and "toilet_tycoon" not in state.ownedSkins, "revoke once")
	state.autoBuyEarned = true
	service.handle("refunds", {"revoked": [_verified("convenience_pack")]})
	_check(state.autoBuyUnlocked and state.removeAds and state.paidOfflineCapHours == 0, "keep independent grant")
	service.handle("refunds", {"revoked": [_verified("remove_ads")]})
	_check(not state.removeAds, "last removal refunded")
	state = SaveSchema.fresh(NOW)
	service.handle("verified", _verified("toilet_tycoon_pack", false))
	_check(state.gtp == 0 and state.removeAds, "cross-device restore excludes bonus")

	state.gtp = 80
	service.handle("refunds", {"revoked": [_verified("toilet_tycoon_pack")]})
	_check(state.gtp == 80 and not state.removeAds, "restore-only device keeps earned currency")

func _ads() -> void:
	var ad := AdvertisementService.new()
	state = SaveSchema.fresh(NOW)
	ad.setup(preload("res://platform/policy.tres"))
	ad.session_start = 0
	_check(not ad.eligible(state,false,1200000),"locked before fourth flush")
	state.flushCount=4
	state.totalPlayTimeMs=1200000
	_check(not ad.eligible(state, false, 1199999) and ad.eligible(state, false, 1200000), "20min session minimum")
	ad.last_reward_ms = 1200000
	_check(not ad.eligible(state, false, 1319999) and ad.eligible(state, false, 1320000), "120s after reward")
	ad.last_interstitial_ms = 1320000
	_check(not ad.eligible(state, false, 1919999) and ad.eligible(state, false, 1920000), "600s gap")
	state.removeAds = true
	_check(not ad.eligible(state, false, 1920000), "ad removal")
	state.removeAds = false
	state.activeEvent = {"defId": "golden_poop"}
	_check(not ad.eligible(state, false, 1920000), "event suppresses interstitial")
	state.activeEvent = null
	_check(not ad.eligible(state, true, 1920000), "frenzy suppresses interstitial")
	ad.session_count = 2
	_check(not ad.eligible(state, false, 1920000), "two per session")
	var slot := AdSlot.new()
	var sdk := TestBridge.new()
	slot.bind(sdk, "unit", true)
	_check(not slot.show(_authorize) and not slot.ready(), "no consent")
	slot.allow(true)
	slot._on_loaded(1)
	_check(slot.show(_authorize) and sdk.displayed == 1, "show only after load")
	slot._on_closed(1)
	slot._on_earned(1, {})
	_check(delivered == 0 and not slot.showing(), "dismissal is not authorization")
	slot._on_loaded(2)
	slot.show(_authorize)
	slot._on_earned(1, {})
	slot._on_earned(2, {})
	slot._on_earned(2, {})
	slot._on_closed(2)
	_check(delivered == 1, "matching earned callback only once")
	slot._on_failure(3, {})
	_check(not slot.ready(), "failed load unavailable")

func _reminders() -> void:
	state = SaveSchema.fresh(NOW)
	var service := ReminderService.new()
	service.setup(catalog.ECONOMY)
	_check(not service.should_prompt(state), "no notification prompt on first launch")
	state.sessionsCount = 3
	state.bathroomBreakClaimsTotal = 1
	_check(service.should_prompt(state), "deferred reminder prompt")
	state.highestPPS.m = 1
	state.dailyChallenges = [{"completed": false}]
	var plan := service.planned(state, NOW)
	_check(plan.size() == 4 and plan[1001] == NOW + 14400000 and plan[1003] == NOW + 28800000, "reminder times")
	_check(plan[1002] == NOW + 79200000 and plan[1004] == plan[1002], "22:00 UTC")
	state.settings.notifications = false
	_check(service.planned(state, NOW).is_empty(), "opt out")

func _cloud() -> void:
	state = SaveSchema.fresh(NOW)
	var auth := AuthenticationService.new()
	var service := CloudSaveService.new()
	var settings := PlatformPolicy.new()
	settings.steam_cloud = true
	auth.steam = TestCloud.new()
	service.setup(auth, settings)
	service.downloaded.connect(func(text: String) -> void: received = text)
	_check(not service.upload("invalid") and not service.download(), "signed out")
	auth.signed_in = true
	var path := "user://platform-%d-%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	var store := SaveStore.new(path)
	_check(not state.settings.analytics, "explicit analytics opt-in")
	state.settings.analytics = true
	var encoded := store.export_json(state)
	_check(service.upload(encoded) and service.download() and encoded == received, "manual envelope roundtrip")
	var imported := store.import_json(received, NOW)
	_check(not imported.is_empty() and not imported.settings.analytics, "consent is never imported")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	_check(not service.upload("") and not service.upload("z".repeat(512001)), "cloud size guard")

func _desktop() -> void:
	state = SaveSchema.fresh(NOW)
	var platform := PlatformService.new()
	platform.setup(_get_save, _persist, catalog)
	var economy := Economy.new(state, catalog)
	var progress := Progression.new(state, catalog, economy)
	_check(platform.premium() and not platform.billing_available() and not platform.has_privacy(), "desktop policy")
	_check(not platform.auth.sign_in_available() and not platform.cloud.available(), "offline operation")
	_check(not platform.request_reward("invalid", _authorize), "invalid placement")
	_check(platform.request_reward("daily_reroll", _authorize) and delivered == 2, "premium authorization")
	state.generators.plunger_intern = 1
	var before: Big = economy.production(NOW).pps
	_check(platform.apply_boost("income_boost", NOW, economy, progress), "income boost")
	_check(economy.production(NOW).pps.cmp(before.mul(2)) == 0, "income doubles")
	_check(platform.cooldown("income_boost", NOW) == 1800000, "30 min gate")
	_check(not platform.can_apply("income_boost", NOW + 1799999) and platform.can_apply("income_boost", NOW + 1800000), "boost boundary")
	_check(state.journey.boostUntil == NOW + 900000, "15 min boost duration")
	_check(platform.apply_boost("instant_pps", NOW, economy, progress), "instant PPS grant")
	_check(is_equal_approx(Big.of(state.currentPP).num(),before.mul(120).num()), "60s boosted income")
	_check(platform.apply_boost("event_retry", NOW, economy, progress) and state.nextRandomEventAt == NOW + 60000, "event floor")
	_check(platform.apply_boost("golden_spawn", NOW, economy, progress) and state.activeEvent.defId == "golden_rain", "golden spawn")
	_check(not platform.can_apply("event_retry", NOW + 1800000), "active event blocks force")
	var batches: Array[int] = []
	platform.analytics.recorded.connect(func(event: String, data: Dictionary) -> void:
		if event == "taps_aggregated": batches.append(data.count)
	)
	for i: int in 101:
		platform.track("tap")
	_check(batches == [50, 100], "aggregate taps")
	platform.on_leave()
	platform._earned("daily_reroll", _authorize)
	_check(delivered == 2, "reward waits for resume")
	platform.on_resume()
	platform.on_resume()
	_check(delivered == 3, "deferred reward consumed once")
	platform.free()
