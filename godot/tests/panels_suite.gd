class_name PanelsSuite
extends RefCounted
## Exercise native button bindings against a real session and isolated disk store.
## Window geometry and real touch input require the separate display tests.

var _game := GameSession.new()
var _panels := GamePanels.new()
var _errors: Array[String] = []
var _checks := 0


static func run() -> Array[String]:
	var suite := PanelsSuite.new()
	var old_locale := TranslationServer.get_locale()
	var path := "user://panels-%d-%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	var platform := PlatformService.new()
	var tree := Engine.get_main_loop() as SceneTree
	tree.root.add_child(platform)
	suite._game.start(SaveStore.new(path), platform, 1784000123012)
	suite._game.save.journey.created-=8*Expansion.DAY
	tree.root.add_child(suite._panels)
	suite._panels.theme = GameStyle.build()
	suite._panels.setup(suite._game)
	suite._audit_guards()
	suite._shop_and_prestige()
	suite._rewards_and_collection()
	suite._navigation_and_settings()
	suite._boost_inventory()
	suite._panels.free()
	platform.free()
	for suffix: String in ["", ".bak"]:
		var file := ProjectSettings.globalize_path(path + suffix)
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(file)
	TranslationServer.set_locale(old_locale)
	print("Panel UI: %d checks, %d failures" % [suite._checks, suite._errors.size()])
	return suite._errors


func _expect(condition: bool, label: String) -> void:
	_checks += 1
	if not condition:
		_errors.append("Panels: " + label)


func _press(id: String) -> void:
	var row: PanelEntry = _panels.page.entries.get(id)
	var can_press := row != null and row.action != null and not row.action.disabled
	_expect(can_press, "enabled action for " + id)
	if can_press:
		row.action.pressed.emit()


func _audit_guards() -> void:
	_panels.open("daily")
	var daily := _panels.page as DailyPage
	for index: int in 3:
		_expect(daily.entries[str(index)].action.text == "+%d GTP" % [15, 20, 25][index],
			"daily payout preview %d" % index)
	var task: Dictionary = _game.save.dailyChallenges[0]
	var before := task.duplicate()
	var available := _game.progress.can_reroll(0, _game.now)
	task.progress = task.target
	task.completed = true
	_panels.refresh()
	_expect(available and not _game.progress.can_reroll(0, _game.now), "completed mission cannot be replaced")
	if daily.reroll_visible:
		_expect(not daily.rerolls[0].visible and daily.rerolls[0].disabled, "hide reroll once earned")
	_expect(not _game.act("reroll", "0") and not _game.progress.reroll(0, _game.now), "guard request and delayed grant")
	_expect(_game.save.dailyRerollsUsed == 0 and _game.save.dailyChallenges[0] == task, "mission and daily limit retained")
	_game.save.dailyChallenges[0] = before
	_panels.open("quick")
	_expect(_panels.page.entries.next_goal.visible, "next goal visible in quick shop")
	for tier: String in _game.catalog.CHEST_ASSET:
		_game.save.inventoryChests[tier] = 1
	_panels.open("boosts")
	var inventory := _panels.page as ShopPage
	_expect(not inventory.entries.has("0"), "no new chest sale")
	for tier: String in ChestInventory.TIERS:
		var odds := inventory.odds_labels[tier].text
		_expect(odds.contains(inventory.tr("VAULT_jackpot")) and odds.contains(inventory.tr("U_DROP_SKIP")), "reward table " + tier)
		_expect(odds.contains(_game.progress.journey.stock_title("tap", ChestInventory.TIERS.find(tier))), "tap item " + tier)
		_expect(odds.contains(inventory.tr("VAULT_legendary")) == (tier != "regular"), "exclude zero-weight legendary " + tier)
		_expect(odds.contains(inventory.tr("VAULT_common")) == (tier != "golden"), "exclude zero-weight common " + tier)
	_expect(inventory._clock(599001) == "10:00" and inventory._clock(1) == "0:01", "shared countdown rounding")


