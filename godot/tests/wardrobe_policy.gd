extends SceneTree
## Run in the editor and with an exported release template. Tests must never
## set a runtime flag to emulate the build type.
const NOW := 1_797_249_600_000
const LOOK := ["s53", "c44", "a01", "a12", "a23", "a34"]
const RARITY := ["common", "rare", "epic", "legendary", "mythic"]
const EXPECTED := [[25,14,9,6,3], [22,11,6,3,2], [20,11,7,4,2]]
var failures := 0
var checks := 0


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL wardrobe policy ", label)


func _catalog() -> void:
	var totals := [[0,0,0,0,0], [0,0,0,0,0], [0,0,0,0,0]]
	var state := SaveSchema.fresh(NOW)
	for id: String in WardrobeCatalog.items():
		var entry: Dictionary = WardrobeCatalog.items()[id]
		var rarity := RARITY.find(entry.rarity)
		_check(rarity >= 0 and entry.id == id, "catalog " + id)
		totals[mini(int(entry.slot), 2)][rarity] += 1
		var candidate := WardrobeCatalog.select_item(WardrobeCatalog.EMPTY, id)
		_check(candidate[entry.slot] == id and WardrobeCatalog.valid(candidate), "preview " + id)
		_check(WardrobeCatalog.equip(state, ",".join(candidate)) == OS.is_debug_build(), "access " + id)
		_check(state.wardrobe == (candidate if OS.is_debug_build() else WardrobeCatalog.EMPTY), "state " + id)
	_check(totals == EXPECTED, "rarity distribution")


func _session() -> void:
	var path := "user://wardrobe-policy-%d-%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	var store := SaveStore.new(path)
	var game := GameSession.new()
	game.start(store, PlatformService.new(), NOW)
	game.save.gtp = 200
	for id: String in ["wood", "coffee_poop", "pirate_poop"]:
		_check(game.act("buy_skin", id) and game.act("equip", id), "legacy " + id)
	var original := game.save.duplicate(true)
	var old := original.duplicate(true)
	old.erase("wardrobe")
	var prior := store.preview_import(store.export_json(old), NOW)
	_check(not prior.is_empty() and prior.wardrobe == WardrobeCatalog.EMPTY, "previous v5")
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
			[123, "", "", "", "", ""], ["s53", "", false, "", "", ""], ["s53", "", "a23", "", "", ""]]:
		incoming.wardrobe = invalid
		_check(not WardrobeCatalog.valid(invalid), "invalid " + str(invalid))
		_check(SaveMigration.decode(incoming, NOW).wardrobe == WardrobeCatalog.EMPTY, "ignore invalid look")
	incoming.wardrobe = "s53"
	_check(SaveMigration.decode(incoming, NOW).is_empty() and game.save.wardrobe == expected, "reject wrong type")
	_check(game.act("wardrobe", "") and store.restore(NOW).wardrobe == WardrobeCatalog.EMPTY, "clear")
	game.platform.free()
	for suffix: String in ["", ".bak", ".tmp", ".before-import", ".before-campaign"]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))


func _initialize() -> void:
	_catalog()
	_session()
	print("Wardrobe policy debug=%s: %d checks, %d failures" % [OS.is_debug_build(), checks, failures])
	quit(1 if failures else 0)
