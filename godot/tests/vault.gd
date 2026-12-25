extends SceneTree
## Campaign milestones, drop tables, inventory migration and rendered UI.
const NOW := 1797249600000

var failures := 0
var checks := 0
var output := ""
var catalog := GameCatalog.load_data()


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("Vault: ", label)


func _inventory(save: Dictionary) -> ChestInventory:
	var eco := Economy.new(save, catalog)
	var progress := Progression.new(save, catalog, eco)
	return progress.inventory


func _grants() -> void:
	var save := SaveSchema.fresh(NOW)
	var inv := _inventory(save)
	save.gtp = 10000
	var other := SaveSchema.fresh(NOW)
	other.gtp = 10000
	var shop := _inventory(other)
	var balance: int = other.gtp
	for offer: int in catalog.CHEST_SHOP_OFFERS.size():
		var item: Dictionary = catalog.CHEST_SHOP_OFFERS[offer]
		_check(shop.buy(offer) and shop.buy(offer), "repeat independent purchases")
		balance -= 2 * int(item.gtpCost)
	_check(other.gtp == balance and not shop.buy(-1) and not shop.buy(6), "exact purchase total")
	var restored := SaveMigration.decode(JSON.parse_string(JSON.stringify(other)), NOW)
	for tier: String in ChestInventory.TIERS:
		_check(restored.inventoryChests[tier] == 2 and restored.inventoryKeys[tier] == 2, "purchased pairs persist")
	other.inventoryChests.regular = ChestInventory.MAX_COUNTER
	_check(not shop.buy(0) and other.gtp == balance, "reject overflow without charge")
	ChestInventory.grant(save, 0, 1)
	_check(inv.stock("regular") == 0, "needs two goals")
	ChestInventory.grant(save, 0, 2)
	ChestInventory.grant(save, 0, 2)
	_check(inv.stock("regular") == 1 and save.inventoryKeys.regular == 1, "first free key once")
	ChestInventory.grant(save, 1, 3)
	ChestInventory.grant(save, 2, 3)
	ChestInventory.grant(save, 3, 3)
	_check(inv.stock("golden") == 0 and inv.stock("silver") == 1, "one chapter required")
	ChestInventory.grant(save, 0, 3)
	_check(inv.stock("golden") == 1 and inv.stock("silver") == 2, "complete a chapter out of order")
	for i: int in 12:
		for score: int in [2, 3, 3]:
			ChestInventory.grant(save, i, score)
	_check(save.inventoryKeys == {"regular":5,"silver":3,"golden":2}, "all free key milestones")
	for tier: String in ChestInventory.TIERS:
		var count: int = {"regular": 12, "silver": 6, "golden": 4}[tier]
		_check(inv.stock(tier) == count, "all grants exactly once " + tier)
		for index: int in count:
			var before := save.duplicate(true)
			_check(not inv.open("missing") and save == before, "invalid tier atomic")
			if save.inventoryKeys[tier] == 0:
				save.gtp = 0
				_check(not inv.buy(inv.key_offer(tier)) and not inv.open(tier), "insufficient funds")
				save.gtp = balance
				_check(inv.buy(inv.key_offer(tier)), "earned key purchased")
				balance = save.gtp
			_check(inv.can_buy(inv.key_offer(tier)), "spare key available")
			var keys: int = save.inventoryKeys[tier]
			save.journey.previewTier = tier
			save.journey.previewRoll = 0
			save.activeEvent = {"type": "golden_poop"}
			_check(inv.open(tier) and inv.last_reward == inv.odds(tier)[0], "earned draw during event " + tier)
			save.activeEvent = null
			_check(inv.stock(tier) == count - index - 1 and save.inventoryKeys[tier] == keys - 1, "one pair consumed")
			_check(ChestInventory.valid(save.vault), "room spending independent of decorations")
		_check(inv.total(tier) == 0 and inv.can_buy(inv.key_offer(tier)), "key without chest")
	_check(save.vault.owned.is_empty() and save.vault.declined.is_empty()
		and save.vault.equipped == ChestInventory.fresh().equipped, "no decorations or equipment")