func _shop_and_prestige() -> void:
	_panels.open("shop")
	var shop := _panels.page as ShopPage
	_expect(shop.entries.plunger_intern.action.disabled, "cannot buy with no PP")
	_expect(shop.entries.plunger_intern.has_theme_stylebox_override("panel"), "first purchase highlighted")
	_game.economy.credit(Big.of(100000))
	_game.save.journey.bestFlush=1
	_game.save.gtp = 5000
	_panels.refresh()
	shop.tab_buttons[1].pressed.emit()
	_press("plunger_intern")
	_expect(_game.save.generators.get("plunger_intern") == 10, "bulk purchase")
	_expect(not shop.entries.plunger_intern.has_theme_stylebox_override("panel"), "first purchase highlight cleared")
	shop._change_area("powerups")
	_game.save.journey.previewTier = "regular"
	_game.save.journey.previewRoll = 4
	shop.refresh()
	var preview := shop.odds_labels.regular.text
	_expect(preview.begins_with("100%") and preview.ends_with("200 GTP · " + shop.tr("VAULT_jackpot"))
			and not preview.contains("\n"), "show only reserved draw")
	_game.save.journey.previewTier = ""
	_game.save.journey.previewRoll = 0
	_game.save.wardrobePurchases.append_array(ChestDrops.pool("rare"))
	shop.refresh()
	var fallback := shop.tr("VAULT_full") % shop.tr("VAULT_rare")
	_expect(shop.odds_labels.regular.text.contains(fallback), "owned rarity shows production replacement")
	_game.save.wardrobePurchases.clear()
	shop._change_area("upgrades")
	shop.groups.tap.pressed.emit()
	_press("more_fiber")
	_expect(_game.economy.level("more_fiber") == 1, "expand and buy run upgrade")
	shop.auto_button.pressed.emit()
	_expect(shop.entries.has("earn") and shop.entries.earn.meter != null, "preview auto-buy unlock")
	_press("speed")
	_expect(_game.save.autoBuyUnlocked and _game.save.autoBuyEnabled, "auto-buy unlock")
	_press("enabled")
	_expect(not _game.save.autoBuyEnabled, "auto-buy toggle")
	# Optional repairs still grant a chest and key independently of room unlocks.
	_game.economy.credit(Big.of(2000))
	_expect(_game.act("buy", "fiber_farmer") and _game.act("buy", "bathroom_bard"), "repair the lights")
	_panels.open("flush")
	_press("reward")
	_expect(_game.save.flushCount == 0, "flush requires confirmation")
	_press("reward")
	_expect(_game.save.flushCount == 1 and _game.economy.level("more_fiber") == 0, "confirmed flush")
	var flush := _panels.page as PrestigePage
	flush._select("permanent")
	_expect(flush.area == "run" and not flush.bar.find_child("Segment_permanent", true, false),"royal hidden before 10")
	_game.save.journey.bestFlush=10
	flush._select("permanent")
	_expect(flush.entries.rf_tap_1.visible, "direct permanent upgrade access")
	flush.group_buttons.pressure.pressed.emit()
	_expect(not flush.entries.rf_tap_1.visible, "collapse upgrades by group")
	flush.group_buttons.pressure.pressed.emit()
	var balance: float = _game.save.flushPower
	var currency: int = _game.save.gtp
	_press("rf_tap_1")
	_expect(_game.save.flushPower == balance and _game.save.gtp < currency, "FP is a threshold and GTP pays")
	flush._select("destinations")
	_expect(flush.entries.has("world_teaser"), "preview next locked room")
	_expect(_game.economy.level("rf_tap_1") == 1, "Royal Flush purchase")


