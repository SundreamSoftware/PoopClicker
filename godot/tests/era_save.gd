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
	_extend_r02(path + ".r02")
	_extend_r03(path + ".r03")
	# R03 F100 from 35cb0331 with Charon selected, R04 F100 from 49a29715 with Beacon in the Void.
	_extend_chapter(path + ".r04",3,72,"era_probe",
		{0:"era_photon",20:"era_filter",45:"era_tug",70:"era_stellar",91:"era_relay"})
	_extend_chapter(path + ".r05",4,98,"era_relay",
		{0:"era_radio",20:"era_dynamo",45:"era_tidal",70:"era_rotor",91:"era_collector"})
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
	var capped := old.duplicate(true)
	capped.flushCount = 117
	EraRules.enable(capped)
	check(capped.flushCount == 100 and capped.era.current == 50 and capped.era.total == 317,
		"cap legacy R02 at F100 without losing lifetime progress")
	check(EraRules.prestige(capped) and capped.era.chapter == 3 and capped.journey.cycles == 3
		and capped.era.total == 317 and not store.preview_import(store.export_json(capped), NOW).is_empty(),
		"legacy cycles remain independent from the number of chapters")
	old.unlockedWorlds.append_array(["chrono_chamber","neon_arcade_stall"])
	EraRules.enable(old)
	var loaded := store.preview_import(store.export_json(old), NOW)
	check(loaded.get("era",{}).get("chapter") == 2 and loaded.flushCount == 37 and loaded.era.current == 34
		and loaded.journey.cycles == 2 and loaded.journey.gp == 14 and loaded.era.total == 237,
		"retain legacy cycles and local progress beyond the old cap")
	check(37 in old.era.discovered and 38 in old.era.discovered and 36 not in old.era.discovered
		and 37 not in old.era.rooms and 38 not in old.era.rooms, "archive only unlocked legacy rooms")
	old.journey.cycles = 0
	check(store.preview_import(store.export_json(old),NOW).is_empty(), "chapter inconsistent with Prestige")


func _extend_r02(path: String) -> void:
	# Synthetic SaveStore export from d37b86c at its R02 cap, before the new rooms existed.
	var fixture := FileAccess.get_file_as_string("res://tests/era_r02_f19.json")
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(fixture)
	file.close()
	var store := SaveStore.new(path)
	var state := store.restore(NOW)
	check(state.get("era",{}).get("chapter") == 2 and state.flushCount == 19 and state.era.total == 119,
		"load original v6 F19 without promotion")
	if not state.has("era"): return
	check(state.era.scientific and state.era.current == 28 and state.era.discovered.size() == 30
		and state.generators.get("era_steam") == 10 and state.purchasedRunUpgrades.get("more_fiber") == 1,
		"keep selected room, preferences and purchases")
	var prior := state.duplicate(true)
	prior.era.total = 150
	prior.era.rewards = [125,150]
	prior = store.preview_import(store.export_json(prior),NOW)
	check(prior.get("flushCount") == 19 and EraRules.flush(prior) and prior.era.total == 151
		and prior.flushCount == 20 and prior.gtp == -23, "lifetime history cannot skip a Flood or replay GTP")
	var stale_store := SaveStore.new(path)
	var stale := stale_store.restore(NOW)
	var gates := {20:"era_piston",45:"era_crew",70:"era_technician"}
	for f: int in range(20,91):
		var eco := Economy.new(state,EraEconomy.catalog())
		# The first Flood must use the PP banked on the old build.
		if f > 20: state.runPPEarned = eco.flush_requirement().data()
		if not eco.flush(NOW):
			check(false, "unable to reach R02 F%d" % f)
			return
		if gates.has(f):
			check(state.generators.is_empty() and state.purchasedRunUpgrades.is_empty(), "Flood F%d" % f)
			eco.credit(eco.cost(gates[f],10).mul(1.05))
			check(eco.buy(gates[f],10), "buy %s" % gates[f])
		elif f not in [25,50,75,90]:
			continue
		check(store.write(state,NOW), "save F%d" % f)
		if f == 20: check(not stale_store.write(stale,NOW), "reject concurrent F19 writer")
		state = store.restore(NOW)
		check(state.flushCount == f and state.flushPower == f and state.era.total == 100 + f, "reload F%d" % f)
		if gates.has(f):
			check(state.generators.get(gates[f]) == 10 and state.claimedGeneratorMilestones.get(gates[f]) == [10],
				"retain purchased levels and claims for %s" % gates[f])
		var j: Dictionary = state.journey
		check(j.third == (f >= 25) and j.offlineRanks == int(f >= 25)
			and j.extraSlot == (f >= 50) and j.tapStyle == (f >= 75) and j.fpRanks == int(f >= 75),
			"lifetime milestones at F%d" % f)
		check(state.gtp == (77 if f >= 50 else -23) and state.cloudEarned == (100 if f >= 50 else 0)
			and state.cloudSpent == 23, "single GTP grant at lifetime 150, F%d" % f)
	check(state.era.generators == ["era_steam","era_piston","era_crew","era_technician"]
		and state.era.rewards == [125,150,175] and state.era.discovered.size() == 45
		and state.journey.stock == stale.journey.stock and state.inventoryChests == stale.inventoryChests,
		"R02 preserves collection, stock and earned rewards")
	state.flushCount = 91
	state.era.total = 191
	check(store.preview_import(store.export_json(state),NOW).is_empty(), "reject F91 without the new room")


