extends SceneTree
## Native v6 compatibility, recovery and migration. Uses an isolated fixture.

const NOW := 1767225600000
var failures := 0


func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("Era save: ", label)


func _initialize() -> void:
	var path := "user://era-save-%d.json" % Time.get_ticks_usec()
	var store := SaveStore.new(path)
	_legacy(store)
	_account_and_resets(store)
	_round_trip(store, path)
	_recovery(path + ".recovery")
	print("Era save failures ", failures)
	quit(failures)


func _legacy(store: SaveStore) -> void:
	for version: int in range(1, 6):
		var legacy := SaveSchema.fresh(NOW)
		legacy.schemaVersion = version
		legacy.tapCount = 123
		legacy.flushCount = 150
		legacy.journey.bestFlush = 150
		legacy.journey.extraSlot = true
		var migrated := store.preview_import(store.export_json(legacy), NOW)
		check(not migrated.is_empty() and not migrated.has("era"), "read v%d" % version)
		if migrated.is_empty():
			continue
		EraRules.enable(migrated)
		var restored := store.preview_import(store.export_json(migrated), NOW)
		check(restored.get("schemaVersion") == SaveSchema.ERA_VERSION, "promote v%d" % version)
		if restored.is_empty():
			continue
		check(restored.tapCount == 123 and restored.era.total >= 150 and restored.flushCount <= 100,
			"preserve lifetime progress v%d" % version)
		if version == 5:
			check(restored.journey.extraSlot and restored.journey.bestFlush == 150,
				"retain earned legacy milestone")


func _account_and_resets(store: SaveStore) -> void:
	var save := SaveSchema.fresh(NOW)
	save.flushCount = 19
	save.flushPower = 19
	save.gtp = -12
	save.inventoryChests.golden = 3
	save.generators.plunger_intern = 1
	save.journey.stock = {"tap0":3, "production0":2}
	EraRules.enable(save)
	var book := Journey.new(save, Economy.new(save, EraEconomy.catalog()))
	book.rotate(NOW)
	save.journey.limits = {"income_boost":5, "ad_tap":4}
	check(book.act("stock_use","tap",0,NOW) and book.act("stock_use","production",0,NOW), "activate inventory")
	var pinned := save.duplicate(true)
	var held := {"more_fiber":2, "run_bulk":1}
	for i: int in range(19,100):
		save.purchasedRunUpgrades = held.duplicate()
		save.buyMultiplierIndex = 4
		save.currentPP = Big.of(33).data()
		save.runPPEarned = EraEconomy.requirement(save).data()
		save.generators.plunger_intern = 10
		save.claimedGeneratorMilestones.plunger_intern = [10]
		var flood := EraRules.is_flood(save)
		check(EraRules.flush(save), "Flush F%d" % i)
		check(save.generators.is_empty() and save.claimedGeneratorMilestones.is_empty()
			and save.currentPP.m == 0 and save.runPPEarned.m == 0, "clear run F%d" % i)
		check(save.purchasedRunUpgrades == ({} if flood else held)
			and save.buyMultiplierIndex == (0 if flood else 4), "PP upgrade retention F%d" % i)
	check(save.era.rooms.size() == 25 and save.era.current == 25, "all seats at F100")
	check(EraRules.prestige(save) and not EraRules.prestige(save), "single Prestige")
	check(save.era.rooms == [26] and save.era.discovered.size() == 26 and save.purchasedRunUpgrades.is_empty()
		and save.flushPower == 0 and save.flushCount == 0 and save.journey.gp == 5, "reset layers")
	check(save.activeBoosts == pinned.activeBoosts and save.journey.limits == pinned.journey.limits
		and save.journey.stock == pinned.journey.stock and save.inventoryChests == pinned.inventoryChests
		and save.gtp == pinned.gtp, "preserve timers, ad caps, remaining items, chests and debt")
	var old := SaveSchema.fresh(NOW)
	old.journey.cycles = 2
	old.journey.bestFlush = 150
	old.flushCount = 37
	old.journey.gp = 14
	old.journey.gpTotal = 14
	EraRules.enable(old)
	var loaded := store.preview_import(store.export_json(old), NOW)
	check(loaded.get("era",{}).get("chapter") == 2 and loaded.flushCount == 19
		and loaded.journey.cycles == 2 and loaded.journey.gp == 14 and loaded.era.total == 237,
		"legacy cycles and local pilot boundary")
	old.journey.cycles = 0
	check(store.preview_import(store.export_json(old),NOW).is_empty(), "chapter inconsistent with Prestige")