func _rewards_and_collection() -> void:
	_game.economy.rng.seed = 440
	for index: int in 100:
		_game.tap()
	_game.advance(1000)
	_panels.open("achieve")
	var awards := _panels.page as CollectionPage
	awards.ready_button.pressed.emit()
	_expect(awards.ready_only and awards.entries.has("taps_100"), "filter claimable awards")
	for id: String in awards.entries:
		_expect(not awards.entries[id].action.disabled, "every result can be claimed")
	var balance: int = _game.save.gtp
	_expect(awards.entries.taps_100.note.text.ends_with("+3 GTP"), "achievement payout preview")
	_press("taps_100")
	_expect(_game.save.gtp == balance + 3, "achievement grants displayed amount")
	_expect(not awards.entries.has("taps_100"), "remove claimed award from filtered list")
	awards.ready_button.pressed.emit()
	_expect(_game.save.achievements.taps_100.claimed, "achievement claim")
	_expect(_panels.page.entries.taps_100.action.disabled, "cannot claim twice")
	for index: int in CollectionPage.FILTERS.size():
		awards._filter(index)
		_expect(not awards.entries.is_empty(), "achievement filter %d" % index)
	_expect(awards.entries.session_taps_1k.heading.text == "???", "secret award")
	_panels.open("daily")
	balance = _game.save.gtp
	_expect(_panels.page.entries.taps_50.action.text == "+1 GTP", "mission payout preview")
	_press("taps_50")
	_expect(_game.save.gtp == balance + 1 and _game.save.sessionMissions.dailyClaimedGtp == 2,
		"mission grants displayed amount and consumes base points")
	_press("streak")
	_expect(_game.save.dailyStreak == 1 and _game.save.gtp == balance + 3, "streak day one grants 2")
	_expect(_panels.page.entries.streak.action.disabled, "no double claim")
	_panels.open("collection")
	var collection := _panels.page as CollectionPage
	collection._select("skins")
	_press("wood")
	_press("wood")
	_expect(_game.save.equippedSkinId == "wood", "skin purchase and equip")
	collection._select("outfits")
	_expect(collection.entries.size() == _game.catalog.SKINS.size() - _game.catalog.COLLECTION_SKINS.size() - SkinPerks.ACCESSORIES.size() + 44, "costumes only")
	_game.save.flushCount = 2
	_game.progress.sync(_game.now)
	collection._select("worlds")
	_press("office_toilet")
	_game.save.flushCount=1
	_expect(_game.save.currentWorldId == "office_toilet", "world switch")
	_game.save.journey.previewTier = "regular"
	_game.save.journey.previewRoll = 0
	_panels.open("boosts")
	var vault := _panels.page as ShopPage
	var inventory := _game.progress.inventory
	_expect(inventory.total("regular") == 2 and not vault.entries.has("regular"), "one row for earned and purchased chests")
	balance = _game.save.gtp
	_press("chest_regular")
	_expect(_game.save.gtp == balance + 18 and inventory.stock("regular") == 0
		and _game.save.inventoryChests.regular == 1, "earned chest grants reserved payout first")
	_expect(vault.entries.chest_regular.action.disabled, "second chest needs another key")
	var routes: Array[String] = []
	vault.navigate.connect(func(route: String) -> void: routes.append(route))
	_press("3")
	_expect(routes == ["chest_store"], "key shortcut targets store")
	vault._show_view("chest_store")
	_press("3")
	_expect(_game.save.inventoryKeys.regular == 1, "key purchased in store")
	vault.show_vault()
	_game.progress.inventory.rng.seed = 106
	_press("chest_regular")
	_expect(_game.save.inventoryChests.regular == 0 and _game.save.inventoryKeys.regular == 0, "chest and key consumed")