func _source_parity() -> void:
	# Reserve each row and use the same seed for a cosmetic's item selection.
	for tier: String in ChestInventory.TIERS:
		for index: int in ChestDrops.RULES.data[tier].size():
			var earned := SaveSchema.fresh(NOW)
			for i: int in 3:
				ChestInventory.grant(earned, i, 3)
			earned.inventoryKeys[tier] = 1
			earned.journey.previewTier = tier
			earned.journey.previewRoll = index
			var purchased := earned.duplicate(true)
			purchased.vault = ChestInventory.fresh()
			purchased.inventoryChests[tier] = 1
			var room := _inventory(earned)
			var shop := _inventory(purchased)
			room.rng.seed = 34
			shop.rng.seed = 34
			var enabled: bool = room.odds(tier)[index].weight > 0
			var label := "%s row %d" % [tier, index]
			_check(room.open(tier) == enabled and shop.open(tier) == enabled, label + " same eligibility")
			_check(room.last_reward == shop.last_reward and earned.inventoryKeys == purchased.inventoryKeys
				and earned.wardrobePurchases == purchased.wardrobePurchases and earned.gtp == purchased.gtp
				and earned.journey.stock == purchased.journey.stock, label + " same receipt and payout")
			_check(earned.vault.owned.is_empty() and earned.wardrobe == purchased.wardrobe, label + " no room prize")


func _durability(version: int) -> void:
	# A legacy player opened one room chest, bought a missed decoration
	# and still has one earned and one purchased chest of the same tier.
	var save := SaveSchema.fresh(NOW)
	save.schemaVersion = version
	if version == 4:
		save.vault.stars.resize(12)
	save.vault.erase("rewardVersion")
	save.vault.stars[0] = 2
	save.vault.stars[1] = 2
	save.vault.spent.regular = 1
	save.vault.owned = ["lamp_amber", "fern_jade"]
	save.vault.declined = ["mat_sky"]
	save.vault.equipped.regular = "fern_jade"
	save.inventoryKeys.regular = 2
	save.inventoryChests.regular = 1
	var copy := SaveMigration.decode(JSON.parse_string(JSON.stringify(save)), NOW)
	_check(not copy.is_empty(), "restore v%d room and inventory chests" % version)
	if copy.is_empty():
		return
	var restored := _inventory(copy)
	ChestInventory.grant(copy, 0, 2)
	ChestInventory.grant(copy, 1, 2)
	_check(copy.vault.rewardVersion == 1 and restored.stock("regular") == 1 and restored.total("regular") == 2
		and copy.inventoryKeys.regular == 2 and restored.surplus("regular") == 0, "no regrant or spare key after restart")
	for key: String in ["owned", "declined", "spent", "equipped", "stars", "bankMinutes", "bankBoost"]:
		var corrupt := copy.duplicate(true)
		match key:
			"owned": corrupt.vault.owned.append("lamp_amber")
			"declined": corrupt.vault.declined.append("fake")
			"spent": corrupt.vault.spent.regular = 1.5
			"equipped": corrupt.vault.equipped.golden = "lamp_amber"
			"stars": corrupt.vault.stars[0] = 4
			"bankMinutes": corrupt.vault.bankMinutes = -60
			"bankBoost": corrupt.vault.bankBoost = "invalid"
		_check(SaveMigration.decode(corrupt, NOW).is_empty(), "reject corrupt " + key)
	copy.journey.previewTier = "regular"
	copy.journey.previewRoll = 0
	_check(restored.open("regular") and restored.last_reward == restored.odds("regular")[0], "legacy room uses reward table")
	var again := SaveMigration.decode(JSON.parse_string(JSON.stringify(copy)), NOW)
	_check(not again.is_empty(), "restore after spending legacy room chest")
	if again.is_empty():
		return
	ChestInventory.grant(again, 1, 2)
	_check(_inventory(again).stock("regular") == 0 and again.inventoryKeys.regular == 1
		and again.inventoryChests.regular == 1, "only purchased pair remains after round trip")
	_check(again.vault.owned == save.vault.owned and again.vault.declined == save.vault.declined
		and again.vault.equipped == save.vault.equipped, "legacy decorations stay archived unchanged")


