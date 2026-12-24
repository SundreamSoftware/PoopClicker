extends SceneTree
## Exercise the same controls on phone and desktop, with an isolated save.
## Run with -- --capture /path/to/dir on a display to record the tested pages.

var app: GameRoot
var game: GameSession
var path: String
var tag: String
var output := ""
var checks := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("Campaign UI ", tag, " ", label)


func _settle() -> void:
	for frame: int in 4:
		await process_frame


func _capture(label: String) -> void:
	if output.is_empty():
		return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	_check(image.get_size() == root.size, label + " viewport")
	_check(image.save_png(output.path_join(tag + "-" + label + ".png")) == OK, "capture " + label)


func _press(btn: Button, label: String) -> void:
	var visible := is_instance_valid(btn) and btn.is_visible_in_tree() and not btn.disabled
	_check(visible, "button " + label)
	if not visible:
		return
	var page := app.panels.page
	if page and page.scroller.is_ancestor_of(btn):
		page.scroller.ensure_control_visible(btn)
		await _settle()
		_check(page.scroller.get_global_rect().has_point(btn.get_global_rect().get_center()), "scroll " + label)
	btn.pressed.emit()
	await _settle()


func _caption(key: String) -> Button:
	var value := tr(key)
	for child: Node in app.panels.page.find_children("*", "Button", true, false):
		if child is Button and child.text == value:
			return child
	return null


func _rooms() -> void:
	if not app.dashboard.visible:
		await _press(app.buttons.play, "return to play")
	await _press(app.buttons.rewards, "open rewards")
	await _press(app.panels.page.entries.rooms.action, "open tasks")
	_check(app.tab == "rooms" and app.panels.page is RoomPage, "rooms route")


func _purchase() -> void:
	game.economy.credit(Big.of(26000))
	game.advance(500)
	await _rooms()
	var page := app.panels.page as RoomPage
	_check(page.entries.task0.heading.text == tr("ROOM_01_1") and tr("ROOM_01_1") != "ROOM_01_1", "task translated")
	_check(page.entries.intro.heading.text == tr("Grimy Bathroom"), "first room")
	await _capture("goals")
	await _press(page.entries.task0.action, "lever target")
	var shop := app.panels.page as ShopPage
	_check(app.tab == "shop" and root.gui_get_focus_owner() == shop.entries.plunger_intern.action, "focus intern")
	await _press(shop.tab_buttons[1], "ten levels")
	await _press(shop.entries.plunger_intern.action, "buy intern")
	_check(game.economy.level("plunger_intern") == 10, "level ten")
	await _press(shop.tab_buttons[0], "one level")
	await _rooms()
	await _press(app.panels.page.entries.task1.action, "next generator")
	shop = app.panels.page as ShopPage
	_check(root.gui_get_focus_owner() == shop.entries.fiber_farmer.action, "focus farmer")
	await _press(shop.entries.fiber_farmer.action, "buy farmer")
	await _press(shop.entries.bathroom_bard.action, "buy bard")
	_check(game.progress.rooms.status().repaired and game.progress.rooms.parts() == 1, "room repaired")
	await _press(app.buttons.play, "play")
	_check(game.progress.spawn_event("golden_poop", game.now), "spawn")
	game.advance(700)
	await _settle()
	await _press_target()
	_check(app.dashboard.field.location.text == tr("U_HOME_EMERALD"), "complete home painting")
	_check(not app.dashboard.field.decor.visible, "first room has no floating decorations")
	await _capture("repaired")
	await _rooms()
	_check(app.panels.page.entries.task2.action.disabled, "three completed objectives")
	_check(game.progress.inventory.stock("regular") == 1 and game.save.inventoryKeys.regular == 1, "one free pair")
	await _press(_caption("MAP_map"), "map")
	_check(app.tab == "collection" and (app.panels.page as CollectionPage).area == "worlds", "worlds route")
	_check(app.panels.page.entries.office_toilet.action.disabled, "next locked before flush")
	_check(app.panels.page.entries.home_bathroom.heading.text == tr("U_HOME_EMERALD"), "map matches home painting")
	app.notice.clear()
	await _capture("map")
	await _worlds()
	await _press(app.panels.page.entries.home_bathroom.action, "current room opens tasks")