func _navigation_and_settings() -> void:
	for language: String in ["pl", "en"]:
		_game.act("language", language)
		for key: String in ["shop", "quick", "daily", "achieve", "collection", "flush", "boosts", "settings", "stats", "store", "inventory", "rewards", "more", "preferences", "audio", "display", "privacy", "save", "about"]:
			_panels.open(key)
			_panels.refresh()
			_expect(_panels.get_child_count() == 1 and _panels.page.tab == key, "one active page " + key)
			var missing := PackedStringArray()
			for child: Node in _panels.page.find_children("*", "Control", true, false):
				if child is Button or child is Label:
					if child.text.begins_with("P_"):
						missing.append(child.text)
			_expect(missing.is_empty(), language + " " + key + " missing " + ", ".join(missing))
	var previous: Variant = ProjectSettings.get_setting("application/config/build_code", null)
	ProjectSettings.set_setting("application/config/build_code", 987654)
	_panels.open("settings")
	ProjectSettings.set_setting("application/config/build_code", previous)
	var options := _panels.page as OptionsPage
	var version := str(ProjectSettings.get_setting("application/config/version"))
	_expect(options.entries.version.detail.text.ends_with(version + " (987654)"), "Android build code in settings")
	_press("reducedMotion")
	_expect(_game.save.settings.reducedMotion, "reduced motion preference")
	options._show("reset")
	_expect(_game.save.flushCount == 1, "reset requires confirmation")
	_game.modal_active = true
	options._confirm()
	_expect(_game.save.flushCount == 1 and options.prompt == "reset", "reject a hidden confirmation under a modal")
	_game.modal_active = false
	options._confirm()
	_expect(_game.save.flushCount == 0 and _game.save.settings.reducedMotion, "reset retains preferences")


func _expect_boost_icon(row: PanelEntry, kind: String) -> void:
	var icon := row.line.get_child(0) as TextureRect
	_expect(icon != null and icon.texture != null and icon.texture == BoostIcon.texture(kind),
		"boost icon " + kind + " " + row.heading.text)