func _completed_legacy_pool() -> void:
	var save := SaveSchema.fresh(NOW)
	save.vault.erase("rewardVersion")
	for i: int in 6:
		ChestInventory.grant(save, i, 2)
	save.vault.owned = ChestInventory.RULES.data.items.regular.duplicate()
	save.vault.spent.regular = 5
	var old := save.duplicate(true)
	var restored := SaveMigration.decode(save, NOW)
	_check(not restored.is_empty() and save == old, "migrate completed pool without mutating input")
	if restored.is_empty():
		return
	var inv := _inventory(restored)
	_check(inv.total("regular") == 0, "do not reissue a chest the old pool had closed")
	ChestInventory.grant(restored, 6, 2)
	_check(inv.total("regular") == 1, "new milestone grants a chest despite old full collection")
	restored.vault.rewardVersion = 2
	_check(SaveMigration.decode(restored, NOW).is_empty(), "reject unknown room reward version")
	save.vault.owned.clear()
	_check(SaveMigration.decode(save, NOW).is_empty(), "spent legacy chest requires legacy unlock")


func _legacy() -> void:
	var original := SaveSchema.fresh(NOW)
	original.schemaVersion = 3
	for key: String in SaveSchema.V4_FIELDS:
		original.erase(key)
	original.inventoryChests.regular = 1
	original.inventoryKeys.regular = 2
	var save := SaveMigration.decode(original, NOW)
	_check(not save.is_empty(), "v3 inventory import")
	if save.is_empty():
		return
	var inv := _inventory(save)
	_check(inv.exchange("regular") and not inv.exchange("regular"), "only spare keys exchangeable")
	_check(save.gtp == 35 and save.inventoryKeys.regular == 1, "refund legacy cost")
	save.vault.bankMinutes = 10
	save.vault.bankBoost = 15
	save.journey.erase("previewVersion")
	save.journey.previewTier = "regular"
	save.journey.previewRoll = 6
	save.journey.limits.chest_repeat = 1
	var restored := SaveMigration.decode(JSON.parse_string(JSON.stringify(save)), NOW)
	_check(not restored.is_empty(), "banked minutes persisted")
	if restored.is_empty(): return
	_check(restored.journey.previewTier == "" and not restored.journey.limits.has("chest_repeat")
		and restored.inventoryChests.regular == 1 and restored.inventoryKeys.regular == 1, "refund legacy reroll")
	var loaded := _inventory(restored)
	_check(not loaded.claim({"pps":Big.new()}, NOW), "zero claim blocked")
	var live := {"pps":Big.of(3)}
	_check(loaded.claim(live, NOW) and not loaded.claim(live, NOW), "redeem once after restart")
	_check(Big.of(restored.currentPP).cmp(1800) == 0 and restored.activeBoosts.size() == 1, "honor banked awards")
	loaded.reroll("regular")
	var index: int = restored.journey.previewRoll
	var copy := SaveMigration.decode(JSON.parse_string(JSON.stringify(restored)), NOW)
	_check(copy.journey.previewTier == "regular" and copy.journey.previewRoll == index, "current preview persists")
	copy.journey.previewRoll = 13
	_check(SaveMigration.decode(copy, NOW).is_empty(), "reject impossible reward")