func _extend_r03(path: String) -> void:
	# SaveStore export from 4234d9d8. The player chose room 41 and banked enough PP for F91.
	var fixture := FileAccess.get_file_as_string("res://tests/era_r02_f90.json")
	var store := SaveStore.new(path)
	var state := store.import_json(fixture, NOW)
	check(state.get("era",{}).get("current") == 41 and state.flushCount == 90
		and state.era.total == 190 and state.generators.get("era_technician") == 10
		and state.purchasedRunUpgrades.get("more_fiber") == 1, "restore original R02 F90")
	if state.is_empty(): return
	var historical := state.duplicate(true)
	historical.journey.cycles = 2
	historical.era.total = 290
	historical.era.rewards = EraRules.LATE_REWARDS.duplicate()
	historical = store.preview_import(store.export_json(historical), NOW)
	check(historical.get("era",{}).get("chapter") == 2 and historical.era.current == 41
		and historical.journey.cycles == 2, "do not auto-promote a v6 R02 save with two older cycles")
	var generators := {191:"era_rocket",200:"era_orbit",220:"era_lunar",245:"era_mars",270:"era_geyser",291:"era_probe"}
	for total: int in range(191,301):
		if total > 191: state.runPPEarned = EraEconomy.requirement(state).data()
		if not EraRules.flush(state):
			check(false, "unable to reach lifetime %d" % total)
			return
		if total == 191:
			check(state.era.current == 46 and state.purchasedRunUpgrades.is_empty()
				and state.generators.is_empty(), "F91 Flood uses PP saved by the old build")
		if total == 200:
			check(state.era.current == 50 and state.gtp == 227 and store.write(state,NOW), "save R02 F100")
			state = store.restore(NOW)
			check(EraRules.prestige(state) and not EraRules.prestige(state), "second Prestige once")
			check(state.era.rooms == [51] and state.flushCount == 0 and state.flushPower == 0
				and state.journey.gpTotal == 10 and state.era.total == 200, "start R03")
		if generators.has(total):
			var eco := Economy.new(state,EraEconomy.catalog())
			var id: String = generators[total]
			eco.credit(eco.cost(id,10).mul(1.05))
			check(eco.buy(id,10), "buy %s" % id)
		elif total not in [225,250,300]:
			continue
		check(store.write(state,NOW), "write lifetime %d" % total)
		state = store.restore(NOW)
		check(state.era.total == total and state.era.scientific, "reload lifetime %d" % total)
		if generators.has(total):
			var id: String = generators[total]
			check(state.generators.get(id) == 10 and state.claimedGeneratorMilestones.get(id) == [10],
				"restored purchase %s" % id)
		var earned := 500 if total >= 250 else (250 if total >= 200 else 100)
		var titles := 3 + int(total >= 200) + int(total >= 225) + int(total >= 250)
		check(state.gtp == earned - 23 and state.cloudEarned == earned and state.cloudSpent == 23
			and state.ownedSkins.count("void_poop") == int(total >= 200)
			and state.journey.titles == titles and state.journey.frame == (total >= 250),
			"account rewards at %d" % total)
	check(state.era.rewards == EraRules.LATE_REWARDS
		and state.era.current == 75 and state.era.discovered.size() == 75
		and state.era.generators.size() == 10 and EraRules.can_prestige(state), "R03 F100 after reload")
	var current := FileAccess.get_file_as_string(path)
	var invalid := state.duplicate(true)
	invalid.journey.cycles = 1
	check(store.import_json(store.export_json(invalid), NOW).is_empty(), "R03 without second Prestige")
	invalid = state.duplicate(true)
	invalid.era.discovered.erase(50)
	check(store.import_json(store.export_json(invalid), NOW).is_empty(), "R03 without the R02 archive")
	check(FileAccess.get_file_as_string(path) == current, "invalid R03 imports leave F100 intact")
	check(store.write(state,NOW), "rotate R03 F100 backup")
	var damaged := FileAccess.open(path, FileAccess.WRITE)
	damaged.store_string("invalid")
	damaged.close()
	var recovered := store.restore(NOW)
	check(store.recovered and recovered.get("era") == state.era and recovered.gtp == 477
		and recovered.journey.frame and recovered.ownedSkins.count("void_poop") == 1, "recover R03 F100")