func _boost_inventory() -> void:
	_game.save.gtp = 200
	for language: String in ["pl", "en"]:
		_game.act("language", language)
		_panels.open("store")
		var offers := _panels.page.entries
		for kind: String in ["tap", "production", "skip"]:
			_expect_boost_icon(offers[kind + "0"], kind)
		for i: int in 3:
			for kind: String in ["tap", "production"]:
				var title := offers[kind + str(i)].heading.text
				_expect(title.contains(_panels.tr("P_double_" + kind)) and title.contains(str([15, 30, 60][i])),
					"localized stock offer " + language + " " + kind + str(i))
		_expect(offers.tap2.get_index() < offers.production0.get_index()
				and offers.production2.get_index() < offers.skip3.get_index(), "independent groups " + language)
		_expect(not offers.has("timed0") and not offers.has("ad_pair"), "no combined offer " + language)
		for placement: String in ["ad_tap", "ad_x2"]:
			var offer := offers.tap0 if placement == "ad_tap" else offers.production0
			var claim := _panels.page._reward_buttons[placement]
			_expect(offer.is_ancestor_of(claim) and claim.accessibility_name.contains(offer.heading.text)
					and claim.text.contains(_panels.tr("V_left") % 5), "separate 15 min offer " + language + placement)
	for slot: String in ["tap1", "production1", "tap1", "production1"]:
		_press(slot)
	_expect(_game.save.gtp == 0 and _game.save.activeBoosts.is_empty(), "four purchases without activation")
	Journey.grant_item(_game.save, "timed0")
	Journey.grant_item(_game.save, "skip3")
	_panels.open("inventory")
	var bag := _panels.page
	_expect_boost_icon(bag.entries.tap0, "tap")
	_expect_boost_icon(bag.entries.production0, "production")
	_expect_boost_icon(bag.entries.skip3, "skip")
	_expect(not bag.entries.has("timed0") and bag.entries.tap1.get_index() < bag.entries.production0.get_index()
			and bag.entries.tap0.detail.text == bag.tr("V_units") % 1 and bag.entries.production0.detail.text == bag.tr("V_units") % 1,
			"pair shown in separate groups with separate quantities")
	_expect(bag.entries.production1.action.disabled and not bag.entries.tap1.action.disabled, "tap alone before first generator")
	_press("tap1")
	_game.economy.credit(Big.of(100))
	_expect(_game.act("buy", "plunger_intern"), "production can now run")
	_game.advance(1000)
	_panels.refresh()
	_expect(bag.entries.tap1.action.disabled and not bag.entries.production1.action.disabled, "only tap is occupied")
	_press("production1")
	_expect_boost_icon(bag.entries.active_0, "tap")
	_expect_boost_icon(bag.entries.active_1, "production")
	_expect(bag.entries.active_0.heading.text == bag.tr("P_double_tap") and bag.entries.active_0.note.text.ends_with("29:59"), "tap timer")
	_expect(bag.entries.active_1.heading.text == bag.tr("P_double_production") and bag.entries.active_1.note.text.ends_with("30:00"), "production timer")
	_expect(bag.entries.tap1.action.disabled and bag.entries.production1.action.disabled
			and bag.entries.tap0.action.disabled and bag.entries.production0.action.disabled, "no repeat activation across durations")
	Expansion.set_starter_boost(_game.save, _game.now, _game.now + 5_000)
	_game.advance(2_000)
	_panels.refresh()
	_expect(bag.entries.active_0.note.text == bag.tr("P_stock_paused") % "29:59"
			and bag.entries.active_1.note.text == bag.tr("P_stock_paused") % "30:00"
			and bag.entries.active_2.heading.text == bag.tr("P_double_tap")
			and bag.entries.active_3.heading.text == bag.tr("P_double_production")
			and bag.entries.active_2.note.text.ends_with("0:03") and bag.entries.active_3.note.text.ends_with("0:03"),
			"starter pauses both stock timers while displaying its own two effects")
	_game.advance(3_000)
	_panels.refresh()
	_expect(not bag.entries.has("active_2") and bag.entries.active_0.note.text == bag.tr("P_ends_in") % "29:59", "stock resumes at starter expiry")
	_game.advance(1_799_000)
	_panels.refresh()
	_expect(not bag.entries.tap1.action.disabled and bag.entries.production1.action.disabled and bag.entries.active_0.note.text.ends_with("0:01"), "tap expires independently")
	_game.advance(1000)
	_panels.refresh()
	_expect(not bag.entries.has("active_0") and not bag.entries.production1.action.disabled, "production expires independently")
	_game.save.journey.limits.tap_boost = Journey.LIMITS.tap_boost
	_panels.refresh()
	_expect(bag.entries.tap1.action.disabled and not bag.entries.production1.action.disabled, "tap limit allows production")
	_game.save.journey.limits.tap_boost = 1
	_game.save.journey.limits.boost = Journey.LIMITS.boost
	_panels.refresh()
	_expect(not bag.entries.tap1.action.disabled and bag.entries.production1.action.disabled
			and not bag.entries.tap0.action.disabled and bag.entries.production0.action.disabled, "production limit allows tap")
	_game.save.journey.limits.boost = 1
	_panels.refresh()
	_press("production0")
	_expect(not bag.entries.has("production0") and not bag.entries.tap0.action.disabled
			and not bag.entries.tap1.action.disabled and bag.entries.production1.action.disabled, "use the production half first")
	_press("tap0")
	_expect(not bag.entries.has("tap0") and bag.entries.tap1.action.disabled and bag.entries.production1.action.disabled,
			"each half used once")
	if _game.platform.premium():
		_panels.open("store")
		var rewards := _panels.page._reward_buttons
		for i: int in 5:
			rewards.ad_tap.pressed.emit()
		_expect(rewards.ad_tap.disabled and rewards.ad_tap.text == _panels.tr("V_tomorrow")
				and not rewards.ad_x2.disabled and rewards.ad_x2.text.contains(_panels.tr("V_left") % 5),
				"claiming five tap items leaves all production claims")
		rewards.ad_x2.pressed.emit()
		_expect(_game.progress.journey.units("tap", 0) == 5 and _game.progress.journey.units("production", 0) == 1
				and rewards.ad_x2.text.contains(_panels.tr("V_left") % 4), "each claim button grants its own item")
