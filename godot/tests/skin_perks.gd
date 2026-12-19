extends SceneTree
## Entitlements, alias provenance and transfer through the real native save envelope.

const NOW := 1_797_249_600_000
var path := "user://perk-test-%d-%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
var catalog := GameCatalog.load_data()
var checks := 0
var failures := 0


func _initialize() -> void:
	_catalog()
	_purchases()
	_milestones()
	_session()
	_migrate()
	print("Skin perks: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL skin perks: ", label)


func _catalog() -> void:
	var rules: Dictionary = SkinPerks.RULES.data
	var effects := {
		"tap": {"tap": 1.05}, "idle": {"idle": 1.03},
		"event": {"event": 1.04}, "offline": {"offline": 1.04},
		"hybrid": {"tap": 1.025, "idle": 1.015}, "shift": {"idle": 1.015, "offline": 1.02},
	}
	_check(rules.skins.size() == catalog.SKINS.size() and rules.skins.size() == 59, "catalog size")
	_check(SkinPerks.PROFILES.size() == 6 and rules.profiles.size() == 6, "profile count")
	for skin: Dictionary in catalog.SKINS:
		var id: String = skin.id
		var profile := SkinPerks.for_skin(id)
		_check(rules.skins.has(id), "assignment " + id)
		_check(profile.is_empty() if id in ["classic_poop", "toilet_tycoon"] else profile in SkinPerks.PROFILES, "known profile " + id)
	for profile: String in SkinPerks.PROFILES:
		for source: String in ["tap", "idle", "offline", "event", "gtp", "fp", "dump"]:
			_check(is_equal_approx(SkinPerks.multiplier(profile, source),
				effects[profile].get(source, 1.0)), "%s → %s" % [profile, source])
	_check(SkinPerks.for_skin("retired").is_empty() and SkinPerks.multiplier("retired", "tap") == 1.0, "safe defaults")


func _purchases() -> void:
	var tested := 0
	for skin: Dictionary in catalog.SKINS:
		if skin.unlock.type != "gtp":
			continue
		var id: String = skin.id
		var state := SaveSchema.fresh(NOW)
		var collection := CollectionProgress.new(state, catalog)
		_check(not collection.buy(id) and not SkinPerks.grants(state, id), "no free profile " + id)
		state.gtp = int(skin.unlock.amount)
		_check(collection.buy(id) and state.gtp == 0 and not collection.buy(id), "one purchase " + id)
		_check(state.skinPerk == "" and SkinPerks.grants(state, id), "source " + id)
		_check(SkinPerks.select(state, SkinPerks.for_skin(id)), "select " + id)
		_check(collection.equip(id) and collection.skin_status(id) == "equipped", "equip " + id)
		for other: String in state.ownedSkins:
			if other != id:
				_check(not SkinPerks.grants(state, other) and collection.skin_status(other) == ("equipped" if other == state.equippedSkinId else "owned"), "only appearance " + other)
		tested += 1
	_check(tested == 30, "covered GTP purchases")


func _milestones() -> void:
	var state := SaveSchema.fresh(NOW)
	state.ownedSkins.append("toilet_tycoon")
	var collection := CollectionProgress.new(state, catalog)
	collection.sync(NOW, 0, 0)
	_check("gold" in state.ownedSkins and not SkinPerks.can_use(state, "idle"), "IAP gives no production")
	state.gtp = 320
	_check(collection.buy("pumpkin_poop") and not SkinPerks.grants(state, "lava"), "no early lava perk")
	state.flushCount = 5
	collection.sync(NOW, 0, 0)
	_check(SkinPerks.grants(state, "lava") and not SkinPerks.grants(state, "gold"), "lava threshold")
	state.flushCount = 10
	collection.sync(NOW, 0, 0)
	_check(SkinPerks.grants(state, "gold"), "gold threshold")
	state = SaveSchema.fresh(NOW)
	collection = CollectionProgress.new(state, catalog)
	state.tapCount = 1000
	state.sessionTapCount = 1000
	state.dailyChallengesCompletedTotal = 5
	state.eventCompletions.golden_rain = 3
	state.unlockedWorlds.append_array(["office_toilet", "space_loo"])
	collection.sync(NOW, 0, 0)
	for id: String in ["corny_poop", "vampire_poop", "chef_poop", "disco_poop", "office_poop", "alien_poop"]:
		_check(SkinPerks.grants(state, id), "free path " + id)
	for profile: String in SkinPerks.PROFILES:
		_check(SkinPerks.can_use(state, profile), "free profile " + profile)


