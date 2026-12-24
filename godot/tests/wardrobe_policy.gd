extends SceneTree
## Run in the editor and with an exported release template. Tests must never
## set a runtime flag to emulate the build type.
const NOW := 1_797_249_600_000
const LOOK := ["s53", "c44", "a01", "a12", "a23", "a34"]
const CLASSIC := ["wood", "pirate_poop", "", "", "", "coffee_poop"]
const RARITY := ["common", "rare", "epic", "legendary", "mythic"]
const EXPECTED := [[25,14,9,6,3], [22,11,6,3,2], [20,11,7,4,2]]
const LEGACY := [[3,4,4,3,1], [2,9,16,6,7], [1,0,0,0,3]]
var failures := 0
var checks := 0


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL wardrobe policy ", label)


func _catalog() -> void:
	var totals := [[0,0,0,0,0], [0,0,0,0,0], [0,0,0,0,0]]
	var legacy := totals.duplicate(true)
	var slots := [0,0,0,0,0,0]
	var state := SaveSchema.fresh(NOW)
	for id: String in WardrobeCatalog.items():
		var entry: Dictionary = WardrobeCatalog.items()[id]
		var rarity := RARITY.find(entry.rarity)
		_check(rarity >= 0 and entry.id == id, "catalog " + id)
		var counts := legacy if entry.get("legacy", false) else totals
		counts[mini(int(entry.slot), 2)][rarity] += 1
		slots[entry.slot] += 1
		var candidate := WardrobeCatalog.select_item(WardrobeCatalog.EMPTY, id)
		_check(candidate[entry.slot] == id and WardrobeCatalog.valid(candidate), "preview " + id)
		var allowed := OS.is_debug_build() or id == "classic_poop"
		var previous: Array = state.wardrobe.duplicate()
		_check(WardrobeCatalog.equip(state, ",".join(candidate)) == allowed, "access " + id)
		_check(state.wardrobe == (candidate if allowed else previous), "state " + id)
	_check(totals == EXPECTED and legacy == LEGACY, "rarity distribution by collection")
	_check(slots == [72,84,11,11,13,13], "combined slot counts")
	_check(state.ownedSkins == ["classic_poop"], "preview grants nothing")


func _mixed(game: GameSession, store: SaveStore, original: Dictionary) -> void:
	_check(WardrobeCatalog.collection_look(original) == CLASSIC, "start from equipped collection")
	var mixed := WardrobeCatalog.select_item(CLASSIC, "s53")
	mixed = WardrobeCatalog.select_item(mixed, "a01")
	mixed = WardrobeCatalog.select_item(mixed, "a12")
	mixed = WardrobeCatalog.select_item(mixed, "developer_poop")
	_check(mixed == ["s53","pirate_poop","a01","a12","developer_poop","coffee_poop"], "both old accessory slots")
	var other := WardrobeCatalog.select_item(mixed, "wood")
	other = WardrobeCatalog.select_item(other, "c44")
	other = WardrobeCatalog.select_item(other, "a23")
	other = WardrobeCatalog.select_item(other, "time_traveller_poop")
	_check(other == ["wood","c44","a01","a12","a23","time_traveller_poop"], "replace one layer at a time")
	_check(WardrobeCatalog.select_item(other, "a23") == ["wood","c44","a01","a12","","time_traveller_poop"], "remove pin only")
	_check(game.act("wardrobe", ",".join(CLASSIC)), "owned collection in both builds")
	_check(store.restore(NOW).wardrobe == CLASSIC, "owned collection saved")
	var locked := WardrobeCatalog.select_item(CLASSIC, "404_poop")
	for candidate: Array in [mixed, other, locked]:
		var allowed := OS.is_debug_build()
		_check(game.act("wardrobe", ",".join(candidate)) == allowed, "mixed or locked access")
		_check(game.save.wardrobe == (candidate if allowed else CLASSIC), "denial preserves active look")
		_check(store.restore(NOW).wardrobe == game.save.wardrobe, "look persists")
		var incoming := original.duplicate(true)
		incoming.wardrobe = candidate
		var restored := store.preview_import(store.export_json(incoming), NOW)
		_check(restored.wardrobe == (candidate if allowed else WardrobeCatalog.EMPTY), "restore policy")
		_check(WardrobeCatalog.collection_look(restored) == CLASSIC, "underlying collection retained")
	var forged := original.duplicate(true)
	forged.ownedSkins.append("c44")
	_check(WardrobeCatalog.can_equip(["wood","c44","","","",""], forged) == OS.is_debug_build(),
		"claiming modern IDs in legacy ownership does not grant them")
	_check(game.act("wardrobe", "") and store.restore(NOW).wardrobe == WardrobeCatalog.EMPTY, "clear mixed look")
	_check(WardrobeCatalog.collection_look(game.save) == CLASSIC, "restore underlying look")
	_check(game.save.ownedSkins == original.ownedSkins and game.save.gtp == original.gtp, "no grants or purchases")