func _pool() -> void:
	var save := SaveSchema.fresh(NOW)
	var eco := Economy.new(save, catalog)
	var progress := Progression.new(save, catalog, eco)
	var inv := progress.inventory
	save.gtp = 10000
	save.inventoryKeys.silver = 50
	save.inventoryChests.silver = 50
	var original: Array = save.wardrobe.duplicate()
	for index: int in 4:
		var rarity: String = ["common", "rare", "epic", "legendary"][index]
		var pool := ChestDrops.pool(rarity)
		_check(pool.size() == [24, 12, 6, 3][index], "pool size " + rarity)
		for id: String in pool:
			_check(WardrobeCatalog.items()[id].rarity == rarity, "catalog rarity " + id)
			_check(not progress.act("buy_skin", id, NOW, {}) and save.gtp == 10000, "no GTP route " + id)
			save.journey.previewTier = "silver"
			save.journey.previewRoll = index + 10
			_check(inv.open("silver") and inv.last_reward.item in pool, "cosmetic from " + rarity)
			_check(save.wardrobePurchases.count(inv.last_reward.item) == 1 and save.wardrobe == original,
				"no duplicate or automatic equip")
		for tier: String in ChestInventory.TIERS:
			var row := inv.odds(tier)[index + 10]
			_check(row.kind == "boost" and row.fallback and row.count == 1 and row.boost == "production"
				and row.minutes == {"regular":15, "silver":30, "golden":60}[tier], "complete pool " + tier)
		save.journey.previewTier = "silver"
		save.journey.previewRoll = index + 10
		_check(inv.open("silver") and save.journey.stock.production1 == index + 1, "one fallback unit")
	var restored := SaveMigration.decode(JSON.parse_string(JSON.stringify(save)), NOW)
	_check(restored.wardrobePurchases == save.wardrobePurchases and restored.wardrobePurchases.size() == 45,
		"keep earlier purchases and chest-only items")
	for id: String in WardrobeCatalog.COSMIC + WardrobeCatalog.ABYSS + ["s51", "a33"]:
		_check(not ChestDrops.contains(id), "exclude special unlock " + id)


func _capacity() -> void:
	for index: int in [0, 1, 4, 5, 9]:
		var save := SaveSchema.fresh(NOW)
		var inv := _inventory(save)
		save.inventoryKeys.regular = 1
		save.inventoryChests.regular = 1
		save.journey.previewTier = "regular"
		save.journey.previewRoll = index
		match index:
			0: save.gtp = ChestInventory.MAX_COUNTER
			1: save.journey.flows.chest = Expansion.MAX_JOURNEY_COUNTER
			4: save.cloudEarned = ChestInventory.MAX_COUNTER
			5: save.journey.stock.tap0 = ChestInventory.MAX_COUNTER - 1
			9: save.inventoryKeys.silver = ChestInventory.MAX_COUNTER
		var before := save.duplicate(true)
		_check(not inv.open("regular") and save == before, "full destination preserves pair and preview")
		ChestInventory.grant(save, 0, 2)
		before = save.duplicate(true)
		_check(not inv.open("regular") and save == before and inv.stock("regular") == 1,
			"full destination preserves earned chest, keys, purchased chest and preview")


func _settle() -> void:
	for i: int in 5:
		await process_frame


func _capture(label: String) -> void:
	if output.is_empty():
		return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	_check(image.save_png(output.path_join(label + ".png")) == OK, "capture " + label)


func _tap(point: Vector2) -> void:
	var position := root.get_final_transform() * point
	for down: bool in [true, false]:
		var touch := InputEventScreenTouch.new()
		touch.position = position
		touch.pressed = down
		Input.parse_input_event(touch)
		await process_frame
	await _settle()


