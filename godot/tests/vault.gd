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
			var options := inv.preview(tier)
			_check(options.size() == 3, "three options when stock permits")
			for id: String in options:
				_check(id not in save.vault.owned and options.count(id) == 1, "unique unowned " + id)
				_check(not tr("VAULT_" + id).begins_with("VAULT_"), "localized " + id)
			var before: Dictionary = save.vault.duplicate(true)
			_check(not inv.open_vault("missing") and save.vault == before, "invalid choice atomic")
			if save.inventoryKeys[tier] == 0:
				save.gtp = 0
				_check(not inv.buy(inv.key_offer(tier)) and not inv.open_vault(tier), "insufficient funds")
				save.gtp = balance
				_check(inv.buy(inv.key_offer(tier)), "earned key purchased")
				balance = save.gtp
			_check(inv.can_buy(inv.key_offer(tier)), "spare key available")
			save.activeEvent = {}
			_check(not inv.open_vault(tier), "event prevents opening")
			save.activeEvent = null
			_check(inv.open_vault(tier), "draw one decoration")
			var item: String = inv.last_reward.item
			_check(item in options and save.vault.owned.count(item) == 1, "unique draw " + item)
			_check(inv.stock(tier) == count - index - 1 and save.vault.equipped == before.equipped, "no auto-equip")
			_check(inv.equip(item) and save.vault.equipped[tier] == item and inv.equip(item), "toggle " + item)
			_check(not inv.purchase(item), "no buying owned item")
			_check(ChestInventory.valid(save.vault), "valid purchase " + item)
		_check(inv.stock(tier) == 0 and inv.can_buy(inv.key_offer(tier)), "key without chest")
	_check(save.vault.owned.size() == 22, "12 basic, 6 silver, 4 gold")
	_check(save.vault.declined.size() == 9, "each missed item remains discoverable")
	var selected: Array = save.vault.declined.duplicate()
	for id: String in selected:
		var before: int = save.gtp
		_check(inv.purchase(id) and not inv.purchase(id), "declined item offered once")
		_check(before - save.gtp == ChestInventory.price(id), "direct price")
	_check(save.vault.owned.size() == 31 and save.vault.declined.is_empty(), "complete collection")


func _last_item() -> void:
	var save := SaveSchema.fresh(NOW)
	for i: int in 12:
		ChestInventory.grant(save, i, 3)
	save.gtp = 10000
	var inv := _inventory(save)
	for i: int in 5:
		_check(inv.open_vault("regular"), "use milestone key")
		for id: String in save.vault.declined.duplicate():
			_check(inv.purchase(id), "accelerate collection")
	var last := inv.preview("regular")
	_check(last.size() == 1 and inv.stock("regular") == 1, "only one remaining option")
	_check(inv.buy(inv.key_offer("regular")) and inv.open_vault("regular"), "obtain last item")
	_check(inv.complete("regular") and inv.preview("regular").is_empty(), "complete collection")
	_check(inv.stock("regular") == 0 and inv.can_buy(inv.key_offer("regular")), "store independent of decoration stock")


func _durability() -> void:
	var save := SaveSchema.fresh(NOW)
	ChestInventory.grant(save, 0, 2)
	ChestInventory.grant(save, 1, 2)
	var inv := _inventory(save)
	var first := inv.preview("regular")
	_check(inv.open_vault("regular"), "first draw")
	var second := inv.preview("regular")
	_check(second != first and second[0] not in first, "cycle through unseen prizes")
	var copy := SaveMigration.decode(JSON.parse_string(JSON.stringify(save)), NOW)
	_check(not copy.is_empty(), "restore JSON")
	if copy.is_empty():
		return
	var restored := _inventory(copy)
	_check(restored.preview("regular") == second, "deterministic preview across restarts")
	_check(copy.vault.equipped == save.vault.equipped, "equipped IDs restored")
	ChestInventory.grant(copy, 0, 2)
	_check(restored.stock("regular") == 1 and copy.inventoryKeys.regular == 0, "no regrant after restart")
	for key: String in ["owned", "declined", "spent", "equipped", "stars", "bankMinutes", "bankBoost"]:
		var corrupt := copy.duplicate(true)
		match key:
			"owned": corrupt.vault.owned.append(inv.last_reward.item)
			"declined": corrupt.vault.declined.append("fake")
			"spent": corrupt.vault.spent.regular = 1.5
			"equipped": corrupt.vault.equipped.golden = inv.last_reward.item
			"stars": corrupt.vault.stars[0] = 4
			"bankMinutes": corrupt.vault.bankMinutes = -60
			"bankBoost": corrupt.vault.bankBoost = "invalid"
		_check(SaveMigration.decode(corrupt, NOW).is_empty(), "reject corrupt " + key)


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


func _settle() -> void:
	for i: int in 5:
		await process_frame


func _capture(label: String) -> void:
	if output.is_empty():
		return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	_check(image.save_png(output.path_join(label + ".png")) == OK, "capture " + label)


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
	var options := game.progress.inventory.preview("regular")
	var open := page.entries.regular.action
	_check(open != null and not open.disabled, label + "enabled random draw")
	_check(page.find_child("Choose_*", true, false) == null, label + "no item selection")
	_check(not page.entries.has("3") and not page.entries.has("0"), label + "first key already supplied")
	_check(page.scroller.size.x + 1 >= page.body.size.x, label + "all chest controls fit")
	for node: Node in page.find_children("*", "", true, false):
		if node is Label or node is Button:
			_check(not node.text.begins_with("VAULT_"), "translation " + node.text)
	await _capture(label + "chests")
	if open:
		open.pressed.emit()
		await _settle()
		var drawn: String = game.progress.last_chest.item
		_check(drawn in options and drawn in game.save.vault.owned and game.save.vault.equipped.regular == "", label + "draw without equipping")
		options.erase(drawn)
		_check(game.save.vault.declined == options, label + "only undrawn items are purchasable")
		var reveal := app.dialogs.reveal
		_check(reveal != null, label + "real reveal")
		if reveal:
			if not reveal.result_shown():
				reveal.skip_or_finish()
			await _settle()
			_check(reveal.summary.text == tr("VAULT_" + drawn), label + "reveal matches actual draw")
			await _capture(label + "reveal")
			reveal.skip_or_finish()
			await _settle()
		app.navigate("decor")
		await _settle()
		page = app.panels.page as ShopPage
		_check(page.shelf == "decor", label + "decor navigation")
		_check(page.scroller.size.x + 1 >= page.body.size.x, label + "decor fits")
		await _capture(label + "decor")
		var item := page.entries["decor_" + options[1]].action
		item.pressed.emit()
		_check(game.save.vault.declined.has(options[1]), label + "price confirmation")
		item.pressed.emit()
		_check(game.save.vault.equipped.regular == options[1], label + "direct buy equipped")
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
	_last_item()
	_durability()
	_legacy()
	_pool()
	_capacity()
	print("Vault checks: ", checks, ", failures: ", failures)
	quit(1 if failures else 0)
