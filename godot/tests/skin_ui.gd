extends SceneTree
## Exercise the same skin, perk and equip controls on both layouts.
## Use -- --capture /path/to/dir with a display to save the tested views.

var app: GameRoot
var page: CollectionPage
var output := ""
var tag := ""
var checks := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("Skin UI ", tag, " ", label)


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


func _press(btn: Button) -> void:
	_check(btn.is_visible_in_tree() and not btn.disabled, "reachable " + btn.name)
	if page and page.scroller.is_ancestor_of(btn):
		page.reveal(btn)
		await _settle()
		_check(page.scroller.get_global_rect().has_point(btn.get_global_rect().get_center()), "scroll " + btn.name)
	_check(btn.size.y >= 44, "touch height " + btn.name)
	btn.pressed.emit()
	await _settle()


func _tab(area: String) -> void:
	await _press(page.bar.find_child("Segment_" + area, true, false) as Button)
	_check(page.area == area, "open " + area)
	_check(page.scroller.size.y > 50 and page.size.x <= app.sidebar.size.x, "viewport " + area)
	_check(page.bar.get_global_rect().end.x <= app.size.x, "header " + area)
	_check(page.body.get_combined_minimum_size().x <= page.scroller.size.x, "cards " + area)


func _tour() -> void:
	var game := app.game
	game.save.gtp = 100
	await _press(app.buttons.collection)
	page = app.panels.page as CollectionPage
	await _tab("perks")
	_check(page.entries.size() == SkinPerks.PROFILES.size(), "all perks")
	for profile: String in SkinPerks.PROFILES:
		var row := page.entries[profile]
		_check(row.detail.text.contains("%") and not row.heading.text.begins_with("P_"), "effect " + profile)
		_check(row.note.text.begins_with(tr("P_perk_free") % ""), "free path " + profile)
	await _capture("paths")
	await _press(page.entries.tap.action)
	_check(page.area == "skins" and page.entries.has("corny_poop") and page.entries.has("coffee_poop"), "locked perk filter")
	_check(not page.entries.has("classic_poop"), "unrelated skins hidden")
	var selector := page.bar.find_child("SkinFilter", true, false) as OptionButton
	selector.item_selected.emit(0)
	await _settle()
	await _press(page.bar.find_child("SkinCostumes", true, false) as Button)
	_check(page.entries.size() == game.catalog.COLLECTION_SKINS.size(), "base appearances")
	await _press(page.bar.find_child("SkinCostumes", true, false) as Button)
	_check(page.entries.size() == game.catalog.SKINS.size(), "all costumes")
	_check(page.skin_notes.coffee_poop.text == page.skin_notes.corny_poop.text, "same benefit free and paid")
	_check(page.entries.coffee_poop.note.text.contains("25 GTP"), "price visible")
	_check(page.skin_notes.burrito_poop.text.contains("2,5%" if tag.begins_with("pl") else "2.5%"), "localized decimal")
	await _capture("costumes")
	var old_y := page.entries.coffee_poop.action.global_position.y
	await _press(page.entries.coffee_poop.action)
	_check(is_equal_approx(page.entries.coffee_poop.action.global_position.y, old_y), "stable purchase button")
	_check(game.save.gtp == 75 and game.save.skinPerk == "", "purchase separate from activation")
	_check(page.skin_notes.wood.text == tr("P_perk_cosmetic"), "material alias cosmetic")
	_check(page.skin_notes.taco_poop.text.contains(tr("P_perk_duplicate")), "duplicate purchase warning")
	await _tab("perks")
	await _press(page.entries.tap.action)
	_check(game.save.skinPerk == "tap" and game.save.equippedSkinId == "classic_poop", "active without equipping")
	_check(page.entries.tap.note.text.contains(tr("Coffee Poop")), "displayed perk source")
	await _capture("active")
	await _tab("skins")
	_check(page.skin_notes.coffee_poop.text.contains(tr("P_perk_equipped")), "active marker")
	await _press(page.entries.coffee_poop.action)
	_check(app.tab == "play" and game.save.equippedSkinId == "coffee_poop" and game.save.skinPerk == "tap", "equip retains perk")
	_check(game.persist(), "save")
	var restored := SaveStore.new(app.storage_path).restore(game.now)
	_check(restored.skinPerk == "tap" and restored.equippedSkinId == "coffee_poop", "restore")
	await _press(app.buttons.collection)
	page = app.panels.page as CollectionPage
	await _tab("perks")
	await _press(page.entries.tap.action)
	_check(game.save.skinPerk == "" and game.save.equippedSkinId == "coffee_poop", "clear without unequipping")
	await _tab("skins")
	selector = page.bar.find_child("SkinFilter", true, false) as OptionButton
	selector.item_selected.emit(1)
	await _settle()
	_check(page.entries.size() == game.save.ownedSkins.size(), "owned filter")
	_check(page.entries.has("wood") and page.entries.has("coffee_poop"), "owned includes appearance and material")
	selector = page.bar.find_child("SkinFilter", true, false) as OptionButton
	selector.item_selected.emit(2 + SkinPerks.PROFILES.find("hybrid"))
	await _settle()
	_check(not page.entries.has("wood"), "unearned material perk excluded")
	await _press(page.entries.burrito_poop.action)
	_check(game.save.gtp == 35 and page.entries.has("burrito_poop"), "buy in filtered list")
	await _tab("perks")
	await _press(page.entries.tap.action)
	await _press(page.entries.hybrid.action)
	_check(game.save.skinPerk == "hybrid" and game.save.equippedSkinId == "coffee_poop", "switch perk without changing look")
	_check(page.entries.tap.action.text == tr("P_perk_on"), "previous perk disabled")


func _case(locale: String, size: Vector2i) -> void:
	tag = "%s-%d" % [locale, size.x]
	root.size = size
	await _settle()
	var path := "user://skin-ui-%d-%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	app = (load("res://main/main.tscn") as PackedScene).instantiate()
	app.storage_path = path
	root.add_child(app)
	app.clock.stop()
	app.dialogs._ack("skip")
	app.game.act("language", locale)
	app.game.act("setting", "reducedMotion", 1)
	app.navigate("play")
	await _settle()
	await _tour()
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
	for locale: String in ["pl", "en"]:
		for size: Vector2i in [Vector2i(1280, 800), Vector2i(360, 800), Vector2i(320, 568)]:
			await _case(locale, size)
	print("Skin UI: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