func _worlds() -> void:
	var page := app.panels.page as CollectionPage
	var route := game.progress.rooms.route
	_check(page.body.get_child_count() == route.size() + 1, "one ungrouped list with a single teaser")
	_check(route[0].id == "home_bathroom" and route.back().id == "omni_throne", "home to royal")
	for i: int in route.size():
		var world: Dictionary = route[i]
		var row := page.entries[String(world.id)]
		_check(row.get_index() == i, "toilet order " + world.id)
		_check(row.action.disabled == (i > 0), "only home is accessible before flushing " + world.id)
		if i > 0:
			_check(row.note.text == tr("MAP_after") % [0, world.unlockFlushCount] and not row.detail.visible,
					"flush count is the only requirement " + world.id)
	var soon := page.entries.coming_soon
	_check(soon.get_index() == route.size() and soon.heading.text == "Coming soon", "last tile")
	_check(soon.find_children("*", "Button", true, false).is_empty(), "no teaser action")
	page.scroller.ensure_control_visible(soon)
	await _settle()
	_check(page.scroller.get_global_rect().encloses(soon.get_global_rect()), "teaser reachable")
	await _capture("map-end")


func _press_target() -> void:
	var target := app.dashboard.field.targets[0]
	_check(target.is_visible_in_tree(), "single target")
	target.pressed.emit()
	await _settle()
	_check(game.progress.rooms.status().complete and not target.visible, "single catch completes room")


func _vault() -> void:
	await _press(_caption("VAULT_collection"), "chest shortcut")
	var shop := app.panels.page as ShopPage
	_check(shop and shop.shelf == "chests", "chests route")
	var options := game.progress.inventory.preview("regular")
	_check(options.size() == 3, "three possible decorations")
	await _capture("chests")
	await _press(shop.entries.regular.action, "open room chest")
	_check(app.dialogs.visible and app.dialogs.kind == "sequence", "reveal")
	var id: String = game.progress.last_chest.item
	_check(id in options and id in game.save.vault.owned and game.save.inventoryKeys.regular == 0, "room chest draw")
	_check(game.save.vault.equipped.regular == "" and game.save.vault.declined.size() == 2, "collection without auto-equip")
	await _capture("reward")
	if app.dialogs.reveal:
		_check(app.dialogs.reveal.footer.text == tr("VAULT_home"), "vault explains decoration visibility")
		await _press(app.dialogs.reveal.action, "close reveal")
	_check(not app.dialogs.visible and game.progress.inventory.stock("regular") == 0, "pair consumed")
	await _press(shop.find_child("VaultTab_decor", true, false) as Button, "decor")
	_check(shop.shelf == "decor", "decor route")
	await _press(shop.entries["decor_" + id].action, "equip")
	_check(game.save.vault.equipped.regular == id, "decoration equipped")
	await _press(shop.entries["decor_" + id].action, "hide")
	_check(game.save.vault.equipped.regular == "", "decoration hidden")
	await _press(shop.entries["decor_" + id].action, "equip again")
	await _capture("decor")
	_check(game.persist(), "save")
	var restored := SaveStore.new(path).restore(game.now)
	_check(restored.vault.equipped.regular == id and restored.inventoryKeys.regular == 0, "vault saved")
	_check(restored.campaign == game.save.campaign, "room saved")