func _tap_open(app: GameRoot, tier: String) -> void:
	var page := app.panels.page as ShopPage
	var save := app.game.save
	var inventory := app.game.progress.inventory
	var stock := inventory.stock(tier)
	var count: int = save.inventoryChests[tier]
	var keys: int = save.inventoryKeys[tier]
	var balance: int = save.gtp
	var label := tier + (" earned" if stock > 0 else " purchased")
	var row: PanelEntry = page.entries["chest_" + tier]
	_check(not page.entries.has(tier) and row.detail.text == tr("P_stock") % [stock + count, keys],
		label + " single combined row")
	page.scroller.ensure_control_visible(row.action)
	await _settle()
	await _tap(row.action.get_global_rect().get_center())
	var view := app.dialogs.reveal
	_check(view and view.chest and view.is_processing() and not view.result_shown(), label + " one tap starts the reel")
	if not view or not view.chest:
		return
	var reel := view.chest
	await _tap(reel.get_global_rect().get_center())
	_check(not view.result_shown() and view.is_processing(), label + " extra tap does not skip")
	view.seek(3.0)
	_check(not view.result_shown() and reel._strip.size() > reel.STOP
		and reel._strip[reel.STOP] == reel._prize, label + " committed card")
	await _tap(reel.skip.get_global_rect().get_center())
	_check(app.dialogs.reveal == view and view.result_shown(), label + " skip reveals without dismissing")
	var payout: int = inventory.odds(tier)[0].gtp
	_check(inventory.last_reward == inventory.odds(tier)[0] and save.gtp == balance + payout
		and view.summary.text == "+%d GTP" % payout, label + " reward table and receipt")
	view.skip_or_finish()
	await _settle()
	_check(save.inventoryKeys[tier] == keys - 1 and inventory.stock(tier) == maxi(0, stock - 1)
		and save.inventoryChests[tier] == count - int(stock == 0), label + " one pair consumed, earned first")


func _touch_chests() -> void:
	var app := (load("res://main/main.tscn") as PackedScene).instantiate() as GameRoot
	var path := "user://vault-touch-%d-%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	app.storage_path = path
	root.size = Vector2i(404, 840)
	root.add_child(app)
	app.clock.stop()
	app.dialogs._ack("skip")
	app.game.act("setting", "reducedMotion", 0)
	var save := app.game.save
	var inventory := app.game.progress.inventory
	for i: int in 3:
		ChestInventory.grant(save, i, 3)
	for tier: String in ChestInventory.TIERS:
		save.inventoryChests[tier] = 1
		save.inventoryKeys[tier] = inventory.total(tier)
		for _index: int in inventory.total(tier):
			save.journey.previewTier = tier
			save.journey.previewRoll = 0
			app.navigate("chests")
			await _settle()
			await _tap_open(app, tier)
		_check(inventory.total(tier) == 0 and save.inventoryKeys[tier] == 0, "exhaust both sources " + tier)
	_check(save.vault.owned.is_empty() and save.vault.equipped == ChestInventory.fresh().equipped,
		"opening through the UI grants no room equipment")
	app.queue_free()
	await _settle()
	for suffix: String in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))