func _session() -> void:
	var game := GameSession.new()
	game.start(SaveStore.new(path), PlatformService.new(), NOW)
	_check(not game.act("skin_perk", "tap") and not game.act("skin_perk", "fake"), "locked or invalid")
	game.save.gtp = 200
	_check(game.act("buy_skin", "wood") and game.act("buy_skin", "coffee_poop")
			and game.act("buy_skin", "pirate_poop"), "buy direct material before alias")
	_check(game.act("skin_perk", "hybrid") and game.save.equippedSkinId == "classic_poop", "keep appearance")
	_check(game.act("equip", "coffee_poop") and game.save.skinPerk == "hybrid", "equip preserves perk")
	_check(game.act("equip", "wood") and is_equal_approx(SkinPerks.combined(game.save, "tap"), 1.075), "layered tap")
	_check(game.act("equip", "coffee_poop") and game.save.equippedSkinId == "wood" and is_equal_approx(SkinPerks.combined(game.save, "tap"), 1.025), "remove costume")
	_check(game.act("equip", "coffee_poop"), "restore costume")
	_check(game.act("skin_perk", "event") and game.progress.spawn_event("golden_poop", NOW), "start event")
	_check(game.act("skin_perk", "tap") and not game.act("skin_perk", "tap"), "replace once")
	var state := SaveStore.new(path).restore(NOW)
	_check(state.skinPerk == "tap" and state.equippedCostumeId == "coffee_poop" and state.gtp == 0, "saved selection")
	_check(state.activeEvent != null and state.activeEvent.skinPerk == "event", "event snapshot")
	_check(SkinPerks.can_use(state, "hybrid") and state.skinMaterialPurchases == ["wood"], "saved direct material")
	game.save.offlineReward = {"awayMs": 9000, "earned": Big.of(13).data()}
	_check(not game.act("skin_perk", "") and not game.act("skin_perk", "event"), "await offline claim")
	_check(game.act("offline") and game.act("skin_perk", "") and game.save.skinPerk == "", "clear without changing ownership")
	_check(game.act("skin_perk", "hybrid"), "reselect")
	_check(game.act("reset") and game.save.skinPerk.is_empty() and game.save.skinMaterialPurchases.is_empty(), "reset")
	game.platform.free()
	for suffix: String in ["", ".bak", ".tmp", ".before-import", ".before-campaign"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))


func _migrate() -> void:
	var raw := SaveSchema.fresh(NOW)
	raw.gtp = 777
	raw.equippedSkinId = "coffee_poop"
	for key: String in SaveSchema.PERK_FIELDS:
		raw.erase(key)
	var store := SaveStore.new(path)
	for direct: bool in [true, false]:
		raw.ownedSkins = ["classic_poop", "wood", "coffee_poop"] if direct else ["classic_poop", "coffee_poop", "wood"]
		var old := store.preview_import(store.export_json(raw), NOW)
		_check(not old.is_empty() and old.gtp == 777 and old.equippedCostumeId == "coffee_poop" and old.skinPerk == "", "v4 migration preserves player")
		_check(SkinPerks.can_use(old, "tap") and SkinPerks.can_use(old, "hybrid") == direct, "material origin")
		_check(SkinPerks.can_use(SaveMigration.decode(old, NOW), "hybrid") == direct, "stable purchase evidence")
	var malformed := SaveSchema.fresh(NOW)
	malformed.skinPerk = "shift"
	malformed.skinMaterialPurchases = ["obsidian"]
	var decoded := SaveMigration.decode(malformed, NOW)
	_check(decoded.skinPerk == "" and decoded.skinMaterialPurchases.is_empty(), "unsupported claim neutral")
	malformed.skinMaterialPurchases = [5]
	_check(SaveMigration.decode(malformed, NOW).is_empty(), "reject malformed purchase list")
	malformed.skinMaterialPurchases = []
	malformed.skinPerk = 5
	_check(SaveMigration.decode(malformed, NOW).is_empty(), "reject wrong profile type")