func _late() -> void:
	var save := SaveSchema.fresh(game.now)
	save.flushCount = 25
	save.currentWorldId = "office_toilet"
	save.settings = game.save.settings.duplicate()
	save.tutorialFlags = game.save.tutorialFlags.duplicate()
	for w: Dictionary in game.catalog.WORLDS.slice(0,12):
		if w.id not in save.unlockedWorlds:
			save.unlockedWorlds.append(w.id)
	save.campaign = RoomCampaign.legacy(save)
	save.campaign.progress.office_toilet[2] = 1
	_check(game.import_text(game.store.export_json(save)), "late import")
	app.navigate("play")
	await _settle()
	await _rooms()
	var room := app.panels.page as RoomPage
	_check(room.art.variant == 0 and room.entries.trophy.detail.text == tr("MAP_royal") and room.switcher.text == tr("MAP_knight"), "royal crest preview")
	await _press(room.switcher, "change crest")
	_check(room.art.variant == 1 and room.entries.trophy.detail.text == tr("MAP_knight") and room.switcher.text == tr("MAP_royal"), "knight crest preview")
	_check(game.save.roomVariants.get("office_toilet", 0) == 1, "alternate crest")
	await _capture("crest")
	await _press(_caption("MAP_map"), "late map")
	await _press(app.panels.page.entries.omni_throne.action, "enter throne room")
	_check(game.save.currentWorldId == "omni_throne" and app.tab == "play", "throne route")
	await _rooms()
	game.economy.credit(game.economy.flush_requirement())
	_check(game.act("flush"), "final flush")
	await _settle()
	if app.dialogs.reveal:
		await _press(app.dialogs.reveal.action, "finish flush")
	await _rooms()
	for i: int in 11:
		await _press(app.panels.page.entries.task0.action, "assemble %d" % (i + 1))
	_check(app.panels.page.entries.task0.action.disabled, "assembly capped")
	_check(game.progress.rooms.status().built and game.progress.rooms.status().repaired, "assembled")
	await _capture("throne-task")
	await _press(app.buttons.play, "view throne")
	await _capture("throne")
	_check(game.persist(), "save throne")
	var restored := SaveStore.new(path).restore(game.now)
	_check(restored.roomVariants.get("office_toilet", 0) == 1 and restored.currentWorldId == "omni_throne", "destination persisted")
	_check(restored.campaign.progress.get("omni_throne", [0])[0] == 11, "assembly persisted")


func _royal_gate() -> void:
	var save := SaveSchema.fresh(game.now)
	save.flushCount = 99
	save.settings = game.save.settings.duplicate()
	save.tutorialFlags = game.save.tutorialFlags.duplicate()
	_check(game.import_text(game.store.export_json(save)), "import at 99 without goals")
	await _settle()
	app.navigate("worlds")
	await _settle()
	var row := app.panels.page.entries.omni_throne
	_check(row.action.disabled and row.note.text == tr("MAP_after") % [99, 100], "royal locked at 99")
	game.economy.credit(game.economy.flush_requirement())
	_check(game.act("flush"), "perform 100th Flush")
	await _settle()
	if app.dialogs.reveal:
		await _press(app.dialogs.reveal.action, "dismiss 100th Flush")
	app.navigate("worlds")
	await _settle()
	app.notice.clear()
	var page := app.panels.page
	page.scroller.ensure_control_visible(page.entries.coming_soon)
	await _settle()
	_check(not page.entries.omni_throne.action.disabled and game.progress.rooms.parts() == 0, "royal available without repairs")
	await _capture("flush100")
	await _press(page.entries.omni_throne.action, "enter royal at 100")
	_check(game.save.currentWorldId == "omni_throne", "royal entered without assembly")


func _case(locale: String, size: Vector2i) -> void:
	tag = "%s-%d" % [locale, size.x]
	root.size = size
	await _settle()
	path = "user://campaign-ui-%d-%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	app = (load("res://main/main.tscn") as PackedScene).instantiate()
	app.storage_path = path
	root.add_child(app)
	app.clock.stop()
	app.dialogs._ack("skip")
	game = app.game
	game.act("language", locale)
	game.act("setting", "reducedMotion", 1)
	app.navigate("play")
	await _settle()
	_check(app.wide == (size.x > size.y), "layout")
	app.navigate("worlds")
	await _settle()
	_check(app.panels.page.entries.home_bathroom.heading.text == tr("Grimy Bathroom"), "initial toilet")
	_check(app.panels.page.entries.omni_throne.heading.text == ("Królewska łazienka" if locale == "pl" else "Royal Bathroom"), "royal label")
	await _capture("start")
	await _purchase()
	await _vault()
	await _late()
	await _royal_gate()
	app.queue_free()
	await _settle()
	for suffix: String in ["", ".bak", ".tmp", ".before-import"]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if "--capture" in args and DisplayServer.get_name() != "headless":
		output = args[args.find("--capture") + 1]
		DirAccess.make_dir_recursive_absolute(output)
	for locale: String in ["en", "pl"]:
		for size: Vector2i in [Vector2i(1280, 800), Vector2i(360, 800), Vector2i(320, 568)]:
			await _case(locale, size)
	print("Campaign UI: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