func _screen(width: int, locale: String) -> void:
	var app := (load("res://main/main.tscn") as PackedScene).instantiate() as GameRoot
	var path := "user://vault-%d-%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	app.storage_path = path
	root.size = Vector2i(width, 568 if width == 320 else 800)
	root.add_child(app)
	app.clock.stop()
	app.dialogs._ack("skip")
	var game := app.game
	game.act("language", locale)
	game.act("setting", "reducedMotion", int(width == 320))
	game.save.gtp = 5000
	for i: int in 3:
		ChestInventory.grant(game.save, i, 3)
	app.navigate("chests")
	await _settle()
	var page := app.panels.page as ShopPage
	var label := "%s-%d-" % [locale, width]
	_check(page.shelf == "chests" and page.entries.has("5"), label + "key for earned gold chest")
	var open := page.entries.chest_regular.action
	_check(open != null and not open.disabled, label + "enabled random draw")
	_check(page.find_child("Choose_*", true, false) == null and page.find_child("VaultTab_decor", true, false) == null,
		label + "no decoration selection or tab")
	var room_odds := {}
	for tier: String in ChestInventory.TIERS:
		_check(not page.entries.has(tier) and page.entries.has("chest_" + tier), label + "single row " + tier)
		room_odds[tier] = page.odds_labels[tier].text
	_check(not page.entries.has("3") and not page.entries.has("0"), label + "first key already supplied")
	_check(page.scroller.size.x + 1 >= page.body.size.x, label + "all chest controls fit")
	for node: Node in page.find_children("*", "", true, false):
		if node is Label or node is Button:
			_check(not node.text.begins_with("VAULT_"), "translation " + node.text)
	await _capture(label + "chests")
	if open:
		game.save.journey.previewTier = "regular"
		game.save.journey.previewRoll = 0
		open.pressed.emit()
		await _settle()
		var reveal := app.dialogs.reveal
		_check(reveal and reveal.chest and reveal.result_shown() == (width == 320), label + "earned reveal respects reduced motion")
		if reveal:
			if not reveal.result_shown():
				reveal.skip_or_finish()
			await _settle()
			_check(reveal.summary.text == "+18 GTP" and game.save.inventoryKeys.regular == 1
				and game.progress.inventory.stock("regular") == 2, label + "earned payout and key charge")
			await _capture(label + "reveal")
			reveal.skip_or_finish()
			await _settle()
	app.navigate("chest_store")
	await _settle()
	page = app.panels.page as ShopPage
	_check(page.scroller.size.x + 1 >= page.body.size.x, label + "store fits")
	var toggle := page.find_child("Odds_regular", true, false) as Button
	toggle.pressed.emit()
	await _settle()
	var shown := page.odds_labels.regular.text
	_check(page.scroller.size.x + 1 >= page.body.size.x and shown.contains(tr("VAULT_jackpot")), label + "localized odds fit")
	var revised := {"regular": [18, 30, 45], "silver": [45, 75, 115], "golden": [110, 180, 280]}
	for tier: String in revised:
		_check(page.odds_labels[tier].text == room_odds[tier], label + tier + " room and store odds match")
		var lines := page.odds_labels[tier].text.split("\n")
		for i: int in 3:
			var expected := "%d%%\t%d GTP" % [[20, 25, 12][i], revised[tier][i]]
			_check(lines[i] == expected, label + tier + " shop displays " + expected)
	var items := page.find_child("Pool_regular", true, false) as Button
	items.pressed.emit()
	await _settle()
	var found := false
	for node: Label in items.get_parent().find_children("*", "Label", true, false):
		if node.is_visible_in_tree() and node.text.contains(tr(WardrobeCatalog.items().s02.name)):
			found = true
	_check(found and page.scroller.size.x + 1 >= page.body.size.x, label + "eligible items fit and display localized names")
	toggle.pressed.emit()
	var before: int = game.save.gtp
	for i: int in [5,5,0,0]:
		var buy := page.entries[str(i)].action
		_check(not buy.disabled, label + "independent purchase")
		buy.pressed.emit()
		await _settle()
	_check(game.save.inventoryKeys.golden == 2 and game.save.inventoryChests.regular == 2 and game.save.gtp == before - 456, label + "repeat purchases debit exactly")
	await _capture(label + "store")
	app.navigate("chests")
	await _settle()
	page = app.panels.page as ShopPage
	_check(page.odds_labels.regular.text == shown, label + "store and inventory show the same odds")
	app.queue_free()
	await _settle()
	for suffix: String in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if "--capture" in args and DisplayServer.get_name() != "headless":
		output = args[args.find("--capture") + 1]
		DirAccess.make_dir_recursive_absolute(output)
	for locale: String in ["en", "pl"]:
		TranslationServer.set_locale(locale)
		_grants()
		await _screen(320, locale)
		await _screen(1280, locale)
	await _touch_chests()
	_source_parity()
	_durability(4)
	_durability(5)
	_completed_legacy_pool()
	_legacy()
	_pool()
	_capacity()
	print("Vault checks: ", checks, ", failures: ", failures)
	quit(1 if failures else 0)