func _extend_chapter(path: String, previous: int, seat: int, owned: String, generators: Dictionary) -> void:
	var fixture := FileAccess.get_file_as_string("res://tests/era_r%02d_f100.json" % previous)
	var chapter := previous + 1
	var first := previous * 25 + 1
	var total := previous * 100
	var label := "R%02d " % chapter
	var store := SaveStore.new(path)
	var state := store.import_json(fixture, NOW)
	check(state.get("era",{}).get("current") == seat and state.flushCount == 100
		and state.era.chapter == previous and state.era.total == total and state.journey.gpTotal == 5 * (previous - 1)
		and state.generators.get(owned) == 10 and state.purchasedRunUpgrades.get("more_fiber") == 1
		and state.currentPP.m > 0, label + "load previous F100 without advancing")
	if state.is_empty(): return
	var historical := state.duplicate(true)
	historical.journey.cycles = previous
	historical.era.total = total + 100
	historical = store.preview_import(store.export_json(historical), NOW)
	check(historical.get("era",{}).get("chapter") == previous and historical.era.current == seat
		and historical.era.total == total + 100, label + "legacy cycles do not auto-promote")
	var stale_store := SaveStore.new(path)
	var original := stale_store.restore(NOW)
	check(EraRules.prestige(state) and not EraRules.prestige(state), label + "Prestige once")
	check(store.write(state,NOW) and not stale_store.write(original,NOW), label + "reject stale writer")
	state = store.restore(NOW)
	check(state.era.chapter == chapter and state.era.rooms == [first] and state.era.current == first
		and state.era.discovered == original.era.discovered + [first] and state.era.generators == original.era.generators
		and state.era.total == total and state.journey.cycles == previous and state.journey.gpTotal == 5 * previous
		and state.flushCount == 0 and state.flushPower == 0 and state.currentPP.m == 0
		and state.generators.is_empty() and state.purchasedRunUpgrades.is_empty()
		and state.claimedGeneratorMilestones.is_empty(), label + "restore F0 after Prestige")
	var current := FileAccess.get_file_as_string(path)
	for reason: String in ["cycles","archive","total","room"]:
		var invalid := state.duplicate(true)
		match reason:
			"cycles": invalid.journey.cycles = previous - 1
			"archive": invalid.era.discovered.erase(first - 1)
			"total": invalid.era.total = total - 1
			"room": invalid.era.current = first + 1
		check(store.import_json(store.export_json(invalid), NOW).is_empty(), label + "invalid " + reason)
	check(FileAccess.get_file_as_string(path) == current, label + "invalid imports leave save intact")
	for f: int in range(101):
		if f > 0:
			state.runPPEarned = EraEconomy.requirement(state).data()
			if not EraRules.flush(state):
				check(false, label + "unable to reach F%d" % f)
				return
		if generators.has(f):
			var id: String = generators[f]
			var eco := Economy.new(state,EraEconomy.catalog())
			eco.credit(eco.cost(id,10).mul(1.05))
			check(eco.buy(id,10), "buy " + id)
		elif f != 100:
			continue
		check(store.write(state,NOW), label + "write F%d" % f)
		state = store.restore(NOW)
		if generators.has(f):
			var id: String = generators[f]
			check(state.generators.get(id) == 10 and state.claimedGeneratorMilestones.get(id) == [10],
				"restored purchase " + id)
		check(state.flushCount == f and state.era.total == total + f and state.era.scientific
			and state.gtp == 477 and state.cloudEarned == 500 and state.cloudSpent == 23
			and state.era.rewards == original.era.rewards and state.journey.titles == 6 and state.journey.frame
			and state.equippedCostumeId == "void_poop" and state.journey.limits == original.journey.limits
			and state.inventoryChests == original.inventoryChests and state.journey.stock == original.journey.stock,
			label + "account and milestones preserved at F%d" % f)
	check(state.era.current == chapter * 25 and state.era.discovered.size() == chapter * 25
		and state.era.generators.size() == 5 * previous, label + "F100 after reload")
	if chapter == 5:
		check(not EraRules.prestige(state), "no R06 after reload")
	else:
		check(EraRules.can_prestige(state), "R04 F100 offers Prestige after reload")
	check(store.write(state,NOW), label + "rotate backup")
	var damaged := FileAccess.open(path, FileAccess.WRITE)
	damaged.store_string("invalid")
	damaged.close()
	var recovered := store.restore(NOW)
	check(store.recovered and recovered.get("era") == state.era and recovered.gtp == 477
		and recovered.journey.gpTotal == 5 * previous, label + "recover F100 without another Prestige")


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