func _entitlements(store: SaveStore) -> void:
	var owner := SaveSchema.fresh(NOW)
	owner.ownedSkins.append_array(["developer_poop", "coffee_poop", "toilet_tycoon"])
	owner.equippedCostumeId = "toilet_tycoon"
	owner.equippedAccessoryId = "developer_poop"
	var look := WardrobeCatalog.collection_look(owner)
	_check(look == ["classic_poop","toilet_tycoon","","","developer_poop",""], "legacy pin slot")
	look = WardrobeCatalog.select_item(look, "coffee_poop")
	_check(WardrobeCatalog.equip(owner, ",".join(look)), "two owned accessories")
	_check(store.preview_import(store.export_json(owner), NOW).wardrobe == look, "restore both accessories")
	var imported := store.import_json(store.export_json(owner), NOW, SaveSchema.fresh(NOW))
	var expected := look if OS.is_debug_build() else WardrobeCatalog.EMPTY
	_check(imported.wardrobe == expected and "toilet_tycoon" not in imported.ownedSkins,
		"recheck cosmetic access after excluding imported purchases")
	var service := PurchaseService.new()
	service.setup(func() -> Dictionary: return owner, func() -> bool: return true, GameCatalog.load_data().IAP_PRODUCTS, null)
	var digest := "wardrobe-test".sha256_text()
	owner.redeemedPurchaseHashes.append(digest)
	owner.purchaseLedger[digest] = "toilet_tycoon_pack:restored"
	owner.ownedIapProducts.append("toilet_tycoon_pack")
	var record := {"digest": digest, "sku": PurchaseService.PACKAGE + ".toilet_tycoon_pack"}
	service.handle("refunds", {"revoked": [record]})
	_check(owner.wardrobe == expected and owner.equippedCostumeId == "" and "toilet_tycoon" not in owner.ownedSkins,
		"recheck override and collection after refund")
	_check(owner.equippedAccessoryId == "developer_poop", "unrelated item kept")


func _session() -> void:
	var path := "user://wardrobe-policy-%d-%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	var store := SaveStore.new(path)
	var game := GameSession.new()
	game.start(store, PlatformService.new(), NOW)
	game.save.gtp = 1000
	for id: String in WardrobeCatalog.DATA.data.items:
		if WardrobeCatalog.chest_only(id):
			_check(not game.act("buy_skin", id) and game.save.gtp == 1000
				and not WardrobeCatalog.owned(game.save, id), "no GTP route " + id)
	game.save.gtp = 200
	for id: String in ["wood", "coffee_poop", "pirate_poop"]:
		_check(game.act("buy_skin", id) and game.act("equip", id), "legacy " + id)
	var original := game.save.duplicate(true)
	var old := original.duplicate(true)
	old.erase("wardrobePurchases")
	old.erase("wardrobe")
	var prior := store.preview_import(store.export_json(old), NOW)
	_check(not prior.is_empty() and prior.wardrobe == WardrobeCatalog.EMPTY, "previous v5")
	_mixed(game, store, original)
	_check(game.act("wardrobe", ",".join(LOOK)) == OS.is_debug_build(), "session gate")
	var expected := LOOK if OS.is_debug_build() else WardrobeCatalog.EMPTY
	_check(game.save.wardrobe == expected, "on playfield")
	_check(not game.act("wardrobe", "s53,a23,c01,,,") and game.save.wardrobe == expected, "wrong slot")
	var incoming := original.duplicate(true)
	incoming.wardrobe = LOOK.duplicate()
	var restored := store.preview_import(store.export_json(incoming), NOW)
	_check(not restored.is_empty() and restored.wardrobe == expected, "import debug save")
	for sample: Dictionary in [prior, game.save, restored]:
		for key: String in ["gtp", "ownedSkins", "equippedSkinId", "equippedCostumeId",
				"equippedAccessoryId", "skinPerk", "skinMaterialPurchases"]:
			_check(sample.get(key) == original[key], "legacy preserved " + key)
		_check(is_equal_approx(SkinPerks.combined(sample, "tap"), 1.075), "tap bonus")
		_check(is_equal_approx(SkinPerks.combined(sample, "event"), 1.04), "event bonus")
	for invalid: Array in [[], ["s53"], ["", "c01", "", "", "", ""], ["s53", "c99", "", "", "", ""],
			["pirate_poop","wood","","","",""], ["s53","c44","","","coffee_poop","developer_poop"],
			[123, "", "", "", "", ""], ["s53", "", false, "", "", ""], ["s53", "", "a23", "", "", ""]]:
		incoming.wardrobe = invalid
		_check(not WardrobeCatalog.valid(invalid), "invalid " + str(invalid))
		_check(SaveMigration.decode(incoming, NOW).wardrobe == WardrobeCatalog.EMPTY, "ignore invalid look")
	incoming.wardrobe = "s53"
	_check(SaveMigration.decode(incoming, NOW).is_empty() and game.save.wardrobe == expected, "reject wrong type")
	_check(game.act("wardrobe", "") and store.restore(NOW).wardrobe == WardrobeCatalog.EMPTY, "clear")
	_entitlements(store)
	game.platform.free()
	for suffix: String in ["", ".bak", ".tmp", ".before-import", ".before-campaign"]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))