func _round_trip(store: SaveStore, path: String) -> void:
	var legacy := store.restore(NOW)
	var digest := "era purchase fixture".sha256_text()
	legacy.redeemedPurchaseHashes.append(digest)
	legacy.purchaseLedger[digest] = "gtp_small_v2"
	legacy.gtp = -23
	legacy.cloudSpent = 58
	legacy.cloudRevision = 7
	legacy.cloudPlayer = "a".repeat(64)
	legacy.currentPP = Big.of("1.23456789012345e1000").data()
	legacy.inventoryChests.golden = 3
	legacy.vault.stars[2] = 3
	legacy.vault.stars[-1] = 2
	check(store.write(legacy, NOW), "legacy fixture write")
	var original := FileAccess.get_file_as_string(path)
	var state := store.restore(NOW)
	EraRules.enable(state)
	var blocker := ProjectSettings.globalize_path(path + ".before-era.tmp")
	check(DirAccess.make_dir_absolute(blocker) == OK, "block backup destination")
	check(not store.write(state, NOW) and FileAccess.get_file_as_string(path) == original,
		"failed migration backup leaves original slot untouched")
	check(DirAccess.remove_absolute(blocker) == OK, "release backup destination")
	state.era.scientific = true
	state.generators.era_leaves = 10
	state.claimedGeneratorMilestones.era_leaves = [10]
	if "era_leaves" not in state.era.generators:
		state.era.generators.append("era_leaves")
	check(store.write(state, NOW + 1), "v6 first write")
	check(store.write(state, NOW + 2), "autosave after upgrade")
	check(FileAccess.get_file_as_string(path + ".before-era") == original, "immutable v5 backup")
	var loaded := store.restore(NOW + 3)
	check(loaded.has("era"), "reload v6")
	if not loaded.has("era"):
		return
	check(loaded.currentPP == legacy.currentPP and loaded.era.scientific, "1e1000 precision and format")
	check(loaded.gtp == -23 and loaded.purchaseLedger == legacy.purchaseLedger
		and loaded.cloudSpent == 58 and loaded.cloudRevision == 7 and loaded.cloudPlayer == legacy.cloudPlayer,
		"debt and verified purchase history")
	check(loaded.inventoryChests.golden == 3 and PackedInt32Array(loaded.vault.stars) == PackedInt32Array(legacy.vault.stars),
		"legacy chest indexes and stock")
	check(loaded.generators.get("era_leaves") == 10 and loaded.claimedGeneratorMilestones.get("era_leaves") == [10],
		"era generator and milestone")
	var current := FileAccess.get_file_as_string(path)
	for field: String in ["era", "flushCount", "schemaVersion"]:
		var invalid := loaded.duplicate(true)
		match field:
			"era": invalid.era.current = 9999
			"flushCount": invalid.flushCount = 0.5
			"schemaVersion": invalid.schemaVersion = 5
		check(store.import_json(store.export_json(invalid), NOW + 4).is_empty(), "reject " + field)
	check(store.preview_import(JSON.stringify(loaded), NOW).is_empty(), "unsigned v6")
	check(not store.write(legacy, NOW + 5), "block stale legacy process")
	check(FileAccess.get_file_as_string(path) == current, "invalid candidates cannot change progress")
	var imported := store.import_json(original, NOW + 6, {}, loaded)
	check(imported.has("era") and imported.gtp == -23, "promote explicit old cloud import")
	var other := SaveStore.new(path + ".device")
	var fresh := other.restore(NOW)
	EraRules.enable(fresh)
	check(other.write(fresh, NOW) and other.import_json(original, NOW + 6, {}, fresh).has("era"),
		"accept v5 cloud save on a new v6 device")
	check(FileAccess.get_file_as_string(path + ".device.before-era") == original,
		"fresh installation retains exact source envelope")
	check(store.reset(imported, NOW + 7).has("era"), "explicit account reset keeps v6")
	check(not FileAccess.file_exists(path + ".before-era"), "explicit account reset clears backup")


func _recovery(path: String) -> void:
	var store := SaveStore.new(path)
	var legacy := store.restore(NOW)
	legacy.gtp = 42
	check(store.write(legacy, NOW), "backup fixture")
	var original := FileAccess.get_file_as_string(path)
	check(store.write(legacy, NOW + 1), "rotate backup")
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string("invalid")
	file.close()
	var recovered := store.restore(NOW + 2)
	check(store.recovered and recovered.gtp == 42, "legacy backup recovery")
	EraRules.enable(recovered)
	check(store.write(recovered, NOW + 3), "promote recovered save")
	check(FileAccess.get_file_as_string(path + ".before-era") == original, "back up validated input only")