func _initialize() -> void:
	_catalog()
	_prices()
	_session()
	print("Wardrobe policy debug=%s: %d checks, %d failures" % [OS.is_debug_build(), checks, failures])
	quit(1 if failures else 0)


func _prices() -> void:
	var state := SaveSchema.fresh(NOW)
	var count := 0
	var drops := [0, 0, 0]
	for id: String in WardrobeCatalog.DATA.data.items:
		var cost := WardrobeCatalog.price(id)
		state.gtp = cost - 1
		_check(not WardrobeCatalog.buy(state, id), "insufficient " + id)
		state.gtp = 1000
		if cost == 0:
			_check(not WardrobeCatalog.buy(state, id), "exclusive " + id)
			if WardrobeCatalog.chest_only(id):
				drops[mini(2, WardrobeCatalog.DATA.data.items[id].slot)] += 1
				# Purchases made before this update and new drops share ownership.
				state.wardrobePurchases.append(id)
			continue
		count += 1
		_check(WardrobeCatalog.buy(state, id) and state.gtp == 1000 - cost, "price " + id)
		_check(WardrobeCatalog.owned(state, id) and not WardrobeCatalog.buy(state, id), "unique " + id)
	_check(count == 92 and drops == [15, 15, 15], "GTP items and chest-only pool by category")
	state.gtp = 1000
	_check(WardrobeCatalog.buy(state, "abyssal_lord") and state.gtp == 0, "bundle debit")
	state.wardrobe = ["s02", "c01", "a01", "a12", "a23", "a34"]
	var restored := SaveMigration.decode(state, NOW)
	_check(not restored.is_empty() and restored.wardrobePurchases == state.wardrobePurchases
		and restored.wardrobe == state.wardrobe, "preserve purchased drops and equipped look")
	for id: String in WardrobeCatalog.ABYSS:
		_check(not restored.is_empty() and WardrobeCatalog.owned(restored, id), "bundle restore " + id)
	state.dailyStreak = 6
	_check(not WardrobeCatalog.owned(state, "s51"), "day six")
	state.dailyStreak = 7
	_check(WardrobeCatalog.owned(state, "s51"), "day seven")
	var service := PurchaseService.new()
	service.setup(func() -> Dictionary: return state, func() -> bool: return true, GameCatalog.load_data().IAP_PRODUCTS, null)
	var record := {"digest": "cosmic-test".sha256_text(), "sku": PurchaseService.PACKAGE + ".cosmic_lord", "credit": true}
	for attempt: int in 2:
		_check(service._apply_verified(record) == "saved" and state.gtp == 200, "once per receipt")
	_check(state.inventoryKeys.golden == 2 and state.inventoryChests.golden == 2, "golden rewards")
	for key: String in ["tap1", "production1", "skip4"]:
		_check(state.journey.stock.get(key) == 2, key)
	for id: String in WardrobeCatalog.COSMIC:
		_check(WardrobeCatalog.owned(state, id), "cosmic " + id)
	service.handle("refunds", {"revoked": [record]})
	_check(not WardrobeCatalog.owned(state, "s57") and state.gtp == 0, "cosmic refund")
